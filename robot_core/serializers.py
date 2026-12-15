from rest_framework import serializers

from .models import ChatMessage, RobotCommand, RobotDevice, RobotEvent


class RobotDeviceSerializer(serializers.ModelSerializer):
    class Meta:
        model = RobotDevice
        fields = [
            "device_id",
            "name",
            "api_token",
            "system_prompt",
            "tts_voice",
            "volume",
            "current_mood",
            "curiosity",
            "is_online",
            "last_seen",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["is_online", "last_seen", "created_at", "updated_at"]
        extra_kwargs = {
            "api_token": {"required": False, "allow_blank": True},
        }

    def get_fields(self):
        fields = super().get_fields()
        if self.instance is not None:
            fields["device_id"].read_only = True
        return fields

    def update(self, instance, validated_data):
        if "api_token" in validated_data and not validated_data["api_token"]:
            validated_data.pop("api_token")
        return super().update(instance, validated_data)


class RobotCommandSerializer(serializers.ModelSerializer):
    device_id = serializers.SlugField(source="device.device_id", read_only=True)

    class Meta:
        model = RobotCommand
        fields = [
            "id",
            "device_id",
            "command_type",
            "payload",
            "status",
            "response_data",
            "created_at",
            "executed_at",
        ]
        read_only_fields = ["id", "device_id", "created_at"]

    def get_fields(self):
        fields = super().get_fields()
        if self.instance is not None:
            fields["command_type"].required = False
        return fields

    def validate(self, attrs):
        attrs = super().validate(attrs)
        command_type = attrs.get(
            "command_type",
            self.instance.command_type if self.instance else None,
        )
        payload = attrs.get(
            "payload",
            self.instance.payload if self.instance else {},
        )
        if not isinstance(payload, dict):
            raise serializers.ValidationError({"payload": "Payload must be a JSON object."})
        if (
            self.instance is None
            and command_type == RobotCommand.CommandType.SPEAK_TEXT
            and not str(payload.get("text") or "").strip()
        ):
            raise serializers.ValidationError(
                {"payload": "speak_text commands require a non-empty 'text' field."}
            )
        return attrs


class RobotEventSerializer(serializers.ModelSerializer):
    device_id = serializers.SlugField(source="device.device_id", read_only=True)

    class Meta:
        model = RobotEvent
        fields = [
            "id",
            "device_id",
            "event_type",
            "message",
            "metadata",
            "created_at",
        ]
        read_only_fields = ["id", "device_id", "created_at"]


class ChatMessageSerializer(serializers.ModelSerializer):
    device_id = serializers.SlugField(source="device.device_id", read_only=True)
    audio_url = serializers.SerializerMethodField()

    class Meta:
        model = ChatMessage
        fields = [
            "id",
            "device_id",
            "sender",
            "text",
            "audio_url",
            "mood",
            "latency_ms",
            "created_at",
        ]
        read_only_fields = fields

    def get_audio_url(self, obj: ChatMessage) -> str | None:
        if not obj.audio_file:
            return None
        request = self.context.get("request")
        if request is not None:
            return request.build_absolute_uri(obj.audio_file.url)
        return obj.audio_file.url


class ChatMessageCreateSerializer(serializers.Serializer):
    text = serializers.CharField(allow_blank=False, trim_whitespace=True)
    sender = serializers.ChoiceField(
        choices=[ChatMessage.Sender.USER, ChatMessage.Sender.FLUTTER_TTS],
        default=ChatMessage.Sender.USER,
    )
    voice = serializers.CharField(required=False, allow_blank=True, max_length=64)


class ChatInteractionResponseSerializer(serializers.Serializer):
    user_message = ChatMessageSerializer(allow_null=True, required=False)
    robot_message = ChatMessageSerializer(allow_null=True, required=False)
    command = RobotCommandSerializer(allow_null=True, required=False)
    device = RobotDeviceSerializer()


class ClearResultSerializer(serializers.Serializer):
    deleted = serializers.IntegerField()
    files_removed = serializers.IntegerField(required=False)


class HealthCheckSerializer(serializers.Serializer):
    status = serializers.CharField()
    database = serializers.CharField()
    channel_layer = serializers.CharField()
    timestamp = serializers.DateTimeField()
