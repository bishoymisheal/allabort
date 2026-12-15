import logging
import time
from dataclasses import dataclass
from typing import Any

from asgiref.sync import async_to_sync
from channels.db import database_sync_to_async
from channels.layers import get_channel_layer
from django.utils import timezone

from robot_core.models import ChatMessage, RobotCommand, RobotDevice, RobotEvent

from .ai_pipeline import VALID_MOODS, generate_ai_reply
from .stt_service import transcribe_audio
from .tts_service import TTSAudio, synthesize_speech

logger = logging.getLogger(__name__)

BUZZER_PROFILES: dict[str, dict[str, Any] | None] = {
    "listening": {"pattern": "listening", "freq": 1046, "duration_ms": 90},
    "thinking": {"pattern": "thinking", "freq": 880, "duration_ms": 70},
    "HAPPY": {"pattern": "happy", "freq": 1318, "duration_ms": 140},
    "ANGRY": {"pattern": "angry", "freq": 330, "duration_ms": 220},
    "TIRED": {"pattern": "tired", "freq": 440, "duration_ms": 250},
    "DEFAULT": {"pattern": "neutral", "freq": 660, "duration_ms": 100},
    "idle": None,
}


@dataclass(frozen=True, slots=True)
class InteractionResult:
    user_message: ChatMessage
    robot_message: ChatMessage
    device: RobotDevice
    tts_audio: TTSAudio


def robot_group_name(device_id: str) -> str:
    return f"robot_{device_id}"


def app_group_name(device_id: str) -> str:
    return f"app_{device_id}"


def buzzer_for_state(state: str, mood: str = "DEFAULT") -> dict[str, Any] | None:
    if state in ("listening", "thinking", "idle"):
        return BUZZER_PROFILES[state]
    return BUZZER_PROFILES.get(mood, BUZZER_PROFILES["DEFAULT"])


def format_device_status(device: RobotDevice) -> dict[str, Any]:
    return {
        "type": "device_status",
        "device_id": device.device_id,
        "name": device.name,
        "tts_voice": device.tts_voice,
        "volume": device.volume,
        "current_mood": device.current_mood,
        "curiosity": device.curiosity,
        "is_online": device.is_online,
        "last_seen": device.last_seen.isoformat() if device.last_seen else None,
        "updated_at": device.updated_at.isoformat() if device.updated_at else None,
    }


def format_command(command: RobotCommand) -> dict[str, Any]:
    return {
        "id": str(command.id),
        "device_id": command.device.device_id,
        "command_type": command.command_type,
        "payload": command.payload,
        "status": command.status,
        "response_data": command.response_data,
        "created_at": command.created_at.isoformat(),
        "executed_at": command.executed_at.isoformat() if command.executed_at else None,
    }


def format_event(event: RobotEvent) -> dict[str, Any]:
    return {
        "id": str(event.id),
        "device_id": event.device.device_id,
        "event_type": event.event_type,
        "message": event.message,
        "metadata": event.metadata,
        "created_at": event.created_at.isoformat(),
    }


def format_chat_message(message: ChatMessage, base_url: str = "") -> dict[str, Any]:
    audio_url = None
    if message.audio_file:
        rel_url = message.audio_file.url
        audio_url = f"{base_url.rstrip('/')}{rel_url}" if base_url else rel_url
    return {
        "id": str(message.id),
        "device_id": message.device.device_id,
        "sender": message.sender,
        "text": message.text,
        "audio_url": audio_url,
        "mood": message.mood,
        "latency_ms": message.latency_ms,
        "created_at": message.created_at.isoformat(),
    }


async def broadcast_to_app(device_id: str, payload: dict[str, Any]) -> None:
    channel_layer = get_channel_layer()
    if channel_layer is None:
        return
    await channel_layer.group_send(
        app_group_name(device_id),
        {"type": "app.broadcast", "payload": payload},
    )


async def send_to_robot(device_id: str, frame: dict[str, Any]) -> None:
    channel_layer = get_channel_layer()
    if channel_layer is None:
        return
    await channel_layer.group_send(
        robot_group_name(device_id),
        {"type": "robot.forward", "frame": frame},
    )


async def stream_audio_to_robot(
    device_id: str,
    *,
    message_id: str,
    audio_url: str,
    audio_bytes: bytes,
) -> None:
    channel_layer = get_channel_layer()
    if channel_layer is None:
        return
    await channel_layer.group_send(
        robot_group_name(device_id),
        {
            "type": "robot.stream_audio",
            "message_id": message_id,
            "audio_url": audio_url,
            "audio_bytes": audio_bytes,
        },
    )


def broadcast_to_app_sync(device_id: str, payload: dict[str, Any]) -> None:
    async_to_sync(broadcast_to_app)(device_id, payload)


def send_to_robot_sync(device_id: str, frame: dict[str, Any]) -> None:
    async_to_sync(send_to_robot)(device_id, frame)


