import asyncio
import base64
import json
import logging
import secrets
import time
import uuid
from typing import Any
from urllib.parse import parse_qs

from channels.db import database_sync_to_async
from channels.generic.websocket import AsyncWebsocketConsumer
from django.conf import settings
from django.utils import timezone

from robot_core.models import RobotCommand, RobotDevice, RobotEvent
from robot_core.services.conversation import (
    app_group_name,
    broadcast_to_app,
    buzzer_for_state,
    dispatch_device_command,
    format_command,
    format_device_status,
    format_event,
    process_robot_interaction,
    robot_group_name,
    send_to_robot,
)

logger = logging.getLogger(__name__)


def _extract_token_from_scope(scope: dict[str, Any]) -> str:
    query_string = scope.get("query_string", b"").decode("utf-8", errors="ignore")
    query_params = parse_qs(query_string)
    if "token" in query_params and query_params["token"]:
        return query_params["token"][0].strip()

    for header_name, header_val in scope.get("headers", []):
        name = header_name.decode("latin1").lower()
        val = header_val.decode("latin1").strip()
        if name == "x-device-token" and val:
            return val
        if name == "authorization" and val.lower().startswith("bearer "):
            return val[7:].strip()
    return ""


def _extract_query_param(scope: dict[str, Any], key: str, default: str = "") -> str:
    query_string = scope.get("query_string", b"").decode("utf-8", errors="ignore")
    params = parse_qs(query_string)
    vals = params.get(key)
    return vals[0].strip() if vals else default


@database_sync_to_async
def _get_device(device_id: str) -> RobotDevice | None:
    return RobotDevice.objects.filter(device_id=device_id).first()


@database_sync_to_async
def _set_device_online(device_id: str, *, online: bool, event_type: str, message: str) -> tuple[RobotDevice, RobotEvent]:
    device = RobotDevice.objects.get(device_id=device_id)
    device.is_online = online
    device.last_seen = timezone.now()
    device.save(update_fields=["is_online", "last_seen", "updated_at"])
    event = RobotEvent.objects.create(
        device=device,
        event_type=event_type,
        message=message[:500],
    )
    return device, event


@database_sync_to_async
def _touch_device_last_seen(device_id: str) -> None:
    RobotDevice.objects.filter(device_id=device_id).update(last_seen=timezone.now())


@database_sync_to_async
def _record_robot_event(
    device_id: str,
    event_type: str,
    message: str,
    metadata: dict[str, Any] | None = None,
) -> RobotEvent:
    device = RobotDevice.objects.get(device_id=device_id)
    return RobotEvent.objects.create(
        device=device,
        event_type=event_type,
        message=message[:500],
        metadata=metadata or {},
    )


@database_sync_to_async
def _ack_command(
    device_id: str,
    command_id: str,
    status: str,
    response_data: dict[str, Any] | None = None,
) -> tuple[RobotCommand, RobotEvent] | None:
    try:
        cmd_uuid = uuid.UUID(str(command_id))
    except (ValueError, TypeError):
        return None

    command = RobotCommand.objects.select_related("device").filter(
        id=cmd_uuid,
        device__device_id=device_id,
    ).first()
    if command is None:
        return None

    normalized_status = (
        status
        if status in (RobotCommand.Status.ACK, RobotCommand.Status.FAILED)
        else RobotCommand.Status.ACK
    )
    command.status = normalized_status
    if response_data is not None:
        command.response_data = response_data
    command.executed_at = timezone.now()
    command.save(update_fields=["status", "response_data", "executed_at"])

    event = RobotEvent.objects.create(
        device=command.device,
        event_type=RobotEvent.EventType.COMMAND_ACK,
        message=f"Command {command.command_type} marked {normalized_status}",
        metadata={
            "command_id": str(command.id),
            "command_type": command.command_type,
            "status": normalized_status,
        },
    )
    return command, event


