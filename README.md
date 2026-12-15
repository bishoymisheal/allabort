# AI Companion Robot IoT Backend (Django + Channels + Gemini + Edge TTS)

Production-ready Django 5 backend for an ESP32-S3 voice-interactive robot (128x64 OLED eyes, INMP441 push-to-talk microphone, speaker/buzzer) paired with a Flutter control & monitoring mobile app over REST and WebSockets.

## Architecture Overview

- **ASGI Server:** Django 5 + DRF + Django Channels + Daphne (`config/asgi.py`).
- **Channel Layer:** Redis via `channels-redis` with automatic `InMemoryChannelLayer` fallback when Redis is unavailable locally.
- **Database:** Zero-config SQLite locally (`db.sqlite3`), with seamless PostgreSQL support via `DATABASE_URL` or `POSTGRES_*` environment variables.
- **AI & Voice Pipeline (`robot_core/services/`):**
  - `gemini_client.py`: Direct async `httpx` REST client for `generativelanguage.googleapis.com/v1beta`, comma-separated `GEMINI_API_KEYS` rotation on HTTP `429`/`403`/`400`, and immediate fallback from `gemini-3.5-flash-lite` to `gemini-2.5-flash` on HTTP `503` or 15s timeout.
  - `stt_service.py`: Transcribes ESP32 WAV/PCM audio via Gemini multimodal `inlineData` (preserving Egyptian Arabic/English dialects) or passes Wokwi `simulate_input` text directly.
  - `ai_pipeline.py`: Generates structured JSON (`reply_text`, `mood`, `curiosity`) using the device's `system_prompt` and last 10 `ChatMessage` records.
  - `tts_service.py`: Synthesizes speech with `edge-tts` (`ar-EG-SalmaNeural` default) and transcodes via `pydub` + `ffmpeg` to ESP32-ready 16kHz, 16-bit, Mono PCM WAV under `media/chats/`.
- **API Docs:** Interactive OpenAPI/Swagger UI at `/api/docs/` (`drf-spectacular`).
- **Frontend Blueprint:** Complete Flutter UI/UX style guide, screen-by-screen architecture, and feature specification in [FRONTEND_README.md](FRONTEND_README.md).

---

## 1. Quick Start (Local SQLite)

### Prerequisites
- Python 3.12+
- `ffmpeg` installed on `PATH` (required by `pydub` for MP3 -> 16kHz Mono WAV conversion)

### Setup & Run

```bash
python -m venv .venv
# Windows PowerShell:
.venv\Scripts\Activate.ps1
# Linux/macOS:
# source .venv/bin/activate

pip install -r requirements.txt
cp .env.example .env
# Edit .env and add your GEMINI_API_KEYS

python manage.py migrate
python manage.py init_robot
python manage.py runserver 0.0.0.0:8000
```

> `daphne` is placed first in `INSTALLED_APPS`, so `runserver` serves both HTTP and WebSockets automatically. If Redis is not running locally, Channels automatically logs a fallback to `InMemoryChannelLayer`.

Open Swagger UI at: `http://localhost:8000/api/docs/`

---

## 2. Production Deployment (Docker Compose + Nginx)

### Start Daphne + Redis + PostgreSQL

```bash
cp .env.example .env
# Set DJANGO_DEBUG=False, a strong DJANGO_SECRET_KEY, POSTGRES_PASSWORD, and GEMINI_API_KEYS

docker compose up -d --build
docker compose exec daphne python manage.py init_robot
```

### Nginx WebSocket Reverse-Proxy Configuration

A ready-to-use Nginx configuration is included in `nginx/nginx.conf`. Install it on your Linux VPS (e.g. `/etc/nginx/sites-available/robot-backend`) and obtain TLS certificates with Certbot:

```nginx
map $http_upgrade $connection_upgrade {
    default upgrade;
    ''      close;
}

upstream robot_daphne {
    server 127.0.0.1:8000;
}

server {
    listen 80;
    server_name robot.example.com;

    client_max_body_size 10M;

    location /static/ {
        alias /opt/ai-robot-backend/staticfiles/;
        expires 30d;
        add_header Cache-Control "public, immutable";
    }

    location /media/ {
        alias /opt/ai-robot-backend/media/;
        expires 7d;
        add_header Cache-Control "public";
    }

    location /ws/ {
        proxy_pass http://robot_daphne;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        proxy_read_timeout 86400s;
        proxy_send_timeout 86400s;
        proxy_buffering off;
    }

    location / {
        proxy_pass http://robot_daphne;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 60s;
    }
}
```

