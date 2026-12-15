import base64
import io
import wave

from .gemini_client import GeminiClient, gemini_client


def ensure_wav_bytes(
    audio_bytes: bytes,
    *,
    sample_rate: int = 16000,
    channels: int = 1,
    sample_width: int = 2,
) -> bytes:
    """Wrap raw PCM bytes from an ESP32 INMP441 mic in a WAV header if needed."""
    if len(audio_bytes) >= 12 and audio_bytes[:4] == b"RIFF" and audio_bytes[8:12] == b"WAVE":
        return audio_bytes

    wav_buffer = io.BytesIO()
    with wave.open(wav_buffer, "wb") as wav_file:
        wav_file.setnchannels(channels)
        wav_file.setsampwidth(sample_width)
        wav_file.setframerate(sample_rate)
        wav_file.writeframes(audio_bytes)
    return wav_buffer.getvalue()


async def transcribe_audio(
    audio_bytes: bytes | None = None,
    *,
    simulated_text: str | None = None,
    client: GeminiClient | None = None,
) -> str:
    """Transcribe ESP32 WAV/PCM audio via Gemini multimodal API or pass Wokwi text directly."""
    if simulated_text is not None:
        cleaned = simulated_text.strip()
        if not cleaned:
            raise ValueError("Simulated input text cannot be empty.")
        return cleaned

    if not audio_bytes:
        raise ValueError("Audio payload is empty.")

    wav_bytes = ensure_wav_bytes(audio_bytes)
    encoded_audio = base64.b64encode(wav_bytes).decode("ascii")

    payload = {
        "contents": [
            {
                "role": "user",
                "parts": [
                    {
                        "text": (
                            "Transcribe the spoken audio verbatim. "
                            "Preserve the original language and dialect "
                            "(such as Egyptian Arabic or English). "
                            "Return only the transcribed text with no extra notes."
                        )
                    },
                    {
                        "inlineData": {
                            "mimeType": "audio/wav",
                            "data": encoded_audio,
                        }
                    },
                ],
            }
        ],
        "generationConfig": {
            "temperature": 0.1,
        },
    }

    active_client = client or gemini_client
    response_data = await active_client.generate_content(payload)
    return active_client.extract_text(response_data)