class RobotConsumer(AsyncWebsocketConsumer):
    """Real-time WebSocket endpoint for the physical ESP32-S3 robot (/ws/robot/<device_id>/)."""

    async def connect(self) -> None:
        self.device_id: str = self.scope["url_route"]["kwargs"]["device_id"]
        self.robot_group: str = robot_group_name(self.device_id)
        self.app_group: str = app_group_name(self.device_id)
        self.audio_mode: str = _extract_query_param(self.scope, "audio_mode", "base64").lower()
        self.is_recording: bool = False
        self.audio_buffer: bytearray = bytearray()
        self._active_tasks: set[asyncio.Task] = set()

        device = await _get_device(self.device_id)
        if device is None:
            await self.close(code=4004)
            return

        provided_token = _extract_token_from_scope(self.scope)
        require_token = bool(getattr(settings, "REQUIRE_DEVICE_TOKEN", False))
        if (require_token or provided_token) and not secrets.compare_digest(
            provided_token, device.api_token
        ):
            await self.close(code=4001)
            return

        await self.channel_layer.group_add(self.robot_group, self.channel_name)
        await self.accept()

        device, connected_event = await _set_device_online(
            self.device_id,
            online=True,
            event_type=RobotEvent.EventType.CONNECTED,
            message="Robot connected over WebSocket",
        )

        await self.send_json(
            {
                "type": "sync_config",
                "device_id": device.device_id,
                "name": device.name,
                "tts_voice": device.tts_voice,
                "volume": device.volume,
                "current_mood": device.current_mood,
                "curiosity": device.curiosity,
            }
        )
        await broadcast_to_app(self.device_id, format_device_status(device))
        await broadcast_to_app(
            self.device_id,
            {"type": "robot_event", "event": format_event(connected_event)},
        )

    async def disconnect(self, close_code: int) -> None:
        for task in list(self._active_tasks):
            task.cancel()
        self._active_tasks.clear()

        if hasattr(self, "robot_group"):
            await self.channel_layer.group_discard(self.robot_group, self.channel_name)

        if hasattr(self, "device_id") and await _get_device(self.device_id) is not None:
            device, disconnected_event = await _set_device_online(
                self.device_id,
                online=False,
                event_type=RobotEvent.EventType.DISCONNECTED,
                message=f"Robot disconnected (code={close_code})",
            )
            await broadcast_to_app(self.device_id, format_device_status(device))
            await broadcast_to_app(
                self.device_id,
                {"type": "robot_event", "event": format_event(disconnected_event)},
            )

    async def send_json(self, content: dict[str, Any]) -> None:
        await self.send(text_data=json.dumps(content, ensure_ascii=False))

    def _spawn_pipeline_task(self, coro) -> None:
        task = asyncio.create_task(coro)
        self._active_tasks.add(task)
        task.add_done_callback(self._on_task_done)

    def _on_task_done(self, task: asyncio.Task) -> None:
        self._active_tasks.discard(task)
        if not task.cancelled():
            exc = task.exception()
            if exc is not None:
                logger.error("Background robot task failed: %s", exc)

    async def receive(
        self,
        text_data: str | None = None,
        bytes_data: bytes | None = None,
    ) -> None:
        if bytes_data is not None:
            if not self.is_recording:
                return
            max_bytes = int(getattr(settings, "AUDIO_MAX_UPLOAD_BYTES", 5 * 1024 * 1024))
            if len(self.audio_buffer) + len(bytes_data) > max_bytes:
                self.is_recording = False
                self.audio_buffer.clear()
                await self.send_json(
                    {"type": "error", "detail": "Audio stream exceeded maximum buffer limit."}
                )
                return
            self.audio_buffer.extend(bytes_data)
            return

        if not text_data:
            return

        try:
            data = json.loads(text_data)
        except json.JSONDecodeError:
            await self.send_json({"type": "error", "detail": "Invalid JSON frame."})
            return

        if not isinstance(data, dict):
            await self.send_json({"type": "error", "detail": "JSON payload must be an object."})
            return

        await _touch_device_last_seen(self.device_id)
        msg_type = str(data.get("type") or "").strip().lower()

        if msg_type == "audio_start":
            self.audio_buffer.clear()
            self.is_recording = True
            event = await _record_robot_event(
                self.device_id,
                RobotEvent.EventType.LISTENING,
                "Push-to-talk audio stream started",
            )
            listening_frame = {
                "type": "robot_state",
                "state": "listening",
                "buzzer": buzzer_for_state("listening"),
            }
            await self.send_json(listening_frame)
            await broadcast_to_app(self.device_id, listening_frame)
            await broadcast_to_app(
                self.device_id,
                {"type": "robot_event", "event": format_event(event)},
            )
            return

        if msg_type == "audio_end":
            self.is_recording = False
            captured_bytes = bytes(self.audio_buffer)
            self.audio_buffer.clear()
            if not captured_bytes:
                await self.send_json({"type": "error", "detail": "No audio bytes received."})
                return
            self._spawn_pipeline_task(
                self._run_safe_pipeline(audio_bytes=captured_bytes)
            )
            return

        if msg_type == "simulate_input":
            text = str(data.get("text") or "").strip()
            if not text:
                await self.send_json(
                    {"type": "error", "detail": "simulate_input requires non-empty 'text'."}
                )
                return
            self._spawn_pipeline_task(
                self._run_safe_pipeline(simulated_text=text)
            )
            return

        if msg_type == "command_ack":
            command_id = data.get("command_id")
            status = str(data.get("status") or "ack").strip().lower()
            response_data = data.get("response_data")
            result = await _ack_command(
                self.device_id,
                str(command_id or ""),
                status,
                response_data if isinstance(response_data, dict) else None,
            )
            if result is None:
                await self.send_json(
                    {"type": "error", "detail": "Unknown command_id for this device."}
                )
                return
            command, ack_event = result
            await broadcast_to_app(
                self.device_id,
                {"type": "command_update", "command": format_command(command)},
            )
            await broadcast_to_app(
                self.device_id,
                {"type": "robot_event", "event": format_event(ack_event)},
            )
            return

        if msg_type == "event":
            allowed_events = set(RobotEvent.EventType.values)
            event_type = str(data.get("event_type") or "button_pressed").strip().lower()
            if event_type not in allowed_events:
                event_type = RobotEvent.EventType.ERROR
            message = str(data.get("message") or event_type)
            metadata = data.get("metadata") if isinstance(data.get("metadata"), dict) else {}
            event = await _record_robot_event(self.device_id, event_type, message, metadata)
            await broadcast_to_app(
                self.device_id,
                {"type": "robot_event", "event": format_event(event)},
            )
            return

        if msg_type == "ping":
            await self.send_json(
                {
                    "type": "pong",
                    "ping_id": data.get("ping_id"),
                    "timestamp": int(time.time() * 1000),
                }
            )
            return

        if msg_type == "pong":
            sent_at = data.get("sent_at")
            latency_ms = None
            if isinstance(sent_at, (int, float)):
                latency_ms = max(0, int(time.time() * 1000) - int(sent_at))
            await broadcast_to_app(
                self.device_id,
                {
                    "type": "ping_result",
                    "device_id": self.device_id,
                    "ping_id": data.get("ping_id"),
                    "is_online": True,
                    "latency_ms": latency_ms,
                },
            )
            return

        await self.send_json({"type": "error", "detail": f"Unsupported frame type: {msg_type}"})

    async def _run_safe_pipeline(
        self,
        *,
        audio_bytes: bytes | None = None,
        simulated_text: str | None = None,
    ) -> None:
        try:
            await process_robot_interaction(
                self.device_id,
                audio_bytes=audio_bytes,
                simulated_text=simulated_text,
            )
        except Exception as exc:
            logger.warning("Robot interaction failed (%s): %s", self.device_id, exc)

    async def robot_forward(self, event: dict[str, Any]) -> None:
        frame = event.get("frame")
        if frame is not None:
            await self.send_json(frame)

    async def robot_stream_audio(self, event: dict[str, Any]) -> None:
        audio_bytes: bytes = event["audio_bytes"]
        message_id: str = event["message_id"]
        audio_url: str = event["audio_url"]
        chunk_size = int(getattr(settings, "WS_AUDIO_CHUNK_SIZE", 8192))

        await self.send_json(
            {
                "type": "audio_start",
                "message_id": message_id,
                "audio_url": audio_url,
                "format": "wav",
                "sample_rate": 16000,
                "bits_per_sample": 16,
                "channels": 1,
                "total_bytes": len(audio_bytes),
            }
        )

        for seq, offset in enumerate(range(0, len(audio_bytes), chunk_size)):
            chunk = audio_bytes[offset : offset + chunk_size]
            if self.audio_mode == "binary":
                await self.send(bytes_data=chunk)
            else:
                await self.send_json(
                    {
                        "type": "audio_chunk",
                        "message_id": message_id,
                        "seq": seq,
                        "data": base64.b64encode(chunk).decode("ascii"),
                    }
                )

        await self.send_json(
            {
                "type": "audio_end",
                "message_id": message_id,
                "audio_url": audio_url,
                "total_bytes": len(audio_bytes),
            }
        )