Enable and reload Nginx:

```bash
sudo ln -s /etc/nginx/sites-available/robot-backend /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx -d robot.example.com
```

---

## 3. REST API Examples (`curl`)

### Health Check
```bash
curl http://localhost:8000/api/v1/health/
```

### List & Create Devices
```bash
curl http://localhost:8000/api/v1/devices/

curl -X POST http://localhost:8000/api/v1/devices/ \
  -H "Content-Type: application/json" \
  -d '{
    "device_id": "robo-02",
    "name": "Desk Bot 02",
    "tts_voice": "ar-EG-ShakirNeural",
    "volume": 85
  }'
```

### Update Device Settings (Partial `PATCH`)
```bash
curl -X PATCH http://localhost:8000/api/v1/devices/robo-01/ \
  -H "Content-Type: application/json" \
  -d '{
    "current_mood": "HAPPY",
    "curiosity": true,
    "volume": 90
  }'
```

### Dispatch a Command (`set_eyes`, `play_buzzer`, `speak_text`, `sync_config`, `reboot`)
```bash
curl -X POST http://localhost:8000/api/v1/devices/robo-01/commands/ \
  -H "Content-Type: application/json" \
  -d '{
    "command_type": "set_eyes",
    "payload": {"mood": "HAPPY", "curiosity": true}
  }'

curl -X POST http://localhost:8000/api/v1/devices/robo-01/commands/ \
  -H "Content-Type: application/json" \
  -d '{
    "command_type": "speak_text",
    "payload": {"text": "أهلاً بك يا صديقي!"}
  }'
```

### Acknowledge a Command (HTTP Polling Fallback)
```bash
curl -X PATCH http://localhost:8000/api/v1/devices/robo-01/commands/<COMMAND_UUID>/ \
  -H "Content-Type: application/json" \
  -d '{"status": "ack", "response_data": {"ok": true}}'
```

### Send a Simulated User Message (Full AI + TTS Pipeline)
```bash
curl -X POST http://localhost:8000/api/v1/devices/robo-01/messages/ \
  -H "Content-Type: application/json" \
  -d '{"text": "إزيك النهاردة يا روبو؟"}'
```

### List / Log / Clear Events & Messages
```bash
curl "http://localhost:8000/api/v1/devices/robo-01/events/?event_type=connected"
curl -X DELETE http://localhost:8000/api/v1/devices/robo-01/events/clear/
curl "http://localhost:8000/api/v1/devices/robo-01/messages/?page=1&page_size=20"
curl -X DELETE http://localhost:8000/api/v1/devices/robo-01/messages/clear/
```

---

## 4. WebSocket Testing (`wscat`)

Install `wscat`: `npm install -g wscat`

### Connect as Physical ESP32 / Wokwi Simulator
```bash
wscat -c ws://localhost:8000/ws/robot/robo-01/
```
(Add `?token=<api_token>` when `REQUIRE_DEVICE_TOKEN=True`, and optionally `&audio_mode=binary` to receive raw binary WAV frames instead of base64 `audio_chunk` JSON frames.)

Send simulated Wokwi voice input:
```json
{"type": "simulate_input", "text": "احكيلي نكتة سريعة بالمصري"}
```

Acknowledge a received command:
```json
{"type": "command_ack", "command_id": "<COMMAND_UUID>", "status": "ack"}
```

### Connect as Flutter Mobile App
```bash
wscat -c ws://localhost:8000/ws/app/robo-01/
```

Send real-time controls:
```json
{"type": "set_eyes", "payload": {"mood": "HAPPY", "curiosity": true}}
{"type": "play_buzzer", "payload": {"freq": 1200, "duration_ms": 180}}
{"type": "speak_text", "payload": {"text": "صباح الخير!"}}
{"type": "ping_device"}
```
