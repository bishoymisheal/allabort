from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from django.db import connection
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_datetime
from drf_spectacular.utils import OpenApiParameter, extend_schema, extend_schema_view
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import ChatMessage, RobotCommand, RobotDevice, RobotEvent
from .serializers import (
    ChatInteractionResponseSerializer,
    ChatMessageCreateSerializer,
    ChatMessageSerializer,
    ClearResultSerializer,
    HealthCheckSerializer,
    RobotCommandSerializer,
    RobotDeviceSerializer,
    RobotEventSerializer,
)
from .services.conversation import (
    broadcast_to_app_sync,
    dispatch_device_command,
    format_command,
    format_device_status,
    format_event,
    process_robot_interaction,
    send_to_robot_sync,
)
from .services.gemini_client import GeminiClientError
from .services.tts_service import TTSConversionError


class DeviceScopedMixin:
    """Resolve the target RobotDevice from the URL `device_id` parameter."""

    def get_device(self) -> RobotDevice:
        return get_object_or_404(RobotDevice, device_id=self.kwargs["device_id"])

    @staticmethod
    def get_base_url(request) -> str:
        return request.build_absolute_uri("/").rstrip("/")


class HealthCheckView(APIView):
    """Health check endpoint verifying database and channel layer readiness."""

    @extend_schema(responses=HealthCheckSerializer)
    def get(self, request):
        db_status = "connected"
        http_status = status.HTTP_200_OK
        try:
            with connection.cursor() as cursor:
                cursor.execute("SELECT 1")
                cursor.fetchone()
        except Exception as exc:
            db_status = f"error: {exc}"
            http_status = status.HTTP_503_SERVICE_UNAVAILABLE

        channel_layer = get_channel_layer()
        layer_name = type(channel_layer).__name__ if channel_layer else "none"
        return Response(
            {
                "status": "ok" if http_status == status.HTTP_200_OK else "degraded",
                "database": db_status,
                "channel_layer": layer_name,
                "timestamp": timezone.now(),
            },
            status=http_status,
        )


@extend_schema_view(
    list=extend_schema(summary="List registered robot devices"),
    create=extend_schema(summary="Register a new robot device"),
    retrieve=extend_schema(summary="Retrieve device state and settings"),
    update=extend_schema(summary="Update all editable device settings"),
    partial_update=extend_schema(summary="Partially update device settings"),
    destroy=extend_schema(summary="Delete a robot device"),
)
class RobotDeviceViewSet(viewsets.ModelViewSet):
    queryset = RobotDevice.objects.all()
    serializer_class = RobotDeviceSerializer
    lookup_field = "device_id"
    lookup_url_kwarg = "device_id"
    lookup_value_regex = r"[-\w]+"

    def perform_update(self, serializer):
        device = serializer.save()
        broadcast_to_app_sync(device.device_id, format_device_status(device))
        if device.is_online:
            send_to_robot_sync(
                device.device_id,
                {
                    "type": "sync_config",
                    "device_id": device.device_id,
                    "name": device.name,
                    "tts_voice": device.tts_voice,
                    "volume": device.volume,
                    "current_mood": device.current_mood,
                    "curiosity": device.curiosity,
                },
            )

    def perform_destroy(self, instance):
        for msg in instance.messages.exclude(audio_file=""):
            msg.audio_file.delete(save=False)
        instance.delete()


