from django.contrib import admin

from .models import ChatMessage, RobotCommand, RobotDevice, RobotEvent


@admin.register(RobotDevice)
class RobotDeviceAdmin(admin.ModelAdmin):
    list_display = (
        "device_id",
        "name",
        "is_online",
        "current_mood",
        "curiosity",
        "volume",
        "tts_voice",
        "last_seen",
    )
    list_filter = ("is_online", "current_mood", "curiosity")
    search_fields = ("device_id", "name")
    readonly_fields = ("created_at", "updated_at", "last_seen")


@admin.register(RobotCommand)
class RobotCommandAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "device",
        "command_type",
        "status",
        "created_at",
        "executed_at",
    )
    list_filter = ("command_type", "status", "device")
    search_fields = ("id", "device__device_id")
    readonly_fields = ("id", "created_at")


@admin.register(RobotEvent)
class RobotEventAdmin(admin.ModelAdmin):
    list_display = ("id", "device", "event_type", "message", "created_at")
    list_filter = ("event_type", "device")
    search_fields = ("device__device_id", "message")
    readonly_fields = ("id", "created_at")


@admin.register(ChatMessage)
class ChatMessageAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "device",
        "sender",
        "mood",
        "latency_ms",
        "created_at",
    )
    list_filter = ("sender", "mood", "device")
    search_fields = ("device__device_id", "text")
    readonly_fields = ("id", "created_at")
