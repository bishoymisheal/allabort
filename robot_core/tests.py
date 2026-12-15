import io
import json
import shutil
import tempfile
import wave
from pathlib import Path
from unittest.mock import AsyncMock, patch

import httpx
from channels.testing import WebsocketCommunicator
from django.core.files.base import ContentFile
from django.core.management import call_command
from django.test import TransactionTestCase, override_settings
from rest_framework import status
from rest_framework.test import APITestCase

from config.asgi import application
from robot_core.models import ChatMessage, RobotCommand, RobotDevice, RobotEvent
from robot_core.services.ai_pipeline import generate_ai_reply
from robot_core.services.gemini_client import GeminiClient
from robot_core.services.stt_service import ensure_wav_bytes, transcribe_audio
from robot_core.services.tts_service import TTSAudio, synthesize_speech


def make_dummy_wav(duration_frames: int = 1600) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(16000)
        wf.writeframes(b"\x00\x00" * duration_frames)
    return buf.getvalue()


class GeminiClientTests(TransactionTestCase):
    async def test_key_rotation_on_429_403_400(self):
        calls = []

        def handler(request: httpx.Request) -> httpx.Response:
            calls.append((str(request.url), request.headers.get("X-goog-api-key")))
            key = request.headers.get("X-goog-api-key")
            if key == "AQ.key1":
                return httpx.Response(429, json={"error": "rate limit"})
            if key == "AQ.key2":
                return httpx.Response(403, json={"error": "forbidden"})
            if key == "AQ.key3":
                return httpx.Response(400, json={"error": "bad key"})
            return httpx.Response(
                200,
                json={"candidates": [{"content": {"parts": [{"text": "ok"}]}}]},
            )

        transport = httpx.MockTransport(handler)
        client = GeminiClient(
            api_keys=["AQ.key1", "AQ.key2", "AQ.key3", "AQ.key4"],
            primary_model="gemini-3.5-flash-lite",
            fallback_model="gemini-2.5-flash",
        )

        orig_async_client = httpx.AsyncClient

        def patched_async_client(*args, **kwargs):
            kwargs["transport"] = transport
            return orig_async_client(*args, **kwargs)

        with patch("robot_core.services.gemini_client.httpx.AsyncClient", side_effect=patched_async_client):
            result = await client.generate_content({"contents": []})

        self.assertEqual(GeminiClient.extract_text(result), "ok")
        self.assertEqual([k for _, k in calls], ["AQ.key1", "AQ.key2", "AQ.key3", "AQ.key4"])
        self.assertTrue(all("gemini-3.5-flash-lite" in url for url, _ in calls))

    async def test_fallback_on_503_and_timeout(self):
        urls = []

        def handler_503(request: httpx.Request) -> httpx.Response:
            urls.append(str(request.url))
            if "gemini-3.5-flash-lite" in str(request.url):
                return httpx.Response(503, json={"error": "high demand"})
            return httpx.Response(
                200,
                json={"candidates": [{"content": {"parts": [{"text": "fallback-503"}]}}]},
            )

        client = GeminiClient(api_keys=["AQ.only"])
        orig_async_client = httpx.AsyncClient

        with patch(
            "robot_core.services.gemini_client.httpx.AsyncClient",
            side_effect=lambda *a, **kw: orig_async_client(*a, transport=httpx.MockTransport(handler_503), **kw),
        ):
            res = await client.generate_content({"contents": []})

        self.assertEqual(GeminiClient.extract_text(res), "fallback-503")
        self.assertEqual(len(urls), 2)
        self.assertIn("gemini-3.5-flash-lite", urls[0])
        self.assertIn("gemini-2.5-flash", urls[1])

        timeout_urls = []

        def handler_timeout(request: httpx.Request) -> httpx.Response:
            timeout_urls.append(str(request.url))
            if "gemini-3.5-flash-lite" in str(request.url):
                raise httpx.ReadTimeout("timeout after 15s", request=request)
            return httpx.Response(
                200,
                json={"candidates": [{"content": {"parts": [{"text": "fallback-timeout"}]}}]},
            )

        with patch(
            "robot_core.services.gemini_client.httpx.AsyncClient",
            side_effect=lambda *a, **kw: orig_async_client(*a, transport=httpx.MockTransport(handler_timeout), **kw),
        ):
            res2 = await client.generate_content({"contents": []})

        self.assertEqual(GeminiClient.extract_text(res2), "fallback-timeout")
        self.assertIn("gemini-2.5-flash", timeout_urls[-1])