@database_sync_to_async
def _load_device_and_history(device_id: str) -> tuple[RobotDevice, list[ChatMessage]]:
    device = RobotDevice.objects.get(device_id=device_id)
    recent = list(device.messages.order_by("-created_at")[:10])
    recent.reverse()
    return device, recent


@database_sync_to_async
def _create_event(
    device: RobotDevice,
    event_type: str,
    message: str,
    metadata: dict[str, Any] | None = None,
) -> RobotEvent:
    return RobotEvent.objects.create(
        device=device,
        event_type=event_type,
        message=message[:500],
        metadata=metadata or {},
    )


@database_sync_to_async
def _create_chat_message(
    device: RobotDevice,
    sender: str,
    text: str,
    *,
    mood: str = "DEFAULT",
    relative_audio_path: str | None = None,
    latency_ms: int | None = None,
) -> ChatMessage:
    msg = ChatMessage(
        device=device,
        sender=sender,
        text=text,
        mood=mood,
        latency_ms=latency_ms,
    )
    if relative_audio_path:
        msg.audio_file.name = relative_audio_path
    msg.save()
    return msg


@database_sync_to_async
def _update_device_ai_state(
    device: RobotDevice,
    *,
    mood: str,
    curiosity: bool,
) -> RobotDevice:
    device.current_mood = mood
    device.curiosity = curiosity
    device.last_seen = timezone.now()
    device.save(update_fields=["current_mood", "curiosity", "last_seen", "updated_at"])
    return device


async def process_robot_interaction(
    device_id: str,
    *,
    audio_bytes: bytes | None = None,
    simulated_text: str | None = None,
    base_url: str = "",
) -> InteractionResult:
    """Execute full STT -> AI Processing -> TTS -> persistence & WebSocket streaming."""
    started_at = time.monotonic()
    device, history_messages = await _load_device_and_history(device_id)

    thinking_event = await _create_event(
        device,
        RobotEvent.EventType.THINKING,
        "Processing incoming voice or simulated input",
        {"input_mode": "simulated_text" if simulated_text is not None else "audio"},
    )
    thinking_frame = {
        "type": "robot_state",
        "state": "thinking",
        "mood": device.current_mood,
        "curiosity": device.curiosity,
        "buzzer": buzzer_for_state("thinking", device.current_mood),
    }
    await send_to_robot(device_id, thinking_frame)
    await broadcast_to_app(device_id, thinking_frame)
    await broadcast_to_app(
        device_id,
        {"type": "robot_event", "event": format_event(thinking_event)},
    )

    try:
        user_text = await transcribe_audio(
            audio_bytes,
            simulated_text=simulated_text,
        )
        user_msg = await _create_chat_message(
            device,
            ChatMessage.Sender.USER,
            user_text,
            mood=device.current_mood,
        )
        await broadcast_to_app(
            device_id,
            {
                "type": "chat_message",
                "message": format_chat_message(user_msg, base_url=base_url),
            },
        )

        ai_reply = await generate_ai_reply(
            user_text=user_text,
            system_prompt=device.system_prompt,
            history_messages=history_messages,
        )

        tts_audio = await synthesize_speech(
            ai_reply.reply_text,
            voice=device.tts_voice,
        )

        latency_ms = int((time.monotonic() - started_at) * 1000)
        device = await _update_device_ai_state(
            device,
            mood=ai_reply.mood,
            curiosity=ai_reply.curiosity,
        )

        robot_msg = await _create_chat_message(
            device,
            ChatMessage.Sender.ROBOT,
            ai_reply.reply_text,
            mood=ai_reply.mood,
            relative_audio_path=tts_audio.relative_path,
            latency_ms=latency_ms,
        )
        speaking_event = await _create_event(
            device,
            RobotEvent.EventType.SPEAKING,
            "Robot responding with synthesized audio",
            {
                "mood": ai_reply.mood,
                "curiosity": ai_reply.curiosity,
                "latency_ms": latency_ms,
            },
        )

        speaking_frame = {
            "type": "robot_state",
            "state": "speaking",
            "mood": ai_reply.mood,
            "curiosity": ai_reply.curiosity,
            "text": ai_reply.reply_text,
            "latency_ms": latency_ms,
            "buzzer": buzzer_for_state("speaking", ai_reply.mood),
        }
        await send_to_robot(device_id, speaking_frame)
        await stream_audio_to_robot(
            device_id,
            message_id=str(robot_msg.id),
            audio_url=tts_audio.audio_url,
            audio_bytes=tts_audio.audio_bytes,
        )

        await broadcast_to_app(device_id, speaking_frame)
        await broadcast_to_app(device_id, format_device_status(device))
        await broadcast_to_app(
            device_id,
            {
                "type": "chat_message",
                "message": format_chat_message(robot_msg, base_url=base_url),
            },
        )
        await broadcast_to_app(
            device_id,
            {"type": "robot_event", "event": format_event(speaking_event)},
        )

        return InteractionResult(
            user_message=user_msg,
            robot_message=robot_msg,
            device=device,
            tts_audio=tts_audio,
        )
    except Exception as exc:
        logger.exception("Interaction pipeline failed for device %s", device_id)
        error_event = await _create_event(
            device,
            RobotEvent.EventType.ERROR,
            f"Pipeline error: {str(exc)[:420]}",
        )
        idle_frame = {
            "type": "robot_state",
            "state": "idle",
            "mood": device.current_mood,
            "curiosity": device.curiosity,
            "buzzer": None,
        }
        await send_to_robot(device_id, {"type": "error", "detail": str(exc)})
        await send_to_robot(device_id, idle_frame)
        await broadcast_to_app(
            device_id,
            {"type": "robot_event", "event": format_event(error_event)},
        )
        await broadcast_to_app(device_id, idle_frame)
        raise


