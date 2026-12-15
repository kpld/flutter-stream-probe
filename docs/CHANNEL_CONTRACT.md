# StreamProbe Platform Channel Contract

> Single source of truth for Dart ↔ Android native Media3 communication.
> Changes to commands, arguments, or event payloads must be updated here first.
> Both sides must ignore unknown fields for forward compatibility.

## Channels

| Channel | Type | Purpose |
|---|---|---|
| `streamprobe/player` | `MethodChannel` | Flutter → Native playback commands & native utility calls |
| `streamprobe/player_events` | `EventChannel` | Native → Flutter playback state, 1 Hz stats, tracks, errors, reconnect events |
| `streamprobe/player_view` | `PlatformView` | Embedded Android `PlayerView` (`surface_type="texture_view"`, `use_controller="false"`) |

---

## Commands (`streamprobe/player`)

| Method | Arguments | Return | Notes |
|---|---|---|---|
| `load` | `url: String`, `type: String` (`auto`\|`hls`\|`dash`\|`rtsp`\|`mp4`), `autoPlay: bool`, `minBufferMs: int?`, `maxBufferMs: int?`, `preferHardwareDecoder: bool?`, `startPositionMs: int?` | `null` | Loads media; resets session stats. |
| `play` | — | `null` | Starts or resumes playback. |
| `pause` | — | `null` | Pauses playback. |
| `stop` | — | `null` | Stops playback and cancels pending reconnects. |
| `seekTo` | `positionMs: int` | `null` | VOD seek only. |
| `setVolume` | `volume: double` (`0.0..1.0`) | `null` | Sets player audio volume. |
| `setMuted` | `muted: bool` | `null` | Mutes or unmutes without losing volume level. |
| `setResizeMode` | `mode: String` (`fit`\|`fill`\|`stretch`) | `null` | Maps to `RESIZE_MODE_FIT`, `RESIZE_MODE_ZOOM`, `RESIZE_MODE_FILL`. |
| `selectTrack` | `groupIndex: int`, `trackIndex: int` (`-1` to disable group) | `null` | Selects audio/subtitle track override or clears/disables. |
| `setReconnectPolicy` | `maxAttempts: int`, `delaysMs: List<int>` | `null` | Configures auto-reconnect backoff policy. |
| `cancelReconnect` | — | `null` | Cancels an active scheduled reconnect. |
| `onAppPaused` | `keepAudio: bool?` | `null` | Lifecycle hook: pauses & releases decoder (default) and records VOD position. |
| `onAppResumed` | — | `null` | Lifecycle hook: restores VOD position or reconnects live edge. |
| `pickM3uFile` | — | `Map<String, String>?` (`{name, content}`) | Opens Android SAF document picker for `.m3u` / `.m3u8` / text files. |
| `dispose` | — | `null` | Releases ExoPlayer and cancels timers/reconnects. |

---

## Events (`streamprobe/player_events`)

All events are `Map<String, Object?>` with a required `"type"` discriminator:

### 1. `state`
```json
{
  "type": "state",
  "state": "idle | buffering | ready | ended",
  "isPlaying": true,
  "isLive": false,
  "positionMs": 12340,
  "durationMs": 596480,
  "liveOffsetMs": null
}
```

### 2. `firstFrame`
```json
{
  "type": "firstFrame",
  "startupMs": 842
}
```

### 3. `stats` (throttled to 1 Hz on native side)
Fields that are unavailable MUST be `null` (never fabricated). URLs are sanitized (`user:pass@` masked).
```json
{
  "type": "stats",
  "protocol": "hls",
  "url": "https://example.com/stream.m3u8",
  "state": "ready",
  "isPlaying": true,
  "isLive": false,
  "positionMs": 15000,
  "durationMs": 596480,
  "liveOffsetMs": null,
  "videoWidth": 1920,
  "videoHeight": 1080,
  "videoFrameRate": 29.97,
  "videoCodec": "avc1.640028",
  "videoBitrate": 4200000,
  "audioCodec": "mp4a.40.2",
  "audioSampleRate": 48000,
  "audioChannelCount": 2,
  "bufferedDurationMs": 18500,
  "bufferCount": 1,
  "totalBufferDurationMs": 920,
  "startupMs": 842,
  "droppedFrames": 0,
  "renderedFps": 29.9,
  "estimatedBandwidthBps": 12500000,
  "lastError": null
}
```

### 4. `tracks`
```json
{
  "type": "tracks",
  "groups": [
    {
      "groupIndex": 0,
      "trackType": "audio | text | video",
      "tracks": [
        {
          "trackIndex": 0,
          "label": "English (AAC 2ch)",
          "language": "en",
          "codecs": "mp4a.40.2",
          "selected": true,
          "supported": true
        }
      ]
    }
  ]
}
```

### 5. `error`
```json
{
  "type": "error",
  "category": "network_unreachable | http_404 | unsupported_format | decoder_error | timeout | unknown",
  "code": "ERROR_CODE_IO_NETWORK_CONNECTION_FAILED (2001)",
  "message": "Source error",
  "willRetry": true,
  "attempt": 1,
  "timestampMs": 1765712644000
}
```

### 6. `reconnecting`
```json
{
  "type": "reconnecting",
  "attempt": 1,
  "maxAttempts": 3,
  "nextDelayMs": 2000
}
```
