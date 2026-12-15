# AI Companion Robot — Flutter Frontend Design System, Pages & Feature Specification

Complete UI/UX style guide, screen-by-screen architecture, feature specifications, and backend integration contract for the **Flutter Mobile App** controlling the **ESP32-S3 AI Voice Robot**.

> **Backend Companion:** See [README.md](README.md) for Django + Channels server setup, and `/api/docs/` for interactive OpenAPI/Swagger documentation.

---

## 1. Visual Identity & Style Guide

### Design Direction: *Tactile OLED Hardware Studio*
The app is designed as a **dark-first physical hardware companion**. Its visual language mirrors the robot's physical **128×64 monochrome OLED eye display** embedded inside a matte-slate enclosure—combining crisp pixel-inspired telemetry, high-contrast status indicators, smooth micro-animations, and full **Egyptian Arabic (`ar-EG` RTL) + English (`en` LTR)** support.

### 1.1 Color Tokens

#### Dark Theme (Default)
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `bgPrimary` | `#0B0F17` | Main scaffold background |
| `bgSurface` | `#131A26` | Primary cards, bottom bar, message surfaces |
| `bgElevated` | `#1B2434` | Modals, sheets, input bars, active chips |
| `borderSubtle` | `#243044` | 1px card hairlines and dividers |
| `textPrimary` | `#F1F5F9` | Primary headings, chat text, values |
| `textSecondary` | `#94A3B8` | Subtitles, timestamps, metadata labels |
| `textMuted` | `#64748B` | Disabled controls, offline states |
| `accentPrimary` | `#00E5FF` | OLED Cyan — primary CTAs, active tabs, user focus |
| `accentSecondary` | `#2EF2B2` | Electric Mint — live signals, confirmations |

#### Light Theme (Optional Toggle)
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `bgPrimary` | `#F8FAFC` | Main scaffold background |
| `bgSurface` | `#FFFFFF` | Cards & panels |
| `bgElevated` | `#EEF2F7` | Input containers & secondary surfaces |
| `borderSubtle` | `#E2E8F0` | 1px hairlines |
| `textPrimary` | `#0F172A` | Primary text |
| `textSecondary` | `#475569` | Secondary labels |
| `accentPrimary` | `#0284C7` | High-contrast Cyan/Blue for light backgrounds |

#### Semantic Mood & Robot State Palette (Synced with `RobotDevice.current_mood`)
| Enum / State | Color Hex | Glow / Surface Tint | OLED Eye Visual Behavior |
| :--- | :--- | :--- | :--- |
| `DEFAULT` | `#00E5FF` | `rgba(0, 229, 255, 0.14)` | Rounded-rectangle calm blinking eyes |
| `HAPPY` | `#2EF2B2` | `rgba(46, 242, 178, 0.14)` | Upward-curved crescent happy eyes |
| `ANGRY` | `#EF4444` | `rgba(239, 68, 68, 0.14)` | Inward-slanted sharp brows |
| `TIRED` | `#F59E0B` | `rgba(245, 158, 11, 0.14)` | Half-lidded drooping sleepy eyes |
| `curiosity = true` | `#A855F7` | `rgba(168, 85, 247, 0.14)` | Asymmetric raised eye + subtle radar badge |
| `listening` | `#06B6D4` | Pulsing cyan ring | Animated microphone waveform bars |
| `thinking` | `#8B5CF6` | Rotating violet arc | Animated orbital dots inside OLED frame |
| `speaking` | `#10B981` | Equalizer pulse | Animated mouth/soundwave bars synced with audio |
| `online` / `ack` | `#22C55E` | `rgba(34, 197, 94, 0.15)` | Solid glowing status dot |
| `offline` / `failed` | `#F43F5E` | `rgba(244, 63, 94, 0.15)` | Hollow/muted indicator or error badge |

---

### 1.2 Typography & Bilingual RTL/LTR Rules

- **English / Display Font:** `Space Grotesk` (headings, hero counters, device names)
- **Body / UI Font:** `Inter` (controls, settings, descriptions)
- **Arabic Font:** `Cairo` or `IBM Plex Sans Arabic` (used automatically for Arabic UI locale and any Arabic chat bubble / TTS preview)
- **Telemetry / Monospace Font:** `JetBrains Mono` (`device_id`, UUIDs, latency `ms`, frequencies `Hz`, JSON logs)