@database_sync_to_async
def _save_command_and_device_state(
    device_id: str,
    command_type: str,
    payload: dict[str, Any],
    *,
    mark_sent: bool,
) -> tuple[RobotDevice, RobotCommand, bool]:
    device = RobotDevice.objects.get(device_id=device_id)
    state_changed = False

    if command_type == RobotCommand.CommandType.SET_EYES:
        mood = str(payload.get("mood", "")).strip().upper()
        if mood in VALID_MOODS and device.current_mood != mood:
            device.current_mood = mood
            state_changed = True
        if "curiosity" in payload:
            new_curiosity = bool(payload["curiosity"])
            if device.curiosity != new_curiosity:
                device.curiosity = new_curiosity
                state_changed = True
        if state_changed:
            device.save(update_fields=["current_mood", "curiosity", "updated_at"])

    if command_type == RobotCommand.CommandType.SYNC_CONFIG:
        payload = {
            "name": device.name,
            "tts_voice": device.tts_voice,
            "volume": device.volume,
            "current_mood": device.current_mood,
            "curiosity": device.curiosity,
            "system_prompt": device.system_prompt,
            **payload,
        }

    status = (
        RobotCommand.Status.SENT
        if (mark_sent and device.is_online)
        else RobotCommand.Status.PENDING
    )
    command = RobotCommand.objects.create(
        device=device,
        command_type=command_type,
        payload=payload,
        status=status,
    )
    return device, command, state_changed


@database_sync_to_async
def _get_device_sync(device_id: str) -> RobotDevice:
    return RobotDevice.objects.get(device_id=device_id)


async def dispatch_device_command(
    device_id: str,
    command_type: str,
    payload: dict[str, Any] | None = None,
    *,
    base_url: str = "",
) -> tuple[RobotCommand, ChatMessage | None]:
    """Create a RobotCommand, run TTS if speak_text, and dispatch to robot + app."""
    started_at = time.monotonic()
    clean_payload = dict(payload or {})
    device = await _get_device_sync(device_id)

    tts_audio: TTSAudio | None = None
    chat_message: ChatMessage | None = None

    if command_type == RobotCommand.CommandType.SPEAK_TEXT:
        text = str(clean_payload.get("text") or "").strip()
        if not text:
            raise ValueError("speak_text command requires a non-empty 'text' in payload.")
        voice = str(clean_payload.get("voice") or "").strip() or device.tts_voice
        tts_audio = await synthesize_speech(text, voice=voice)
        latency_ms = int((time.monotonic() - started_at) * 1000)
        chat_message = await _create_chat_message(
            device,
            ChatMessage.Sender.FLUTTER_TTS,
            text,
            mood=device.current_mood,
            relative_audio_path=tts_audio.relative_path,
            latency_ms=latency_ms,
        )
        clean_payload["text"] = text
        clean_payload["voice"] = voice
        clean_payload["message_id"] = str(chat_message.id)
        clean_payload["audio_url"] = (
            f"{base_url.rstrip('/')}{tts_audio.audio_url}"
            if base_url
            else tts_audio.audio_url
        )

    device, command, state_changed = await _save_command_and_device_state(
        device_id,
        command_type,
        clean_payload,
        mark_sent=True,
    )

    if device.is_online:
        await send_to_robot(
            device_id,
            {
                "type": "command",
                "command_id": str(command.id),
                "command_type": command.command_type,
                "payload": command.payload,
                "created_at": command.created_at.isoformat(),
            },
        )
        if command_type == RobotCommand.CommandType.SET_EYES:
            await send_to_robot(
                device_id,
                {
                    "type": "robot_state",
                    "state": "idle",
                    "mood": device.current_mood,
                    "curiosity": device.curiosity,
                    "buzzer": buzzer_for_state("idle", device.current_mood),
                },
            )
        if tts_audio is not None and chat_message is not None:
            await stream_audio_to_robot(
                device_id,
                message_id=str(chat_message.id),
                audio_url=tts_audio.audio_url,
                audio_bytes=tts_audio.audio_bytes,
            )

    if state_changed:
        await broadcast_to_app(device_id, format_device_status(device))

    if chat_message is not None:
        await broadcast_to_app(
            device_id,
            {
                "type": "chat_message",
                "message": format_chat_message(chat_message, base_url=base_url),
            },
        )

    await broadcast_to_app(
        device_id,
        {"type": "command_update", "command": format_command(command)},
    )
    return command, chat_message