class AIServicesTests(TransactionTestCase):
    async def test_stt_raw_pcm_wrapping_and_simulated_text(self):
        self.assertEqual(
            await transcribe_audio(simulated_text="  أهلاً يا روبو  "),
            "أهلاً يا روبو",
        )

        pcm = b"\x01\x00" * 400
        wrapped = ensure_wav_bytes(pcm)
        self.assertEqual(wrapped[:4], b"RIFF")
        self.assertEqual(wrapped[8:12], b"WAVE")
        self.assertEqual(ensure_wav_bytes(wrapped), wrapped)

        mock_client = AsyncMock(spec=GeminiClient)
        mock_client.generate_content.return_value = {
            "candidates": [{"content": {"parts": [{"text": "إزيك يا صاحبي"}]}}]
        }
        mock_client.extract_text.return_value = "إزيك يا صاحبي"

        transcript = await transcribe_audio(pcm, client=mock_client)
        self.assertEqual(transcript, "إزيك يا صاحبي")
        sent_payload = mock_client.generate_content.call_args.args[0]
        inline = sent_payload["contents"][0]["parts"][1]["inlineData"]
        self.assertEqual(inline["mimeType"], "audio/wav")

    async def test_ai_pipeline_uses_history_and_structured_json(self):
        device = await RobotDevice.objects.acreate(device_id="robo-ai", name="AI Bot")
        history = [
            ChatMessage(device=device, sender="user", text="صباح الخير"),
            ChatMessage(device=device, sender="robot", text="صباح النور!"),
        ]

        mock_client = AsyncMock(spec=GeminiClient)
        mock_client.generate_content.return_value = {}
        mock_client.extract_text.return_value = json.dumps(
            {
                "reply_text": "أنا مبسوط جداً إني بكلمك!",
                "mood": "HAPPY",
                "curiosity": True,
            }
        )

        reply = await generate_ai_reply(
            user_text="عامل إيه؟",
            system_prompt=device.system_prompt,
            history_messages=history,
            client=mock_client,
        )
        self.assertEqual(reply.reply_text, "أنا مبسوط جداً إني بكلمك!")
        self.assertEqual(reply.mood, "HAPPY")
        self.assertTrue(reply.curiosity)

        payload = mock_client.generate_content.call_args.args[0]
        self.assertEqual(payload["generationConfig"]["responseMimeType"], "application/json")
        self.assertEqual(payload["generationConfig"]["temperature"], 0.7)
        self.assertEqual(len(payload["contents"]), 3)

    async def test_tts_service_saves_wav_in_media_chats(self):
        tmp_media = tempfile.mkdtemp()
        try:
            dummy_wav = make_dummy_wav()

            class FakeCommunicate:
                def __init__(self, text, voice):
                    self.text = text
                    self.voice = voice

                async def stream(self):
                    yield {"type": "audio", "data": b"FAKE_MP3_BYTES"}

            with override_settings(MEDIA_ROOT=tmp_media):
                with patch("robot_core.services.tts_service.edge_tts.Communicate", FakeCommunicate):
                    with patch(
                        "robot_core.services.tts_service._convert_mp3_to_esp32_wav",
                        return_value=dummy_wav,
                    ):
                        result = await synthesize_speech("أهلاً بك", voice="ar-EG-SalmaNeural")

                self.assertTrue(result.file_path.exists())
                self.assertTrue(result.relative_path.startswith("chats/"))
                self.assertEqual(result.audio_bytes, dummy_wav)
        finally:
            shutil.rmtree(tmp_media, ignore_errors=True)


