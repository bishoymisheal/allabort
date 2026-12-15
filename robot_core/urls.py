from django.urls import include, path
from rest_framework.routers import DefaultRouter

from .views import (
    ChatMessageViewSet,
    HealthCheckView,
    RobotCommandViewSet,
    RobotDeviceViewSet,
    RobotEventViewSet,
)

router = DefaultRouter()
router.register(r"devices", RobotDeviceViewSet, basename="device")

command_list = RobotCommandViewSet.as_view(
    {
        "get": "list",
        "post": "create",
    }
)
command_detail = RobotCommandViewSet.as_view(
    {
        "get": "retrieve",
        "put": "update",
        "patch": "partial_update",
        "delete": "destroy",
    }
)

event_list = RobotEventViewSet.as_view(
    {
        "get": "list",
        "post": "create",
    }
)
event_clear = RobotEventViewSet.as_view({"delete": "clear"})

message_list = ChatMessageViewSet.as_view(
    {
        "get": "list",
        "post": "create",
    }
)
message_clear = ChatMessageViewSet.as_view({"delete": "clear"})

urlpatterns = [
    path("health/", HealthCheckView.as_view(), name="health-check"),
    path("", include(router.urls)),
    path(
        "devices/<slug:device_id>/commands/",
        command_list,
        name="device-command-list",
    ),
    path(
        "devices/<slug:device_id>/commands/<uuid:command_id>/",
        command_detail,
        name="device-command-detail",
    ),
    path(
        "devices/<slug:device_id>/events/",
        event_list,
        name="device-event-list",
    ),
    path(
        "devices/<slug:device_id>/events/clear/",
        event_clear,
        name="device-event-clear",
    ),
    path(
        "devices/<slug:device_id>/messages/",
        message_list,
        name="device-message-list",
    ),
    path(
        "devices/<slug:device_id>/messages/clear/",
        message_clear,
        name="device-message-clear",
    ),
]
