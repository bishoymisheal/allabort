import json
import logging
from dataclasses import dataclass
from typing import Any, Sequence

from .gemini_client import GeminiClient, gemini_client

logger = logging.getLogger(__name__)

VALID_MOODS = frozenset({"HAPPY", "ANGRY", "TIRED", "DEFAULT"})


@dataclass(frozen=True, slots=True)
class AIReply:
    reply_text: str
    mood: str
    curiosity: bool


def _strip_json_fences(raw_text: str) -> str:
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        lines = cleaned.splitlines()
        if lines and lines[0].startswith("```"):
            lines = lines[1:]
        if lines and lines[-1].strip() == "```":
            lines = lines[:-1]
        cleaned = "\n".join(lines).strip()
    return cleaned


def _build_conversation_contents(
    history_messages: Sequence[Any],
    user_text: str,
) -> list[dict[str, Any]]:
    contents: list[dict[str, Any]] = []

    for msg in history_messages:
        text = (getattr(msg, "text", "") or "").strip()
        if not text:
            continue
        sender = getattr(msg, "sender", "user")
        role = "user" if sender == "user" else "model"

        if contents and contents[-1]["role"] == role:
            contents[-1]["parts"][0]["text"] += f"\n{text}"
        else:
            contents.append({"role": role, "parts": [{"text": text}]})

    if contents and contents[-1]["role"] == "user":
        contents[-1]["parts"][0]["text"] += f"\n{user_text}"
    else:
        contents.append({"role": "user", "parts": [{"text": user_text}]})

    return contents


def _parse_ai_response(raw_text: str) -> AIReply:
    cleaned = _strip_json_fences(raw_text)
    try:
        parsed = json.loads(cleaned)
    except json.JSONDecodeError:
        logger.warning("Gemini returned non-JSON structured output; using text fallback.")
        return AIReply(
            reply_text=cleaned or "حاضر.",
            mood="DEFAULT",
            curiosity=False,
        )

    if not isinstance(parsed, dict):
        return AIReply(reply_text=str(parsed), mood="DEFAULT", curiosity=False)

    reply_text = str(parsed.get("reply_text") or "").strip() or "حاضر."
    mood = str(parsed.get("mood") or "DEFAULT").strip().upper()
    if mood not in VALID_MOODS:
        mood = "DEFAULT"

    curiosity_raw = parsed.get("curiosity", False)
    if isinstance(curiosity_raw, str):
        curiosity = curiosity_raw.strip().lower() in ("true", "1", "yes")
    else:
        curiosity = bool(curiosity_raw)

    return AIReply(reply_text=reply_text, mood=mood, curiosity=curiosity)


async def generate_ai_reply(
    user_text: str,
    system_prompt: str,
    history_messages: Sequence[Any] = (),
    *,
    client: GeminiClient | None = None,
) -> AIReply:
    """Generate a structured JSON conversational reply + OLED mood/curiosity flags."""
    instruction = (
        f"{system_prompt.strip()}\n\n"
        "Always respond with valid JSON matching this schema:\n"
        '{"reply_text": "concise, natural spoken reply", '
        '"mood": "HAPPY | ANGRY | TIRED | DEFAULT", '
        '"curiosity": true_or_false}\n'
        "Set curiosity to true when asking a follow-up question or showing intrigue."
    )

    payload = {
        "systemInstruction": {
            "parts": [{"text": instruction}],
        },
        "contents": _build_conversation_contents(history_messages, user_text),
        "generationConfig": {
            "temperature": 0.7,
            "responseMimeType": "application/json",
            "responseSchema": {
                "type": "OBJECT",
                "properties": {
                    "reply_text": {"type": "STRING"},
                    "mood": {
                        "type": "STRING",
                        "enum": ["HAPPY", "ANGRY", "TIRED", "DEFAULT"],
                    },
                    "curiosity": {"type": "BOOLEAN"},
                },
                "required": ["reply_text", "mood", "curiosity"],
            },
        },
    }

    active_client = client or gemini_client
    response_data = await active_client.generate_content(payload)
    raw_text = active_client.extract_text(response_data)
    return _parse_ai_response(raw_text)