class AppConsumer(AsyncWebsocketConsumer):
    """Real-time WebSocket endpoint for the Flutter mobile app (/ws/app/<device_id>/)."""

    async def connect(self) -> None:
        self.device_id: str = self.scope["url_route"]["kwargs"]["device_id"]
        self.app_group: str = app_group_name(self.device_id)

        device = await _get_device(self.device_id)
        if device is None:
            await self.close(code=4004)
            return

        await self.channel_layer.group_add(self.app_group, self.channel_name)
        await self.accept()
        await self.send_json(format_device_status(device))

    async def disconnect(self, close_code: int) -> None:
        if hasattr(self, "app_group"):
            await self.channel_layer.group_discard(self.app_group, self.channel_name)

    async def send_json(self, content: dict[str, Any]) -> None:
        await self.send(text_data=json.dumps(content, ensure_ascii=False))

    async def receive(
        self,
        text_data: str | None = None,
        bytes_data: bytes | None = None,
    ) -> None:
        if not text_data:
            return

        try:
            data = json.loads(text_data)
        except json.JSONDecodeError:
            await self.send_json({"type": "error", "detail": "Invalid JSON frame."})
            return

        if not isinstance(data, dict):
            await self.send_json({"type": "error", "detail": "JSON payload must be an object."})
            return

        msg_type = str(data.get("type") or "").strip().lower()

        if msg_type == "ping_device":
            device = await _get_device(self.device_id)
            ping_id = data.get("ping_id") or str(uuid.uuid4())
            if device is None or not device.is_online:
                await self.send_json(
                    {
                        "type": "ping_result",
                        "device_id": self.device_id,
                        "ping_id": ping_id,
                        "is_online": False,
                        "latency_ms": None,
                    }
                )
                return
            await send_to_robot(
                self.device_id,
                {
                    "type": "ping",
                    "ping_id": ping_id,
                    "sent_at": int(time.time() * 1000),
                },
            )
            return

        supported_commands = {
            RobotCommand.CommandType.SET_EYES,
            RobotCommand.CommandType.PLAY_BUZZER,
            RobotCommand.CommandType.SPEAK_TEXT,
            RobotCommand.CommandType.SYNC_CONFIG,
            RobotCommand.CommandType.REBOOT,
        }
        if msg_type in supported_commands:
            payload = data.get("payload")
            if not isinstance(payload, dict):
                payload = {
                    k: v for k, v in data.items() if k not in ("type", "command_type")
                }
            try:
                await dispatch_device_command(
                    self.device_id,
                    msg_type,
                    payload,
                )
            except Exception as exc:
                await self.send_json({"type": "error", "detail": str(exc)})
            return

        await self.send_json({"type": "error", "detail": f"Unsupported control frame: {msg_type}"})

    async def app_broadcast(self, event: dict[str, Any]) -> None:
        payload = event.get("payload")
        if payload is not None:
            await self.send_json(payload)