@extend_schema_view(
    list=extend_schema(
        summary="List commands for a robot device",
        parameters=[
            OpenApiParameter(name="status", type=str, required=False),
            OpenApiParameter(name="command_type", type=str, required=False),
        ],
    ),
    create=extend_schema(summary="Create and dispatch a command to a robot device"),
    retrieve=extend_schema(summary="Retrieve a specific robot command"),
    update=extend_schema(summary="Update command payload or status"),
    partial_update=extend_schema(summary="Partially update command payload or status"),
    destroy=extend_schema(summary="Cancel/delete a command"),
)
class RobotCommandViewSet(DeviceScopedMixin, viewsets.ModelViewSet):
    serializer_class = RobotCommandSerializer
    lookup_field = "id"
    lookup_url_kwarg = "command_id"

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False):
            return RobotCommand.objects.none()
        qs = RobotCommand.objects.select_related("device").filter(
            device__device_id=self.kwargs["device_id"]
        )
        status_filter = self.request.query_params.get("status")
        if status_filter:
            qs = qs.filter(status=status_filter)
        type_filter = self.request.query_params.get("command_type")
        if type_filter:
            qs = qs.filter(command_type=type_filter)
        return qs

    def create(self, request, *args, **kwargs):
        device = self.get_device()
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        command_type = serializer.validated_data["command_type"]
        payload = serializer.validated_data.get("payload") or {}

        try:
            command, _ = async_to_sync(dispatch_device_command)(
                device.device_id,
                command_type,
                payload,
                base_url=self.get_base_url(request),
            )
        except ValueError as exc:
            return Response({"detail": str(exc)}, status=status.HTTP_400_BAD_REQUEST)
        except TTSConversionError as exc:
            return Response({"detail": str(exc)}, status=status.HTTP_502_BAD_GATEWAY)

        output_serializer = self.get_serializer(command)
        return Response(output_serializer.data, status=status.HTTP_201_CREATED)

    def perform_update(self, serializer):
        previous_status = serializer.instance.status
        new_status = serializer.validated_data.get("status", previous_status)
        save_kwargs = {}
        if (
            new_status in (RobotCommand.Status.ACK, RobotCommand.Status.FAILED)
            and serializer.validated_data.get("executed_at") is None
            and serializer.instance.executed_at is None
        ):
            save_kwargs["executed_at"] = timezone.now()

        command = serializer.save(**save_kwargs)
        broadcast_to_app_sync(
            command.device.device_id,
            {"type": "command_update", "command": format_command(command)},
        )
        if new_status != previous_status and new_status in (
            RobotCommand.Status.ACK,
            RobotCommand.Status.FAILED,
        ):
            event = RobotEvent.objects.create(
                device=command.device,
                event_type=RobotEvent.EventType.COMMAND_ACK,
                message=f"Command {command.command_type} updated to {new_status}",
                metadata={
                    "command_id": str(command.id),
                    "command_type": command.command_type,
                    "status": new_status,
                },
            )
            broadcast_to_app_sync(
                command.device.device_id,
                {"type": "robot_event", "event": format_event(event)},
            )


@extend_schema_view(
    list=extend_schema(
        summary="List paginated events for a robot device",
        parameters=[
            OpenApiParameter(name="event_type", type=str, required=False),
        ],
    ),
    create=extend_schema(summary="Log a custom device or app event"),
)
class RobotEventViewSet(
    DeviceScopedMixin,
    mixins.ListModelMixin,
    mixins.CreateModelMixin,
    viewsets.GenericViewSet,
):
    serializer_class = RobotEventSerializer

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False):
            return RobotEvent.objects.none()
        qs = RobotEvent.objects.select_related("device").filter(
            device__device_id=self.kwargs["device_id"]
        )
        event_type = self.request.query_params.get("event_type")
        if event_type:
            qs = qs.filter(event_type=event_type)
        return qs

    def perform_create(self, serializer):
        device = self.get_device()
        event = serializer.save(device=device)
        device.last_seen = timezone.now()
        device.save(update_fields=["last_seen", "updated_at"])
        broadcast_to_app_sync(
            device.device_id,
            {"type": "robot_event", "event": format_event(event)},
        )

    @extend_schema(
        summary="Purge device event logs",
        parameters=[
            OpenApiParameter(name="event_type", type=str, required=False),
            OpenApiParameter(
                name="before",
                type=str,
                required=False,
                description="ISO-8601 timestamp cutoff; deletes events created before this time.",
            ),
        ],
        responses=ClearResultSerializer,
    )
    @action(detail=False, methods=["delete"], url_path="clear")
    def clear(self, request, device_id=None):
        device = self.get_device()
        qs = RobotEvent.objects.filter(device=device)

        event_type = request.query_params.get("event_type")
        if event_type:
            qs = qs.filter(event_type=event_type)

        before_raw = request.query_params.get("before")
        if before_raw:
            before_dt = parse_datetime(before_raw)
            if before_dt is None:
                return Response(
                    {"detail": "Invalid 'before' ISO-8601 datetime format."},
                    status=status.HTTP_400_BAD_REQUEST,
                )
            qs = qs.filter(created_at__lt=before_dt)

        deleted, _ = qs.delete()
        return Response({"deleted": deleted}, status=status.HTTP_200_OK)


