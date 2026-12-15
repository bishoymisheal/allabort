import secrets
import uuid

from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models

DEFAULT_SYSTEM_PROMPT = (
    "You are Robo, a warm, witty, and helpful miniature desktop AI companion robot. "
    "Respond naturally in the user's language and dialect (especially Egyptian Arabic "
    "or English). Keep replies concise, conversational, and easy to speak aloud "
    "without markdown, bullet lists, or emojis."
)


def generate_api_token() -> str:
    return secrets.token_urlsafe(32)


class RobotDevice(models.Model):
    class Mood(models.TextChoices):
        DEFAULT = "DEFAULT", "Default"
        HAPPY = "HAPPY", "Happy"
        ANGRY = "ANGRY", "Angry"
        TIRED = "TIRED", "Tired"

    device_id = models.SlugField(max_length=64, unique=True)
    name = models.CharField(max_length=120)
    api_token = models.CharField(max_length=128, default=generate_api_token, blank=True)
    system_prompt = models.TextField(default=DEFAULT_SYSTEM_PROMPT)
    tts_voice = models.CharField(max_length=64, default="ar-EG-SalmaNeural")
    volume = models.PositiveSmallIntegerField(
        default=80,
        validators=[MinValueValidator(0), MaxValueValidator(100)],
    )
    current_mood = models.CharField(
        max_length=16,
        choices=Mood.choices,
        default=Mood.DEFAULT,
    )
    curiosity = models.BooleanField(default=False)
    is_online = models.BooleanField(default=False)
    last_seen = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["device_id"]

    def save(self, *args, **kwargs):
        if not self.api_token:
            self.api_token = generate_api_token()
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return f"{self.name} ({self.device_id})"


MOOD_CHOICES = RobotDevice.Mood.choices


class RobotCommand(models.Model):
    class CommandType(models.TextChoices):
        SET_EYES = "set_eyes", "Set Eyes"
        PLAY_BUZZER = "play_buzzer", "Play Buzzer"
        SPEAK_TEXT = "speak_text", "Speak Text"
        SYNC_CONFIG = "sync_config", "Sync Config"
        REBOOT = "reboot", "Reboot"

    class Status(models.TextChoices):
        PENDING = "pending", "Pending"
        SENT = "sent", "Sent"
        ACK = "ack", "Acknowledged"
        FAILED = "failed", "Failed"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    device = models.ForeignKey(
        RobotDevice,
        on_delete=models.CASCADE,
        related_name="commands",
    )
    command_type = models.CharField(max_length=32, choices=CommandType.choices)
    payload = models.JSONField(default=dict, blank=True)
    status = models.CharField(
        max_length=16,
        choices=Status.choices,
        default=Status.PENDING,
    )
    response_data = models.JSONField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)
    executed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"{self.device.device_id} [{self.command_type}] ({self.status})"


class RobotEvent(models.Model):
    class EventType(models.TextChoices):
        CONNECTED = "connected", "Connected"
        DISCONNECTED = "disconnected", "Disconnected"
        BUTTON_PRESSED = "button_pressed", "Button Pressed"
        LISTENING = "listening", "Listening"
        THINKING = "thinking", "Thinking"
        SPEAKING = "speaking", "Speaking"
        COMMAND_ACK = "command_ack", "Command Ack"
        ERROR = "error", "Error"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    device = models.ForeignKey(
        RobotDevice,
        on_delete=models.CASCADE,
        related_name="events",
    )
    event_type = models.CharField(max_length=32, choices=EventType.choices)
    message = models.CharField(max_length=500)
    metadata = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"{self.device.device_id} [{self.event_type}]: {self.message}"


class ChatMessage(models.Model):
    class Sender(models.TextChoices):
        USER = "user", "User"
        ROBOT = "robot", "Robot"
        FLUTTER_TTS = "flutter_tts", "Flutter TTS"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    device = models.ForeignKey(
        RobotDevice,
        on_delete=models.CASCADE,
        related_name="messages",
    )
    sender = models.CharField(max_length=16, choices=Sender.choices)
    text = models.TextField()
    audio_file = models.FileField(upload_to="chats/", null=True, blank=True)
    mood = models.CharField(
        max_length=16,
        choices=RobotDevice.Mood.choices,
        default=RobotDevice.Mood.DEFAULT,
        blank=True,
    )
    latency_ms = models.IntegerField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"{self.device.device_id} [{self.sender}]: {self.text[:40]}"