#### Type Scale
| Style | Size / Line Height | Weight | Usage |
| :--- | :--- | :--- | :--- |
| `displayTitle` | `26sp / 32sp` | Bold (`700`) | Screen titles, device hero title |
| `sectionHeader` | `18sp / 24sp` | SemiBold (`600`) | Card titles, modal headers |
| `cardTitle` | `15sp / 20sp` | SemiBold (`600`) | List tiles, mood card labels |
| `body` | `14sp / 21sp` | Regular (`400`) | Chat messages, prompts, descriptions |
| `caption` | `12sp / 16sp` | Medium (`500`) | Timestamps, secondary statuses |
| `monoBadge` | `11sp / 14sp` | Medium (`500`) | `robo-01`, `840 ms`, `16kHz WAV`, event types |

#### Bidirectional Text Rule
- Each `ChatMessage` bubble MUST detect text direction independently using RTL Unicode detection (e.g., `intl` `Bidi.detectRtlDirectionality(text)`) so **Egyptian Arabic** bubbles render right-aligned internally (`TextDirection.rtl`) while **English** bubbles render `TextDirection.ltr`, regardless of the app's global UI language.

---

### 1.3 Layout, Spacing, Radii & Motion

- **Spacing Grid:** `4px` base unit (`4, 8, 12, 16, 20, 24, 32`). Standard screen horizontal padding: `16dp`.
- **Corner Radii:**
  - Hero OLED Monitor Card: `24dp`
  - Standard Cards & Containers: `18dp`
  - Input Fields & Buttons: `14dp`
  - Status Pills / Filter Chips: `999dp` (full capsule)
- **Borders & Surfaces:** Prefer `1px` `borderSubtle` outlines with subtle background elevation over heavy drop shadows in dark mode.
- **Touch Targets:** Minimum `48×48dp` for all interactive hardware triggers; primary buttons `52dp` height.
- **Motion & Micro-Animations:**
  - OLED eye transitions: `250ms` `Curves.easeOutCubic` interpolation + natural idle blink every `3.5s–5s`.
  - Voice activity rings (`listening` / `speaking`): smooth `60fps` custom painter / `AnimationController`.
  - Haptic feedback (`HapticFeedback.lightImpact()` / `mediumImpact()`) on mood changes, buzzer triggers, and command ACKs.

---

## 2. Navigation Architecture

```text
AppLaunch (Health Check + Saved Server URL / Active Device)
  │
  ├──▶ [If no saved device or user taps Switch Device]
  │      └──▶ DevicesFleetPage (/api/v1/devices/)
  │
  └──▶ MainShell (Persistent Top Connection AppBar + 4-Tab Bottom Navigation)
         ├── Tab 1: Cockpit (DashboardPage)      — Live OLED, Eyes, Buzzer, Quick Speak, Ping
         ├── Tab 2: Voice Chat (ChatPage)        — AI Chat + Audio Waveform Player + Simulation
         ├── Tab 3: Commands (CommandsPage)      — Live Command Queue, Filters, ACKs, Retries
         ├── Tab 4: Events (EventsPage)          — Real-Time Telemetry Log & Clear Tools
         └── Pushed Route (AppBar Gear Icon):
                └── SettingsPage                 — Brain Prompt, Voice, Volume, Token, Theme
```

### Persistent Top Status Bar (Shared Across All 4 Tabs)
- **Left:** Active device selector pill (`robo-01 ▾` — opens quick device switcher sheet) + live `is_online` pulsing green/gray dot.
- **Center/Right:**
  - WebSocket live indicator (`WS Live` / `Reconnecting...`)
  - Last measured ping latency chip (`24 ms` when pinged)
  - Settings gear button (`SettingsPage`)

---

## 3. Complete Screen-by-Screen & Feature Specifications

### 3.1 Page 1 — Device Fleet & Pairing (`DevicesPage`)
**Purpose:** Discover, register, test server connectivity, switch between robots, and delete devices.

- **Backend Endpoints:**
  - `GET /api/v1/health/` (Server & channel-layer health banner)
  - `GET /api/v1/devices/?page=1&page_size=20`
  - `POST /api/v1/devices/`
  - `DELETE /api/v1/devices/<device_id>/`