@extend_schema_view(
    list=extend_schema(
        summary="List paginated chat messages for a robot device",
        parameters=[
            OpenApiParameter(name="sender", type=str, required=False),
        ],
    ),
)
class ChatMessageViewSet(
    DeviceScopedMixin,
    mixins.ListModelMixin,
    viewsets.GenericViewSet,
):
    serializer_class = ChatMessageSerializer

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False):
            return ChatMessage.objects.none()
        qs = ChatMessage.objects.select_related("device").filter(
            device__device_id=self.kwargs["device_id"]
        )
        sender = self.request.query_params.get("sender")
        if sender:
            qs = qs.filter(sender=sender)
        return qs

    @extend_schema(
        summary="Send text/simulated input or TTS speech command via REST",
        request=ChatMessageCreateSerializer,
        responses={201: ChatInteractionResponseSerializer},
    )
    def create(self, request, *args, **kwargs):
        device = self.get_device()
        input_serializer = ChatMessageCreateSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)

        text = input_serializer.validated_data["text"]
        sender = input_serializer.validated_data["sender"]
        voice = input_serializer.validated_data.get("voice", "")
        base_url = self.get_base_url(request)

        try:
            if sender == ChatMessage.Sender.FLUTTER_TTS:
                payload = {"text": text}
                if voice:
                    payload["voice"] = voice
                command, robot_msg = async_to_sync(dispatch_device_command)(
                    device.device_id,
                    RobotCommand.CommandType.SPEAK_TEXT,
                    payload,
                    base_url=base_url,
                )
                device.refresh_from_db()
                return Response(
                    {
                        "user_message": None,
                        "robot_message": ChatMessageSerializer(
                            robot_msg, context={"request": request}
                        ).data,
                        "command": RobotCommandSerializer(command).data,
                        "device": RobotDeviceSerializer(device).data,
                    },
                    status=status.HTTP_201_CREATED,
                )

            result = async_to_sync(process_robot_interaction)(
                device.device_id,
                simulated_text=text,
                base_url=base_url,
            )
            return Response(
                {
                    "user_message": ChatMessageSerializer(
                        result.user_message, context={"request": request}
                    ).data,
                    "robot_message": ChatMessageSerializer(
                        result.robot_message, context={"request": request}
                    ).data,
                    "command": None,
                    "device": RobotDeviceSerializer(result.device).data,
                },
                status=status.HTTP_201_CREATED,
            )
        except ValueError as exc:
            return Response({"detail": str(exc)}, status=status.HTTP_400_BAD_REQUEST)
        except (GeminiClientError, TTSConversionError) as exc:
            return Response({"detail": str(exc)}, status=status.HTTP_502_BAD_GATEWAY)

    @extend_schema(
        summary="Clear chat history and delete stored audio files",
        responses=ClearResultSerializer,
    )
    @action(detail=False, methods=["delete"], url_path="clear")
    def clear(self, request, device_id=None):
        device = self.get_device()
        messages = list(ChatMessage.objects.filter(device=device))
        files_removed = 0
        for msg in messages:
            if msg.audio_file:
                msg.audio_file.delete(save=False)
                files_removed += 1
        deleted, _ = ChatMessage.objects.filter(device=device).delete()
        return Response(
            {"deleted": deleted, "files_removed": files_removed},
            status=status.HTTP_200_OK,
        )
