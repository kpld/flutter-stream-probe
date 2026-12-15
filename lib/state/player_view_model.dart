import 'dart:async';
import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/channel.dart';
import '../models/player_models.dart';
import '../services/native_player_bridge.dart';

/// Holds UI-facing playback state derived strictly from native Media3 events.
/// Native Media3 is the single source of truth for playback state.
class PlayerViewModel extends ChangeNotifier {
  PlayerViewModel({
    required this.bridge,
    required this.settings,
    required Channel initialChannel,
  })  : _channel = initialChannel,
        _showDiagnostics = settings.showDiagnosticsByDefault;

  final NativePlayerBridge bridge;
  final AppSettings settings;

  StreamSubscription<Map<Object?, Object?>>? _eventSub;
  bool _disposed = false;

  Channel _channel;
  Channel get channel => _channel;

  PlaybackLifecycleState _playbackState = PlaybackLifecycleState.idle;
  PlaybackLifecycleState get playbackState => _playbackState;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  bool _isLive = false;
  bool get isLive => _isLive;

  int _positionMs = 0;
  int get positionMs => _positionMs;

  DateTime? _lastSeekAt;

  int? _durationMs;
  int? get durationMs => _durationMs;

  int? _liveOffsetMs;
  int? get liveOffsetMs => _liveOffsetMs;

  double _volume = 1.0;
  double get volume => _volume;

  bool _isMuted = false;
  bool get isMuted => _isMuted;

  VideoResizeMode _resizeMode = VideoResizeMode.fit;
  VideoResizeMode get resizeMode => _resizeMode;

  bool _showDiagnostics;
  bool get showDiagnostics => _showDiagnostics;

  PlayerStats _stats = const PlayerStats();
  PlayerStats get stats => _stats;

  List<TrackGroupInfo> _trackGroups = const [];
  List<TrackGroupInfo> get trackGroups => _trackGroups;

  PlayerErrorInfo? _activeError;
  PlayerErrorInfo? get activeError => _activeError;

  ReconnectStatus? _reconnectStatus;
  ReconnectStatus? get reconnectStatus => _reconnectStatus;

  Future<void> start() async {
    _eventSub?.cancel();
    _eventSub = bridge.events.listen(_onNativeEvent, onError: (_) {});

    await bridge.setReconnectPolicy(
      maxAttempts: settings.maxReconnectAttempts,
      delaysMs: settings.reconnectDelaysMs,
    );
    await loadChannel(_channel);
  }

