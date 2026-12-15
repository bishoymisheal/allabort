from django.urls import re_path

from . import consumers

websocket_urlpatterns = [
    re_path(r"^ws/robot/(?P<device_id>[-\w]+)/$", consumers.RobotConsumer.as_asgi()),
    re_path(r"^ws/app/(?P<device_id>[-\w]+)/$", consumers.AppConsumer.as_asgi()),
]
