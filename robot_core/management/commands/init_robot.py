from django.core.management.base import BaseCommand

from robot_core.models import RobotDevice


class Command(BaseCommand):
    help = "Seed a default robot device (robo-01) if it does not already exist."

    def add_arguments(self, parser):
        parser.add_argument(
            "--device-id",
            default="robo-01",
            help="Unique slug identifier for the robot device (default: robo-01).",
        )
        parser.add_argument(
            "--name",
            default="Robo Companion 01",
            help="Human-readable display name for the device.",
        )
        parser.add_argument(
            "--voice",
            default="ar-EG-SalmaNeural",
            help="Default Edge TTS voice for the robot.",
        )
        parser.add_argument(
            "--token",
            default="",
            help="Optional static API token; leave empty to auto-generate one.",
        )

    def handle(self, *args, **options):
        device_id = options["device_id"]
        defaults = {
            "name": options["name"],
            "tts_voice": options["voice"],
        }
        if options["token"]:
            defaults["api_token"] = options["token"]

        device, created = RobotDevice.objects.get_or_create(
            device_id=device_id,
            defaults=defaults,
        )

        if created:
            self.stdout.write(
                self.style.SUCCESS(
                    f"Seeded robot device '{device.device_id}' "
                    f"(token: {device.api_token})"
                )
            )
        else:
            self.stdout.write(
                self.style.WARNING(
                    f"Robot device '{device.device_id}' already exists "
                    f"(token: {device.api_token})"
                )
            )