- **UI Components & Features:**
  1. **Server Connection Bar:** Displays current backend URL (e.g., `http://192.168.1.50:8000` or `https://robot.example.com`) with an edit modal and **Test Connection** button calling `GET /api/v1/health/` (shows `database: connected` and `channel_layer: RedisChannelLayer` or `InMemoryChannelLayer`).
  2. **Device Cards List (Pull-to-Refresh + Pagination):**
     - Mini animated OLED eye preview matching `current_mood` & `curiosity`
     - `name` + monospace `device_id` badge
     - Online/Offline pill (`is_online`) + relative `last_seen` timestamp
     - Current `tts_voice` and `volume%` chips
     - Tap card -> sets active device, opens `/ws/app/<device_id>/`, navigates to `DashboardPage`
     - Swipe / menu -> Delete device (with confirmation dialog)
  3. **Register New Robot Sheet (`+ Add Robot` FAB):**
     - `device_id` input (slug validation `^[a-zA-Z0-9_-]+$`, e.g. `robo-02`)
     - `name` input (e.g. `Desk Bot`)
     - `tts_voice` dropdown (Egyptian Arabic & English presets)
     - `volume` slider (`0–100`, default `80`)
     - `system_prompt` multiline editor with quick persona presets
     - Optional `api_token` (auto-generated by backend if left blank)

---

### 3.2 Page 2 — Live Robot Cockpit (`DashboardPage`)
**Purpose:** Real-time hardware monitor and instant remote control over `/ws/app/<device_id>/`.

- **Backend Integration:**
  - WebSocket `/ws/app/<device_id>/` (Primary real-time channel)
  - REST fallback `PATCH /api/v1/devices/<device_id>/` & `POST /api/v1/devices/<device_id>/commands/`
- **Sections & Features:**
  1. **Hero 128×64 OLED Simulator Card:**
     - Dark bezel hardware frame (`#05080E`) with subtle dot-matrix texture and `CustomPainter` rendering the robot's two eyes.
     - Reacts in real time to `device_status` (`current_mood`, `curiosity`) and `robot_state` (`idle`, `listening`, `thinking`, `speaking`).
     - Top overlay chips: State badge (`LISTENING`, `THINKING`, `SPEAKING`, `IDLE`) + **Ping Robot** button (`ping_device` -> animates round-trip `latency_ms` from `ping_result`).
     - Bottom status strip: Shows last spoken snippet when `robot_state.state == "speaking"`.
  2. **Eye Expression & Curiosity Controller (`set_eyes`):**
     - `2×2` tactile grid of mood buttons: `DEFAULT`, `HAPPY`, `ANGRY`, `TIRED` with custom eye icons and semantic border glow on the active mood.
     - **Curiosity Mode Toggle Switch:** Sends `{"type": "set_eyes", "payload": {"mood": currentMood, "curiosity": val}}`.
     - Shows inline command delivery feedback (`Sending...` -> `Sent` -> `Ack ✓` via `command_update`).
  3. **Buzzer Soundboard (`play_buzzer`):**
     - Quick-tap sound presets:
       - `Happy Chime` (`freq: 1318, duration_ms: 140, pattern: "happy"`)
       - `Quick Beep` (`freq: 1000, duration_ms: 120, pattern: "beep"`)
       - `Alert` (`freq: 1800, duration_ms: 300, pattern: "alert"`)
       - `Low Boop` (`freq: 330, duration_ms: 220, pattern: "angry"`)
     - Expandable **Custom Tone Drawer:** Frequency slider (`200–4000 Hz`) + Duration slider (`50–1000 ms`) + `Play Tone` button.
  4. **Quick Speak Launcher (`speak_text`):**
     - Single-line text bar (`"خلّي الروبوت يتكلم..."` / `"Make robot say..."`) + Send icon (`{"type": "speak_text", "payload": {"text": "..."}}`).
     - Horizontal scrollable quick-phrase chips (`"أهلاً يا بطل!"`, `"أنا جاهز"`, `"صباح الفل!"`).
  5. **Hardware Quick Actions Row:**
     - Inline **Volume Slider (`0–100`)** with debounced `PATCH /api/v1/devices/<device_id>/`.
     - **Sync Config** button (`{"type": "sync_config"}`) to push fresh settings to ESP32.
     - **Reboot ESP32** button (`{"type": "reboot"}`) guarded by a red confirmation dialog.