  Future<void> loadChannel(Channel nextChannel) async {
    _channel = nextChannel;
    _activeError = null;
    _reconnectStatus = null;
    _trackGroups = const [];
    _positionMs = 0;
    _durationMs = null;
    _liveOffsetMs = null;
    _stats = PlayerStats(
      protocol: nextChannel.type.wireValue,
      url: nextChannel.displayUrl,
      state: PlaybackLifecycleState.buffering,
    );
    _safeNotify();

    await bridge.load(
      url: nextChannel.url,
      type: nextChannel.type,
      autoPlay: true,
      minBufferMs: settings.minBufferMs,
      maxBufferMs: settings.maxBufferMs,
      preferHardwareDecoder: settings.preferHardwareDecoder,
    );
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await bridge.pause();
    } else {
      await bridge.play();
    }
  }

  Future<void> seekTo(int targetPositionMs) async {
    if (_isLive) return;
    final clamped = _durationMs != null
        ? targetPositionMs.clamp(0, _durationMs!)
        : (targetPositionMs < 0 ? 0 : targetPositionMs);
    _positionMs = clamped;
    _lastSeekAt = DateTime.now();
    _safeNotify();
    await bridge.seekTo(clamped);
  }

  Future<void> seekRelative(int deltaMs) => seekTo(_positionMs + deltaMs);

  Future<void> adjustVolume(double delta) => setVolume(_volume + delta);

  Future<void> setVolume(double nextVolume) async {
    _volume = nextVolume.clamp(0.0, 1.0);
    if (_volume > 0 && _isMuted) {
      _isMuted = false;
      await bridge.setMuted(false);
    }
    await bridge.setVolume(_volume);
    _safeNotify();
  }

  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    await bridge.setMuted(_isMuted);
    _safeNotify();
  }

  Future<void> cycleResizeMode() async {
    _resizeMode = _resizeMode.next();
    await bridge.setResizeMode(_resizeMode);
    _safeNotify();
  }

  Future<void> selectTrack(int groupIndex, int trackIndex) async {
    await bridge.selectTrack(groupIndex, trackIndex);
  }

  Future<void> cancelReconnect() async {
    _reconnectStatus = null;
    await bridge.cancelReconnect();
    _safeNotify();
  }

  Future<void> retry() async {
    _activeError = null;
    _reconnectStatus = null;
    _safeNotify();
    await loadChannel(_channel);
  }

  void toggleDiagnostics() {
    _showDiagnostics = !_showDiagnostics;
    _safeNotify();
  }

  Future<void> handleAppPaused() => bridge.onAppPaused(keepAudio: false);
  Future<void> handleAppResumed() => bridge.onAppResumed();

  bool get _inSeekGuardWindow =>
      _lastSeekAt != null &&
      DateTime.now().difference(_lastSeekAt!) < const Duration(milliseconds: 800);

  void _onNativeEvent(Map<Object?, Object?> event) {
    if (_disposed) return;
    final type = event['type'] as String?;
    switch (type) {
      case 'state':
        _playbackState = PlaybackLifecycleState.fromWire(event['state'] as String?);
        _isPlaying = event['isPlaying'] as bool? ?? false;
        _isLive = event['isLive'] as bool? ?? false;
        if (!_inSeekGuardWindow) {
          _positionMs = (event['positionMs'] as num?)?.toInt() ?? _positionMs;
        }
        _durationMs = (event['durationMs'] as num?)?.toInt();
        _liveOffsetMs = (event['liveOffsetMs'] as num?)?.toInt();
        if (_playbackState == PlaybackLifecycleState.ready) {
          _activeError = null;
          _reconnectStatus = null;
        }
        _safeNotify();
        break;

      case 'firstFrame':
        final startup = (event['startupMs'] as num?)?.toInt();
        if (startup != null) {
          _stats = _stats.copyWith(startupMs: startup);
          _safeNotify();
        }
        break;

      case 'stats':
        final parsed = PlayerStats.fromMap(event);
        _stats = parsed;
        _playbackState = parsed.state;
        _isPlaying = parsed.isPlaying;
        _isLive = parsed.isLive;
        if (!_inSeekGuardWindow && parsed.positionMs != null) {
          _positionMs = parsed.positionMs!;
        }
        _durationMs = parsed.durationMs;
        _liveOffsetMs = parsed.liveOffsetMs;
        _safeNotify();
        break;

      case 'tracks':
        final rawGroups = event['groups'] as List<Object?>? ?? const [];
        _trackGroups = rawGroups
            .whereType<Map<Object?, Object?>>()
            .map(TrackGroupInfo.fromMap)
            .toList(growable: false);
        _safeNotify();
        break;

      case 'error':
        final err = PlayerErrorInfo.fromMap(event);
        _activeError = err;
        _stats = _stats.copyWith(lastError: err);
        if (!err.willRetry) {
          _reconnectStatus = null;
        }
        _safeNotify();
        break;

      case 'reconnecting':
        _reconnectStatus = ReconnectStatus(
          attempt: (event['attempt'] as num?)?.toInt() ?? 1,
          maxAttempts: (event['maxAttempts'] as num?)?.toInt() ??
              settings.maxReconnectAttempts,
          nextDelayMs: (event['nextDelayMs'] as num?)?.toInt() ?? 2000,
        );
        _safeNotify();
        break;

      default:
        // Forward-compatible: ignore unknown event types.
        break;
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _eventSub?.cancel();
    bridge.dispose();
    super.dispose();
  }
}
