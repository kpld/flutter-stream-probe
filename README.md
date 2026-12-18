# StreamProbe

[English](README.md) | [简体中文](README.zh-CN.md)

[![Flutter CI](https://github.com/kpld/flutter-stream-probe/workflows/Flutter%20CI/badge.svg)](https://github.com/kpld/flutter-stream-probe/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**StreamProbe is a Flutter streaming player and diagnostics tool. The UI is Flutter; playback runs on a hand-written Android Media3 layer bridged via Platform Channels — no player plugin.**

Paste or import an **RTSP / HLS / DASH / MP4** stream URL to play it immediately while inspecting real-time playback state, first-frame startup latency, video/audio codecs, bitrate, frame rate, dropped frames, rebuffer count/duration, estimated bandwidth, and classified playback errors — on both **Android phones** and **Android TV / set-top boxes**.

---

## Screenshots (Android TV — HK1 BOX S905X3, Android 9)

| Home (TV Grid + D-pad Focus) | Playback + Real-Time Diagnostics HUD |
|---|---|
| ![TV Home](docs/screenshots/tv_home.png) | ![TV Player Diagnostics](docs/screenshots/tv_player_diagnostics.png) |

| Paused Controls (Left Volume + Centered Play/Pause) | TV Remote Player Menu |
|---|---|
| ![TV Player Paused](docs/screenshots/tv_player_paused.png) | ![TV Player Menu](docs/screenshots/tv_player_menu.png) |

| LAN RTSP Playback (MediaMTX + FFmpeg → HK1 BOX) | Add Stream | Import M3U | Settings |
|---|---|---|---|
| ![TV Player RTSP](docs/screenshots/tv_player_rtsp.png) | ![Add Stream](docs/screenshots/tv_add_stream.png) | ![Import M3U](docs/screenshots/tv_import_m3u.png) | ![Settings](docs/screenshots/tv_settings.png) |

---

## Scope & Honest Boundaries

- **Supported platform (v1)**: Android (phones, tablets, and Android TV / set-top boxes, `minSdk >= 21`).
- **Not supported in v1**: iOS (planned for v2 once built and verified on macOS), DRM bypass / Widevine circumvention (DRM streams are only played through standard system authorization), accounts/cloud sync, EPG scraping, recording/DVR, or casting.
- **No private streams or secrets**: Built-in entries contain only public reference streams and an editable local LAN RTSP template. Any embedded URL credentials (`user:pass@host`) are masked automatically in channel lists, logs, error displays, and clipboard diagnostic exports.

---

## Features

### 1. Channel & Playlist Management
- **Built-in public test streams**: Adaptive HLS (Mux, Apple BipBop multi-track), MPEG-DASH (DASH-IF), progressive MP4 (CN-friendly `xgplayer` demo + Global `Big Buck Bunny`), public Wowza RTSP (Global), and an editable local LAN RTSP template.
- **Add / Edit stream**: Automatic protocol detection (`auto` / `hls` / `dash` / `rtsp` / `mp4`) with manual override, optional grouping, and **Test Play** before saving.
- **M3U / M3U8 import**: Import from HTTP(S) URL, local file (Android SAF document picker), or pasted raw text. Parsed entries are previewed with selection checkboxes; malformed lines and orphan `#EXTINF` tags are isolated and reported separately without aborting the import.
- **Organization & persistence**: Search, Favorites, Recently Played, context actions (Favorite, Edit, Copy Sanitized URL, Delete), persisted locally via `shared_preferences`.

### 2. Native Android Media3 Playback (Kotlin — No Player Plugin)
- Hand-written `PlayerController` built directly on **AndroidX Media3 1.5.1** (`media3-exoplayer`, `hls`, `dash`, `rtsp`, `ui`, `common`).
- Play / pause / stop, VOD seekbar, LIVE badge with live edge offset (omitted when unavailable), volume / mute, aspect ratio (`Fit` / `Fill` / `Stretch`), fullscreen toggle without recreating the player, and auto-exit when a VOD item finishes.
- Audio & subtitle track selection bridged dynamically from Media3 `Tracks`.
- RTSP configured with **UDP-first + automatic RTP-over-TCP fallback** (`setForceUseRtpTcp(false)`, `setTimeoutMs(4_000L)`), ensuring compatibility with servers that reject TCP (such as VLC's built-in RTSP server returning `461 Unsupported transport`) as well as NAT/firewall environments and Hikvision/Dahua IPCs.
- **Configurable auto-reconnect**: Exponential backoff (`2s / 5s / 10s`, configurable retry count) with live UI banner and manual Cancel; session diagnostics accumulate continuously across reconnects.
- **Human-readable error classification**: Maps `PlaybackException` into `Network Unreachable`, `Stream Not Found (404)`, `Unsupported Format`, `Decoder Error`, `Connection Timeout`, and `Unknown`, while preserving copyable raw Media3 error codes.

### 3. Real-Time Diagnostics HUD (1 Hz Throttled)
- Toggleable semi-transparent overlay displaying:
  - Protocol & sanitized URL, playback state (`Playing` / `Buffering` / `Paused` / `Ended` / `Error`, plus `LIVE` & live offset)
  - First-frame startup latency (`ms`, measured from `load` command to `onRenderedFirstFrame`)
  - Video: resolution, frame rate, rendered FPS, codec, bitrate, dropped frames
  - Audio: codec, sample rate, channel count
  - Buffer & network: current buffered duration, rebuffer count & cumulative rebuffer duration, Media3 `BandwidthMeter` estimated bandwidth (explicitly marked `(est.)`)
  - Last error (category + raw code + timestamp)
- Unavailable metrics always display `—` — **never fabricated zeros**.
- One-click sanitized plain-text export to clipboard for pasting into issues or support tickets.

### 4. Android TV & Phone Adaptation
- **Responsive layout**: Single-column touch list on phones (`< 720dp`), 3–4 column grid on Android TV / wide screens (`>= 720dp`), Leanback launcher icon & banner (`LEANBACK_LAUNCHER`).
- **Full D-pad navigation**: High-contrast cyan focus rings on cards, AppBar icons, inputs, dialogs, and player buttons; D-pad Up/Down cleanly escapes `TextField` inputs without trapping focus.
- **TV Remote Controls on Player Screen**:
  - `OK / Enter / PlayPause`: Pause / Resume (all controls remain visible while paused; auto-hide after 3s while playing)
  - `Left / Right` (tap or hold): Continuous seek `-10s / +10s` on VOD (with 800ms seek guard against stale 1 Hz position ticks); switch previous / next channel on LIVE streams
  - `Up`: Focus left-side vertical volume bar (`Up / Down` adjusts volume ±5%, `OK` mutes, `Right` moves to seek/buttons)
  - `Down`: Focus bottom control bar (`Play/Pause ↔ Aspect Ratio ↔ Tracks ↔ Diagnostics ↔ Fullscreen`)
  - `Menu / Info`: Open TV Player Menu (Diagnostics toggle, Tracks, Aspect Ratio, Mute, Fullscreen)
  - `Back`: Closes Diagnostics HUD first; when closed, exits Player cleanly back to Home (no double-pop)
- **Bilingual UI**: Automatically follows system language (`Auto` / `EN` / `中文` selectable in Settings).

---

## Architecture

```text
Flutter (Dart)
  UI / Channel & Settings Stores (ChangeNotifier) / Diagnostics HUD
        │  MethodChannel ("streamprobe/player")
        │  EventChannel  ("streamprobe/player_events")
        │  PlatformView  ("streamprobe/player_view")
Android Native Layer (Kotlin)
  PlayerController: ExoPlayer lifecycle, tracks, auto-reconnect, 1 Hz stats
  PlayerPlatformView: Media3 PlayerView (surface_type="texture_view")
        │
  AndroidX Media3 1.5.1 (ExoPlayer + HLS / DASH / RTSP)
```

See [docs/CHANNEL_CONTRACT.md](docs/CHANNEL_CONTRACT.md) for the complete MethodChannel / EventChannel specification.

---

## Design Notes

### 1. Native Layer as Single Source of Truth
Flutter never guesses playback state (`buffering` / `ready` / `playing` / `reconnecting`). Commands sent over `MethodChannel` are requests; UI state updates exclusively from native `EventChannel` events. This avoids state divergence during RTSP drops, backoff reconnects, and background/foreground transitions.

### 2. `TextureView` vs `SurfaceView` for PlatformView
`streamprobe_player_view.xml` configures Media3 `PlayerView` with `app:surface_type="texture_view"`. While `SurfaceView` can save a composition pass on some devices, its separate hardware punch-through surface frequently causes z-order glitches with semi-transparent Flutter overlays (Diagnostics HUD, control bars, error cards) and produces black frames in `adb screencap`. `TextureView` guarantees deterministic Flutter compositing at the cost of a minor GPU copy — the right trade-off for a diagnostics-first player.

### 3. Built-in `ChangeNotifier` Instead of BLoC / Riverpod
StreamProbe's state graph is compact: two persisted stores (`ChannelStore`, `SettingsStore`) and one event-driven `PlayerViewModel`. Using Flutter's built-in `ChangeNotifier` + `ListenableBuilder` keeps dependencies minimal, avoids ceremony, and makes the codebase immediately readable.

### 4. ABI Strategy & 32-bit Android TV Boxes
Release builds ship `armeabi-v7a`, `arm64-v8a`, and `x86_64` via `--split-per-abi`. Even when a set-top box uses a 64-bit SoC (such as Amlogic S905X3 on HK1 BOX), many Android 9 TV firmwares run a **32-bit user space (`armeabi-v7a`)**. Shipping `armeabi-v7a` is mandatory for real-world set-top box deployments. 32-bit x86 Android is not supported by Flutter and is not targeted.

### 5. Lifecycle, Startup & Leak Prevention
- **Fast cold start**: `runApp()` renders the first frame immediately over a dark launch background (`#0B111A`) while hydrating `SharedPreferences` asynchronously. On HK1 BOX S905X3 (Android 9, `armeabi-v7a`), Release AOT cold start drops from **10.16 s** (Debug JIT, 159 MB) to **1.58 s** (Release AOT, 16.6 MB).
- **No stream drop on rotation/fullscreen**: `MainActivity` declares `android:configChanges="orientation|keyboardHidden|keyboard|screenSize|..."` and `PlayerController` owns the `ExoPlayer` instance across view re-attachments.
- **Background/foreground**: Backgrounding pauses and releases the decoder (`onAppPaused`), saving VOD position; foregrounding restores VOD position or reconnects to the live edge (`onAppResumed`).
- **Clean disposal**: Exiting `PlayerScreen` releases `ExoPlayer` and cancels all `Handler` callbacks. Verify memory stability with `adb shell dumpsys meminfo com.streamprobe.streamprobe`.

---

## Tooling Versions

- **Flutter**: `3.50.1` (stable) / Dart SDK `^3.14.0`
- **AndroidX Media3**: `1.5.1`
- **Native language**: Kotlin (JVM 17)
- **Android minSdk**: `21` (tested on Android 9 / API 28 TV box and modern Android phones)

---

## Build & Test

```bash
# Install Dart dependencies
flutter pub get

# Static analysis (matches CI)
flutter analyze --fatal-infos

# Unit & widget tests (13 tests covering M3U parser, URL sanitizer, protocol detector, error mapper, TV D-pad focus & HUD)
flutter test

# Debug APK (fat APK with armeabi-v7a, arm64-v8a, x86_64)
flutter build apk --debug

# Release APKs split per ABI (recommended for real devices)
# - app-armeabi-v7a-release.apk (16.6 MB): 32-bit Android TV boxes (e.g. HK1 BOX S905X3)
# - app-arm64-v8a-release.apk   (18.7 MB): modern 64-bit Android phones
# - app-x86_64-release.apk      (20.0 MB): x86_64 emulators
flutter build apk --release --split-per-abi
```

---

## Device Verification

- **Verified devices**:
  - **Android TV Box**: HK1 BOX (Amlogic S905X3, Android 9, 32-bit `armeabi-v7a`) — `app-armeabi-v7a-release.apk` (16.6 MB), cold start **1,583 ms** (`adb shell am start -W`).
  - **Android Phone**: OPPO / OnePlus `PJA110` (`arm64-v8a`).

### Verification Checklist

- [x] Set-top box (HK1 BOX S905X3, Android 9, `armeabi-v7a`): full D-pad navigation, search field focus escape, play/pause with persistent pause controls, continuous seek, left vertical volume bar, player menu, layered back navigation, auto-exit on VOD end
- [x] Phone (`PJA110`): HLS / DASH / MP4 playback, portrait & landscape layouts, Auto/EN/ZH localization
- [x] Diagnostics HUD: live 1 Hz updates over `TextureView` (verified cleanly in `adb screencap`), `—` for unavailable fields, sanitized clipboard export
- [x] RTSP: LAN RTSP live playback verified on HK1 BOX (MediaMTX + FFmpeg H.264/AAC & VLC 3.0 UDP-first; seamless release-signed overwrite upgrade verified)
- [ ] Error handling: unreachable host / 404 / unsupported format category mapping & raw code copy
- [ ] Background/foreground switch, rotation, and repeated player open/close memory check (`dumpsys meminfo`)
- [ ] M3U import with malformed lines on device (unit-tested in `test/m3u_parser_test.dart`)

---

## Related Projects

- [BoxAdbTool](https://github.com/kpld/BoxAdbTool) — Android TV / set-top box ADB utility
- [kdsp-media3-demo](https://github.com/kpld/kdsp-media3-demo) — Native Android Media3 playback demo
- [private-protocol-player-demo](https://github.com/kpld/private-protocol-player-demo) — Custom / private streaming protocol player demo

---

## v2 Roadmap (Not in v1)

- iOS native `AVPlayer` backend implementing the same Platform Channel contract
- Optional `ijkplayer` engine toggle for private/custom protocols
- Structured JSON diagnostic session log export
- Picture-in-Picture (PiP)

---

## License

This project is licensed under the [MIT License](LICENSE).