---

### 3.3 Page 3 — AI Voice Chat & Simulation (`ChatPage`)
**Purpose:** Conversational history, audio playback of robot TTS responses, and text/TTS testing without needing physical mic input.

- **Backend Integration:**
  - `GET /api/v1/devices/<device_id>/messages/?page=1&page_size=20` (optional `?sender=`)
  - `POST /api/v1/devices/<device_id>/messages/`
  - `DELETE /api/v1/devices/<device_id>/messages/clear/`
  - Live WebSocket `chat_message` & `robot_state` updates
- **UI Components & Features:**
  1. **Filter & Clear Header:**
     - Sender filter pills: `All`, `Voice / AI` (`user` + `robot`), `Remote TTS` (`flutter_tts`).
     - Clear History action -> confirmation sheet -> `DELETE /messages/clear/` showing toast `"Cleared N messages and X audio files"`.
  2. **Message Bubbles:**
     - **`user` Bubble (Right-aligned):** Cyan/slate accent bubble showing what the user spoke to the ESP32 mic or simulated via text, plus timestamp.
     - **`robot` Bubble (Left-aligned):** Elevated dark card with robot avatar, mood pill (`HAPPY`, `TIRED`, etc.), latency chip (`latency_ms` ms), bidirectional text (`RTL` for Arabic, `LTR` for English), and **Embedded Audio Player** when `audio_url != null`:
       - Play / Pause toggle
       - Animated progress bar / fake-or-sampled waveform scrubber
       - Duration display (`0:03`)
       - Single-active-player lock (tapping play on a new bubble pauses any currently playing bubble)
     - **`flutter_tts` Bubble (Distinct Teal-Bordered Card):** Tagged `Remote TTS` with text, timestamp, and embedded `audio_url` player.
  3. **Live Typing / Thinking Indicator:**
     - Shown automatically at the bottom of the list whenever `robot_state` is `listening`, `thinking`, or `speaking`.
  4. **Dual-Mode Composer Bar:**
     - Segmented mode switch above/beside input:
       - **`Ask AI (Simulate)`** (`sender: "user"`): Calls `POST /messages/` -> runs full Gemini AI + Edge TTS + streams audio to ESP32 if online.
       - **`Speak Only (TTS)`** (`sender: "flutter_tts"`): Speaks exact text directly on the robot without calling Gemini AI.
     - Disables send button with loading spinner while request is in flight (handles `502` Gemini/TTS errors with retry snackbar).

---

### 3.4 Page 4 — Command Queue & History (`CommandsPage`)
**Purpose:** Inspect every command sent to the ESP32, monitor ACK statuses, and support HTTP fallback / retries.

- **Backend Integration:**
  - `GET /api/v1/devices/<device_id>/commands/?status=&command_type=&page=1`
  - `POST /api/v1/devices/<device_id>/commands/`
  - `PATCH /api/v1/devices/<device_id>/commands/<command_id>/`
  - `DELETE /api/v1/devices/<device_id>/commands/<command_id>/`
  - Real-time `command_update` WebSocket events
- **Features:**
  1. **Dual Filter Strip:**
     - Status chips: `All`, `pending`, `sent`, `ack`, `failed`
     - Command type dropdown/chips: `set_eyes`, `play_buzzer`, `speak_text`, `sync_config`, `reboot`
  2. **Command Timeline Cards:**
     - Command icon + `command_type` badge + status pill (`pending` amber, `sent` blue, `ack` green, `failed` red)
     - Monospace UUID short tag + `created_at` & `executed_at` (with execution delta calculation if both exist)
     - Expandable accordion showing formatted `payload` JSON and `response_data` JSON
     - Quick actions:
       - **Resend / Retry** (dispatches a fresh `POST /commands/` with the same `command_type` and `payload`)
       - **Delete / Cancel** (`DELETE /commands/<id>/`)
       - **Mark Failed / Ack** manual override menu (`PATCH /commands/<id>/`) for debugging

---

### 3.5 Page 5 — Event Telemetry & Diagnostics (`EventsPage`)
**Purpose:** Real-time observability into ESP32 lifecycle, mic triggers, AI pipeline stages, and errors.

