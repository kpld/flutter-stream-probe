import 'dart:async';
import 'package:flutter/services.dart';

import '../models/player_models.dart';
import '../models/stream_type.dart';

class PickedM3uFile {
  const PickedM3uFile({required this.name, required this.content});
  final String name;
  final String content;
}

/// Thin Platform Channel wrapper implementing `docs/CHANNEL_CONTRACT.md`.
class NativePlayerBridge {
  NativePlayerBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel = methodChannel ?? const MethodChannel(methodChannelName),
        _eventChannel = eventChannel ?? const EventChannel(eventChannelName);

  static const String methodChannelName = 'streamprobe/player';
  static const String eventChannelName = 'streamprobe/player_events';
  static const String platformViewType = 'streamprobe/player_view';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  Stream<Map<Object?, Object?>>? _eventStream;

  Stream<Map<Object?, Object?>> get events {
    _eventStream ??= _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map<Object?, Object?>)
        .cast<Map<Object?, Object?>>();
    return _eventStream!;
  }

  Future<void> load({
    required String url,
    required StreamType type,
    bool autoPlay = true,
    int? minBufferMs,
    int? maxBufferMs,
    bool? preferHardwareDecoder,
    int? startPositionMs,
  }) async {
    await _methodChannel.invokeMethod<void>('load', {
      'url': url,
      'type': type.wireValue,
      'autoPlay': autoPlay,
      'minBufferMs': minBufferMs,
      'maxBufferMs': maxBufferMs,
      'preferHardwareDecoder': preferHardwareDecoder,
      'startPositionMs': startPositionMs,
    });
  }

  Future<void> play() => _methodChannel.invokeMethod<void>('play');
  Future<void> pause() => _methodChannel.invokeMethod<void>('pause');
  Future<void> stop() => _methodChannel.invokeMethod<void>('stop');

  Future<void> seekTo(int positionMs) =>
      _methodChannel.invokeMethod<void>('seekTo', {'positionMs': positionMs});

  Future<void> setVolume(double volume) =>
      _methodChannel.invokeMethod<void>('setVolume', {'volume': volume});

  Future<void> setMuted(bool muted) =>
      _methodChannel.invokeMethod<void>('setMuted', {'muted': muted});

  Future<void> setResizeMode(VideoResizeMode mode) =>
      _methodChannel.invokeMethod<void>('setResizeMode', {'mode': mode.wireValue});

  Future<void> selectTrack(int groupIndex, int trackIndex) =>
      _methodChannel.invokeMethod<void>('selectTrack', {
        'groupIndex': groupIndex,
        'trackIndex': trackIndex,
      });

  Future<void> setReconnectPolicy({
    required int maxAttempts,
    required List<int> delaysMs,
  }) =>
      _methodChannel.invokeMethod<void>('setReconnectPolicy', {
        'maxAttempts': maxAttempts,
        'delaysMs': delaysMs,
      });

  Future<void> cancelReconnect() =>
      _methodChannel.invokeMethod<void>('cancelReconnect');

  Future<void> onAppPaused({bool keepAudio = false}) =>
      _methodChannel.invokeMethod<void>('onAppPaused', {'keepAudio': keepAudio});

  Future<void> onAppResumed() =>
      _methodChannel.invokeMethod<void>('onAppResumed');

  Future<void> dispose() => _methodChannel.invokeMethod<void>('dispose');

  Future<PickedM3uFile?> pickM3uFile() async {
    final result = await _methodChannel.invokeMapMethod<String, dynamic>('pickM3uFile');
    if (result == null) return null;
    final name = result['name'] as String? ?? 'playlist.m3u';
    final content = result['content'] as String? ?? '';
    return PickedM3uFile(name: name, content: content);
  }
}