class RestApiTests(APITestCase):
    def setUp(self):
        self.tmp_media = tempfile.mkdtemp()
        self.media_override = override_settings(MEDIA_ROOT=self.tmp_media)
        self.media_override.enable()

    def tearDown(self):
        self.media_override.disable()
        shutil.rmtree(self.tmp_media, ignore_errors=True)

    def test_init_robot_command_and_health(self):
        call_command("init_robot")
        call_command("init_robot")
        self.assertEqual(RobotDevice.objects.filter(device_id="robo-01").count(), 1)

        resp = self.client.get("/api/v1/health/")
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.data["status"], "ok")
        self.assertEqual(resp.data["database"], "connected")

    def test_openapi_schema_and_swagger_ui(self):
        schema_resp = self.client.get("/api/schema/")
        self.assertEqual(schema_resp.status_code, status.HTTP_200_OK)
        docs_resp = self.client.get("/api/docs/")
        self.assertEqual(docs_resp.status_code, status.HTTP_200_OK)

    def test_device_crud_commands_events_and_messages_lifecycle(self):
        create_resp = self.client.post(
            "/api/v1/devices/",
            {"device_id": "robo-01", "name": "Robo One"},
            format="json",
        )
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        self.assertEqual(create_resp.data["tts_voice"], "ar-EG-SalmaNeural")

        put_resp = self.client.put(
            "/api/v1/devices/robo-01/",
            {
                "name": "Robo Updated",
                "system_prompt": "Friendly bot",
                "tts_voice": "ar-EG-ShakirNeural",
                "volume": 65,
                "current_mood": "HAPPY",
                "curiosity": True,
            },
            format="json",
        )
        self.assertEqual(put_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(put_resp.data["name"], "Robo Updated")

        patch_resp = self.client.patch(
            "/api/v1/devices/robo-01/",
            {"volume": 90},
            format="json",
        )
        self.assertEqual(patch_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(patch_resp.data["volume"], 90)

        # Commands CRUD + filter
        cmd_resp = self.client.post(
            "/api/v1/devices/robo-01/commands/",
            {"command_type": "set_eyes", "payload": {"mood": "TIRED", "curiosity": False}},
            format="json",
        )
        self.assertEqual(cmd_resp.status_code, status.HTTP_201_CREATED)
        cmd_id = cmd_resp.data["id"]

        list_cmd = self.client.get("/api/v1/devices/robo-01/commands/?status=pending")
        self.assertEqual(list_cmd.status_code, status.HTTP_200_OK)
        self.assertEqual(list_cmd.data["count"], 1)

        ack_resp = self.client.patch(
            f"/api/v1/devices/robo-01/commands/{cmd_id}/",
            {"status": "ack", "response_data": {"applied": True}},
            format="json",
        )
        self.assertEqual(ack_resp.status_code, status.HTTP_200_OK)
        self.assertIsNotNone(ack_resp.data["executed_at"])

        # Events POST + GET + clear
        ev_resp = self.client.post(
            "/api/v1/devices/robo-01/events/",
            {"event_type": "button_pressed", "message": "PTT button held"},
            format="json",
        )
        self.assertEqual(ev_resp.status_code, status.HTTP_201_CREATED)

        ev_list = self.client.get("/api/v1/devices/robo-01/events/?event_type=button_pressed")
        self.assertEqual(ev_list.data["count"], 1)

        clear_ev = self.client.delete("/api/v1/devices/robo-01/events/clear/")
        self.assertEqual(clear_ev.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(clear_ev.data["deleted"], 1)

        # Chat messages POST (mocked AI + TTS) + GET + clear removing audio files
        wav_path = Path(self.tmp_media) / "chats" / "sample.wav"
        wav_path.parent.mkdir(parents=True, exist_ok=True)
        dummy_wav = make_dummy_wav()
        wav_path.write_bytes(dummy_wav)
        fake_tts = TTSAudio(
            file_path=wav_path,
            relative_path="chats/sample.wav",
            audio_url="/media/chats/sample.wav",
            audio_bytes=dummy_wav,
        )

        with patch(
            "robot_core.services.conversation.generate_ai_reply",
            new=AsyncMock(
                return_value=type(
                    "R",
                    (),
                    {"reply_text": "أهلاً بك!", "mood": "HAPPY", "curiosity": True},
                )()
            ),
        ), patch(
            "robot_core.services.conversation.synthesize_speech",
            new=AsyncMock(return_value=fake_tts),
        ):
            msg_resp = self.client.post(
                "/api/v1/devices/robo-01/messages/",
                {"text": "إزيك؟"},
                format="json",
            )

        self.assertEqual(msg_resp.status_code, status.HTTP_201_CREATED)
        self.assertEqual(msg_resp.data["robot_message"]["text"], "أهلاً بك!")
        self.assertIn("/media/chats/sample.wav", msg_resp.data["robot_message"]["audio_url"])
        self.assertTrue(wav_path.exists())

        clear_msg = self.client.delete("/api/v1/devices/robo-01/messages/clear/")
        self.assertEqual(clear_msg.status_code, status.HTTP_200_OK)
        self.assertEqual(clear_msg.data["deleted"], 2)
        self.assertEqual(clear_msg.data["files_removed"], 1)
        self.assertFalse(wav_path.exists())

        # Delete command & device
        del_cmd = self.client.delete(f"/api/v1/devices/robo-01/commands/{cmd_id}/")
        self.assertEqual(del_cmd.status_code, status.HTTP_204_NO_CONTENT)
        del_dev = self.client.delete("/api/v1/devices/robo-01/")
        self.assertEqual(del_dev.status_code, status.HTTP_204_NO_CONTENT)


class WebSocketTests(TransactionTestCase):
    def setUp(self):
        self.tmp_media = tempfile.mkdtemp()
        self.media_override = override_settings(
            MEDIA_ROOT=self.tmp_media,
            CHANNEL_LAYERS={"default": {"BACKEND": "channels.layers.InMemoryChannelLayer"}},
        )
        self.media_override.enable()

    def tearDown(self):
        self.media_override.disable()
        shutil.rmtree(self.tmp_media, ignore_errors=True)

    async def test_robot_and_app_websocket_flow(self):
        device = await RobotDevice.objects.acreate(device_id="robo-ws", name="WS Bot")

        app_comm = WebsocketCommunicator(application, "/ws/app/robo-ws/")
        app_connected, _ = await app_comm.connect()
        self.assertTrue(app_connected)
        initial_status = await app_comm.receive_json_from()
        self.assertFalse(initial_status["is_online"])

        robot_comm = WebsocketCommunicator(application, "/ws/robot/robo-ws/")
        robot_connected, _ = await robot_comm.connect()
        self.assertTrue(robot_connected)

        sync_frame = await robot_comm.receive_json_from()
        self.assertEqual(sync_frame["type"], "sync_config")

        # App receives online status + connected event
        app_online = await app_comm.receive_json_from()
        self.assertEqual(app_online["type"], "device_status")
        self.assertTrue(app_online["is_online"])
        app_conn_ev = await app_comm.receive_json_from()
        self.assertEqual(app_conn_ev["event"]["event_type"], "connected")

        # App sends set_eyes command -> forwarded to robot -> robot ACKs -> app gets ACK
        await app_comm.send_json_to(
            {"type": "set_eyes", "payload": {"mood": "HAPPY", "curiosity": True}}
        )
        cmd_frame = await robot_comm.receive_json_from()
        self.assertEqual(cmd_frame["type"], "command")
        self.assertEqual(cmd_frame["command_type"], "set_eyes")
        state_frame = await robot_comm.receive_json_from()
        self.assertEqual(state_frame["mood"], "HAPPY")

        # Drain app broadcasts from set_eyes
        _ = await app_comm.receive_json_from()  # device_status
        _ = await app_comm.receive_json_from()  # command_update (sent)

        await robot_comm.send_json_to(
            {
                "type": "command_ack",
                "command_id": cmd_frame["command_id"],
                "status": "ack",
                "response_data": {"oled": "ok"},
            }
        )
        ack_update = await app_comm.receive_json_from()
        self.assertEqual(ack_update["type"], "command_update")
        self.assertEqual(ack_update["command"]["status"], "ack")
        ack_event = await app_comm.receive_json_from()
        self.assertEqual(ack_event["event"]["event_type"], "command_ack")

        # App pings device -> robot pongs -> app receives ping_result
        await app_comm.send_json_to({"type": "ping_device", "ping_id": "p1"})
        ping_frame = await robot_comm.receive_json_from()
        self.assertEqual(ping_frame["type"], "ping")
        await robot_comm.send_json_to(
            {"type": "pong", "ping_id": "p1", "sent_at": ping_frame["sent_at"]}
        )
        ping_res = await app_comm.receive_json_from()
        self.assertEqual(ping_res["type"], "ping_result")
        self.assertTrue(ping_res["is_online"])
        self.assertIsNotNone(ping_res["latency_ms"])

        # Robot simulates Wokwi input -> AI + TTS -> streams audio chunks back
        dummy_wav = make_dummy_wav(400)
        wav_path = Path(self.tmp_media) / "chats" / "ws.wav"
        wav_path.parent.mkdir(parents=True, exist_ok=True)
        wav_path.write_bytes(dummy_wav)
        fake_tts = TTSAudio(
            file_path=wav_path,
            relative_path="chats/ws.wav",
            audio_url="/media/chats/ws.wav",
            audio_bytes=dummy_wav,
        )

        with patch(
            "robot_core.services.conversation.generate_ai_reply",
            new=AsyncMock(
                return_value=type(
                    "R",
                    (),
                    {"reply_text": "أهلاً من غير مايك!", "mood": "HAPPY", "curiosity": False},
                )()
            ),
        ), patch(
            "robot_core.services.conversation.synthesize_speech",
            new=AsyncMock(return_value=fake_tts),
        ):
            await robot_comm.send_json_to(
                {"type": "simulate_input", "text": "تجربة ووكوي"}
            )
            thinking_msg = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(thinking_msg["state"], "thinking")
            speaking_msg = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(speaking_msg["state"], "speaking")
            audio_start = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(audio_start["type"], "audio_start")
            audio_chunk = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(audio_chunk["type"], "audio_chunk")
            audio_end = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(audio_end["type"], "audio_end")

        await robot_comm.disconnect()
        await device.arefresh_from_db()
        self.assertFalse(device.is_online)
        await app_comm.disconnect()

    async def test_binary_audio_stream_and_flutter_speak_text(self):
        await RobotDevice.objects.acreate(device_id="robo-bin", name="Binary Bot")

        robot_comm = WebsocketCommunicator(
            application, "/ws/robot/robo-bin/?audio_mode=binary"
        )
        connected, _ = await robot_comm.connect()
        self.assertTrue(connected)
        _ = await robot_comm.receive_json_from()  # sync_config

        app_comm = WebsocketCommunicator(application, "/ws/app/robo-bin/")
        app_ok, _ = await app_comm.connect()
        self.assertTrue(app_ok)
        _ = await app_comm.receive_json_from()  # initial device_status

        dummy_wav = make_dummy_wav(200)
        wav_path = Path(self.tmp_media) / "chats" / "bin.wav"
        wav_path.parent.mkdir(parents=True, exist_ok=True)
        wav_path.write_bytes(dummy_wav)
        fake_tts = TTSAudio(
            file_path=wav_path,
            relative_path="chats/bin.wav",
            audio_url="/media/chats/bin.wav",
            audio_bytes=dummy_wav,
        )

        with patch(
            "robot_core.services.conversation.transcribe_audio",
            new=AsyncMock(return_value="شغل الصوت"),
        ), patch(
            "robot_core.services.conversation.generate_ai_reply",
            new=AsyncMock(
                return_value=type(
                    "R",
                    (),
                    {"reply_text": "حاضر يا فندم!", "mood": "DEFAULT", "curiosity": False},
                )()
            ),
        ), patch(
            "robot_core.services.conversation.synthesize_speech",
            new=AsyncMock(return_value=fake_tts),
        ):
            await robot_comm.send_json_to({"type": "audio_start"})
            listening_frame = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(listening_frame["state"], "listening")

            await robot_comm.send_to(bytes_data=b"\x01\x00" * 320)
            await robot_comm.send_json_to({"type": "audio_end"})

            thinking = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(thinking["state"], "thinking")
            speaking = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(speaking["state"], "speaking")
            audio_start = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(audio_start["type"], "audio_start")
            binary_chunk = await robot_comm.receive_from(timeout=3)
            self.assertEqual(binary_chunk, dummy_wav)
            audio_end = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(audio_end["type"], "audio_end")

        # Drain app frames before testing speak_text
        while not await app_comm.receive_nothing(timeout=0.1):
            await app_comm.receive_from()

        with patch(
            "robot_core.services.conversation.synthesize_speech",
            new=AsyncMock(return_value=fake_tts),
        ):
            await app_comm.send_json_to(
                {"type": "speak_text", "payload": {"text": "أهلاً من التطبيق"}}
            )
            cmd_frame = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(cmd_frame["command_type"], "speak_text")
            a_start = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(a_start["type"], "audio_start")
            a_bin = await robot_comm.receive_from(timeout=3)
            self.assertEqual(a_bin, dummy_wav)
            a_end = await robot_comm.receive_json_from(timeout=3)
            self.assertEqual(a_end["type"], "audio_end")

            chat_broadcast = await app_comm.receive_json_from(timeout=3)
            self.assertEqual(chat_broadcast["type"], "chat_message")
            self.assertEqual(chat_broadcast["message"]["sender"], "flutter_tts")

        await robot_comm.disconnect()
        await app_comm.disconnect()