- **Backend Integration:**
  - `GET /api/v1/devices/<device_id>/events/?event_type=&page=1`
  - `POST /api/v1/devices/<device_id>/events/`
  - `DELETE /api/v1/devices/<device_id>/events/clear/`
  - Real-time `robot_event` WebSocket frames
- **Features:**
  1. **Live Stream Banner:** Toggleable auto-scroll switch (`Live Tail ON`) when new `robot_event` frames arrive over WebSocket.
  2. **Event Type Filter Chips:** `All`, `connected`, `disconnected`, `button_pressed`, `listening`, `thinking`, `speaking`, `command_ack`, `error`.
  3. **Event Log Rows:**
     - Color-coded left accent bar + icon per `event_type`
     - Event badge + `message` + exact `HH:mm:ss.SSS` monospace timestamp
     - Tap row to expand `metadata` JSON card (e.g., `latency_ms`, `mood`, `command_id`)
  4. **Diagnostic Actions:**
     - **Log Custom Event** dialog (`POST /events/`) for QA/testing
     - **Purge Logs Sheet (`DELETE /events/clear/`):**
       - Clear All Events
       - Clear Only Selected `event_type` (e.g. `error` or `connected`)
       - Clear Older Than Date/Time (`?before=<ISO-8601>`)

---

### 3.6 Page 6 — Robot Brain, Voice & App Settings (`SettingsPage`)
**Purpose:** Configure AI personality, Edge TTS voice, hardware volume, ESP32 auth token, and mobile app preferences.

- **Backend Integration:**
  - `GET /api/v1/devices/<device_id>/`
  - `PUT / PATCH /api/v1/devices/<device_id>/` (Backend automatically broadcasts `device_status` to app and pushes `sync_config` to ESP32 if online)
- **Sections & Features:**
  1. **Identity & Personality (`name`, `system_prompt`):**
     - Editable `name` field
     - Multiline `system_prompt` editor + **Personality Preset Chips**:
       - *Egyptian Friendly Companion* (default)
       - *Kids Storyteller (Arabic)*
       - *Productivity & Focus Coach*
       - *Tech & Robotics Geek*
  2. **Speech & Audio (`tts_voice`, `volume`):**
     - Voice selector cards with language & gender labels:
       - `ar-EG-SalmaNeural` (Egyptian Arabic — Female, Default)
       - `ar-EG-ShakirNeural` (Egyptian Arabic — Male)
       - `ar-SA-ZariyahNeural` (Saudi Arabic — Female)
       - `ar-SA-HamedNeural` (Saudi Arabic — Male)
       - `en-US-JennyNeural` (English US — Female)
       - `en-US-GuyNeural` (English US — Male)
       - `+ Custom Edge TTS Voice ID` text input
     - **Test Voice** button (triggers `speak_text` sample on device or previews TTS)
     - **Speaker Volume Slider (`0–100%`)**
  3. **Default Expression (`current_mood`, `curiosity`):**
     - Set resting mood (`DEFAULT`, `HAPPY`, `ANGRY`, `TIRED`) and default `curiosity` state
  4. **ESP32 Firmware Connection Card:**
     - Copyable `device_id`
     - Masked `api_token` with Reveal & Copy buttons
     - Copyable Robot WebSocket URLs:
       - Base64 JSON audio: `ws(s)://<host>/ws/robot/<device_id>/?token=<api_token>`
       - Raw binary WAV: `ws(s)://<host>/ws/robot/<device_id>/?token=<api_token>&audio_mode=binary`
  5. **Mobile App Preferences (Local Storage):**
     - Theme Mode: `Dark OLED (Default)` / `Light` / `System`
     - App Language: `English` / `العربية (RTL)`
     - Server Base URL & Auto-Reconnect toggle

---

## 4. Flutter Engineering & State Architecture

### 4.1 Recommended Packages (`pubspec.yaml`)
```yaml
dependencies:
  flutter_riverpod: ^2.6.1       # State & reactive WebSocket streams
  dio: ^5.7.0                    # REST client with interceptors & timeouts
  web_socket_channel: ^3.0.1     # Real-time /ws/app/<device_id>/ socket
  just_audio: ^0.9.40            # 16kHz Mono WAV playback from audio_url
  shared_preferences: ^2.3.3     # Base URL, active device_id, theme, locale
  intl: ^0.19.0                  # Date formatting & Bidi RTL text detection
  google_fonts: ^6.2.1           # Space Grotesk, Inter, Cairo, JetBrains Mono
```

