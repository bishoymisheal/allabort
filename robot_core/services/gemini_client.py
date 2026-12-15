import logging
from typing import Any

import httpx
from django.conf import settings

logger = logging.getLogger(__name__)

GEMINI_API_BASE = "https://generativelanguage.googleapis.com/v1beta/models"
ROTATABLE_STATUS_CODES = frozenset({400, 403, 429})


class GeminiClientError(Exception):
    """Raised when the Gemini API call fails across available keys/models."""


class GeminiConfigurationError(GeminiClientError):
    """Raised when GEMINI_API_KEYS is missing or empty."""


def _mask_key(key: str) -> str:
    if len(key) <= 8:
        return "****"
    return f"{key[:4]}...{key[-4:]}"


class GeminiClient:
    """Async REST client for Gemini v1beta with key rotation and model fallback."""

    def __init__(
        self,
        api_keys: list[str] | None = None,
        primary_model: str | None = None,
        fallback_model: str | None = None,
        timeout_seconds: float | None = None,
    ) -> None:
        self._explicit_keys = api_keys
        self._explicit_primary_model = primary_model
        self._explicit_fallback_model = fallback_model
        self._explicit_timeout = timeout_seconds
        self._key_index = 0

    def _get_keys(self) -> list[str]:
        if self._explicit_keys is not None:
            keys = [k.strip() for k in self._explicit_keys if k and k.strip()]
        else:
            raw = getattr(settings, "GEMINI_API_KEYS", "")
            keys = [k.strip() for k in raw.split(",") if k.strip()]
        if not keys:
            raise GeminiConfigurationError(
                "GEMINI_API_KEYS is not configured. Add comma-separated keys to .env."
            )
        return keys

    def _get_models(self) -> list[str]:
        primary = self._explicit_primary_model or getattr(
            settings, "GEMINI_PRIMARY_MODEL", "gemini-3.5-flash-lite"
        )
        fallback = self._explicit_fallback_model or getattr(
            settings, "GEMINI_FALLBACK_MODEL", "gemini-2.5-flash"
        )
        models = [primary]
        if fallback and fallback not in models:
            models.append(fallback)
        return models

    def _get_timeout(self) -> float:
        if self._explicit_timeout is not None:
            return self._explicit_timeout
        return float(getattr(settings, "GEMINI_TIMEOUT_SECONDS", 15.0))

    async def generate_content(self, payload: dict[str, Any]) -> dict[str, Any]:
        keys = self._get_keys()
        models = self._get_models()
        timeout = httpx.Timeout(self._get_timeout())
        last_error: str = "Unknown Gemini error"

        async with httpx.AsyncClient(timeout=timeout) as client:
            for model_idx, model in enumerate(models):
                has_fallback = model_idx < len(models) - 1
                url = f"{GEMINI_API_BASE}/{model}:generateContent"
                should_fallback = False

                for _ in range(len(keys)):
                    key_pos = self._key_index % len(keys)
                    current_key = keys[key_pos]
                    headers = {
                        "X-goog-api-key": current_key,
                        "Content-Type": "application/json",
                    }

                    try:
                        response = await client.post(url, headers=headers, json=payload)
                    except httpx.TimeoutException as exc:
                        last_error = f"Model {model} timed out after {self._get_timeout()}s"
                        logger.warning(
                            "Gemini timeout on model=%s (%s): %s",
                            model,
                            _mask_key(current_key),
                            exc,
                        )
                        if has_fallback:
                            should_fallback = True
                            break
                        raise GeminiClientError(last_error) from exc
                    except httpx.HTTPError as exc:
                        last_error = f"HTTP transport error on model {model}: {exc}"
                        logger.warning("Gemini transport error on model=%s: %s", model, exc)
                        if has_fallback:
                            should_fallback = True
                            break
                        raise GeminiClientError(last_error) from exc

                    if response.status_code == 200:
                        self._key_index = key_pos
                        return response.json()

                    if response.status_code == 503:
                        last_error = f"Model {model} returned HTTP 503 (high demand)"
                        logger.warning(
                            "Gemini 503 on model=%s (%s); switching to fallback if available.",
                            model,
                            _mask_key(current_key),
                        )
                        if has_fallback:
                            should_fallback = True
                            break
                        raise GeminiClientError(last_error)

                    if response.status_code in ROTATABLE_STATUS_CODES:
                        last_error = (
                            f"Model {model} returned HTTP {response.status_code}: "
                            f"{response.text[:300]}"
                        )
                        logger.warning(
                            "Rotating Gemini key after HTTP %s on model=%s key=%s",
                            response.status_code,
                            model,
                            _mask_key(current_key),
                        )
                        self._key_index = (key_pos + 1) % len(keys)
                        continue

                    raise GeminiClientError(
                        f"Gemini API error HTTP {response.status_code} on {model}: "
                        f"{response.text[:400]}"
                    )

                if should_fallback and has_fallback:
                    continue
                break

        raise GeminiClientError(last_error)

    @staticmethod
    def extract_text(response_data: dict[str, Any]) -> str:
        candidates = response_data.get("candidates") or []
        if not candidates:
            prompt_feedback = response_data.get("promptFeedback")
            raise GeminiClientError(
                f"Gemini returned no candidates (feedback={prompt_feedback})"
            )

        parts = (candidates[0].get("content") or {}).get("parts") or []
        texts = [part["text"] for part in parts if isinstance(part, dict) and "text" in part]
        combined = "".join(texts).strip()
        if not combined:
            raise GeminiClientError("Gemini candidate contained no text parts.")
        return combined


gemini_client = GeminiClient()