### 4.2 Recommended Folder Structure
```text
lib/
├── main.dart
├── app/
│   ├── theme/
│   │   ├── app_colors.dart        # Dark/Light + semantic mood color tokens
│   │   ├── app_typography.dart    # Space Grotesk, Inter, Cairo, JetBrains Mono
│   │   └── app_theme.dart
│   ├── router/
│   │   └── app_router.dart        # BottomNav shell + Settings + Devices routes
│   └── l10n/                      # EN & AR ARB localization files
├── core/
│   ├── network/
│   │   ├── api_client.dart        # Dio wrapper + error mapping + base URL config
│   │   ├── ws_client.dart         # Auto-reconnecting /ws/app/<device_id>/ client
│   │   └── audio_player_service.dart
│   └── widgets/
│       ├── oled_eye_canvas.dart   # CustomPainter 128x64 OLED eye simulator
│       ├── status_pill.dart
│       └── json_viewer_card.dart
├── data/
│   ├── models/
│   │   ├── robot_device.dart
│   │   ├── robot_command.dart
│   │   ├── robot_event.dart
│   │   └── chat_message.dart
│   └── repositories/
│       └── robot_repository.dart  # Unified REST + WS stream synchronization
└── features/
    ├── devices/                   # DevicesPage & AddDeviceSheet
    ├── dashboard/                 # DashboardPage (Cockpit, Eyes, Buzzer, Quick Speak)
    ├── chat/                      # ChatPage (Bubbles, WAV player, Dual composer)
    ├── commands/                  # CommandsPage (Filters, ACK lifecycle, retries)
    ├── events/                    # EventsPage (Live log stream, metadata, purge)
    └── settings/                  # SettingsPage (Prompt, TTS Voice, Token, Theme)
```

---

## 5. Exact Backend Contract Reference

### 5.1 REST Endpoints (`/api/v1/`)

| Feature | Method & Path | Query / Body Params |
| :--- | :--- | :--- |
| Health | `GET /api/v1/health/` | — |
| Devices List | `GET /api/v1/devices/` | `?page=&page_size=` |
| Register Device | `POST /api/v1/devices/` | `{device_id, name, api_token?, system_prompt?, tts_voice?, volume?, current_mood?, curiosity?}` |
| Device Detail | `GET /api/v1/devices/<device_id>/` | — |
| Update Device | `PUT / PATCH /api/v1/devices/<device_id>/` | `{name?, system_prompt?, tts_voice?, volume?, current_mood?, curiosity?, api_token?}` |
| Delete Device | `DELETE /api/v1/devices/<device_id>/` | — |
| Commands List | `GET /api/v1/devices/<device_id>/commands/` | `?status=&command_type=&page=&page_size=` |
| Dispatch Command | `POST /api/v1/devices/<device_id>/commands/` | `{command_type, payload}` (`speak_text` requires `payload.text`) |
| Command Detail/Update | `GET / PUT / PATCH / DELETE /api/v1/devices/<device_id>/commands/<command_id>/` | `{payload?, status?, response_data?, executed_at?}` |
| Events List | `GET /api/v1/devices/<device_id>/events/` | `?event_type=&page=&page_size=` |
| Log Event | `POST /api/v1/devices/<device_id>/events/` | `{event_type, message, metadata?}` |
| Purge Events | `DELETE /api/v1/devices/<device_id>/events/clear/` | `?event_type=&before=<ISO-8601>` |
| Chat List | `GET /api/v1/devices/<device_id>/messages/` | `?sender=&page=&page_size=` |
| Send Message / TTS | `POST /api/v1/devices/<device_id>/messages/` | `{text, sender?: "user"|"flutter_tts", voice?}` |
| Clear Chat + WAVs | `DELETE /api/v1/devices/<device_id>/messages/clear/` | — |

> **Pagination Envelope:** All list endpoints return `{ "count": int, "next": url|null, "previous": url|null, "results": [...] }` (`page_size` default `20`, max `100`).

---

### 5.2 App WebSocket Protocol (`/ws/app/<device_id>/`)

#### Incoming Frames (Backend -> Flutter)
```json
// 1. Sent on connect & whenever online status / mood / settings change
{
  "type": "device_status",
  "device_id": "robo-01",
  "name": "Robo Companion 01",
  "tts_voice": "ar-EG-SalmaNeural",
  "volume": 80,
  "current_mood": "HAPPY",
  "curiosity": true,
  "is_online": true,
  "last_seen": "2026-12-15T16:00:00Z",
  "updated_at": "2026-12-15T16:00:00Z"
}

// 2. Live voice/AI pipeline state
{
  "type": "robot_state",
  "state": "listening | thinking | speaking | idle",
  "mood": "HAPPY",
  "curiosity": true,
  "text": "أهلاً بك يا صديقي!",
  "latency_ms": 842,
  "buzzer": {"pattern": "happy", "freq": 1318, "duration_ms": 140}
}

// 3. New chat message (user, robot, or flutter_tts)
{
  "type": "chat_message",
  "message": {
    "id": "uuid",
    "device_id": "robo-01",
    "sender": "robot",
    "text": "أهلاً بك يا صديقي!",
    "audio_url": "/media/chats/abc123.wav",
    "mood": "HAPPY",
    "latency_ms": 842,
    "created_at": "2026-12-15T16:00:01Z"
  }
}

// 4. Command creation or ACK update
{
  "type": "command_update",
  "command": {
    "id": "uuid",
    "device_id": "robo-01",
    "command_type": "set_eyes",
    "payload": {"mood": "HAPPY", "curiosity": true},
    "status": "ack",
    "response_data": {"ok": true},
    "created_at": "2026-12-15T16:00:00Z",
    "executed_at": "2026-12-15T16:00:00.120Z"
  }
}

// 5. Device event log entry
{
  "type": "robot_event",
  "event": {
    "id": "uuid",
    "device_id": "robo-01",
    "event_type": "connected",
    "message": "Robot connected over WebSocket",
    "metadata": {},
    "created_at": "2026-12-15T16:00:00Z"
  }
}

// 6. Latency ping result
{
  "type": "ping_result",
  "device_id": "robo-01",
  "ping_id": "p1",
  "is_online": true,
  "latency_ms": 28
}
```

#### Outgoing Control Frames (Flutter -> Backend)
```json
{"type": "set_eyes", "payload": {"mood": "HAPPY", "curiosity": true}}
{"type": "play_buzzer", "payload": {"freq": 1318, "duration_ms": 140, "pattern": "happy"}}
{"type": "speak_text", "payload": {"text": "صباح الخير!", "voice": "ar-EG-SalmaNeural"}}
{"type": "sync_config", "payload": {}}
{"type": "reboot", "payload": {}}
{"type": "ping_device", "ping_id": "p1"}
```

---

## 6. Reliability & UX Edge Cases Checklist

1. **WebSocket Reconnect & State Rehydration:** Reconnect `/ws/app/<device_id>/` with exponential backoff (`1s`, `2s`, `4s`, ..., `30s`) when network drops or `AppLifecycleState.resumed` fires; re-fetch `GET /devices/<device_id>/` and latest messages/commands on reconnect so no events missed during downtime are lost.
2. **Audio URL Normalization:** `ChatMessage.audio_url` over WebSocket may arrive as a relative path (`/media/chats/<file>.wav`), while REST returns an absolute URL. Always normalize relative paths in Flutter by prefixing the configured `baseUrl` origin (`Uri.parse(baseUrl).resolve(audioUrl)`).
3. **Offline Robot Graceful Degradation:** When `is_online == false`, keep the Cockpit controls usable (`POST /commands/` queues commands as `pending` for ESP32 HTTP polling fallback) and display a subtle `"Device Offline — commands will queue"` banner; `ping_device` immediately reflects offline status.
4. **Pagination & Deduplication:** Because real-time WebSocket frames (`chat_message`, `command_update`, `robot_event`) and REST pagination (`GET`) can overlap, upsert items by UUID `id` into reactive maps/lists sorted by `created_at` descending.
5. **Security:** Store `api_token` and server credentials using `flutter_secure_storage` if auth/token verification (`REQUIRE_DEVICE_TOKEN=True`) is enabled in production, and always use `https://` + `wss://` behind Nginx + Certbot on VPS deployments.
