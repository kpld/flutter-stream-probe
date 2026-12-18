import '../core/url_sanitizer.dart';

const String kEmptyMetric = '—';

enum VideoResizeMode {
  fit('fit'),
  fill('fill'),
  stretch('stretch');

  const VideoResizeMode(this.wireValue);
  final String wireValue;

  VideoResizeMode next() {
    final idx = VideoResizeMode.values.indexOf(this);
    return VideoResizeMode.values[(idx + 1) % VideoResizeMode.values.length];
  }
}

enum PlaybackLifecycleState {
  idle,
  buffering,
  ready,
  ended;

  static PlaybackLifecycleState fromWire(String? value) {
    switch (value?.toLowerCase()) {
      case 'buffering':
        return PlaybackLifecycleState.buffering;
      case 'ready':
        return PlaybackLifecycleState.ready;
      case 'ended':
        return PlaybackLifecycleState.ended;
      default:
        return PlaybackLifecycleState.idle;
    }
  }
}

class PlayerErrorInfo {
  const PlayerErrorInfo({
    required this.category,
    required this.code,
    required this.message,
    required this.timestampMs,
    this.willRetry = false,
    this.attempt = 0,
  });

  final String category;
  final String code;
  final String message;
  final int timestampMs;
  final bool willRetry;
  final int attempt;

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  factory PlayerErrorInfo.fromMap(Map<Object?, Object?> map) {
    return PlayerErrorInfo(
      category: map['category'] as String? ?? 'unknown',
      code: map['code'] as String? ?? 'UNKNOWN',
      message: UrlSanitizer.sanitize(map['message'] as String? ?? ''),
      timestampMs: (map['timestampMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      willRetry: map['willRetry'] as bool? ?? false,
      attempt: (map['attempt'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReconnectStatus {
  const ReconnectStatus({
    required this.attempt,
    required this.maxAttempts,
    required this.nextDelayMs,
  });

  final int attempt;
  final int maxAttempts;
  final int nextDelayMs;
}

class TrackOption {
  const TrackOption({
    required this.trackIndex,
    required this.label,
    this.language,
    this.codecs,
    required this.selected,
    required this.supported,
  });

  final int trackIndex;
  final String label;
  final String? language;
  final String? codecs;
  final bool selected;
  final bool supported;

  factory TrackOption.fromMap(Map<Object?, Object?> map) {
    return TrackOption(
      trackIndex: (map['trackIndex'] as num?)?.toInt() ?? 0,
      label: map['label'] as String? ?? 'Track',
      language: map['language'] as String?,
      codecs: map['codecs'] as String?,
      selected: map['selected'] as bool? ?? false,
      supported: map['supported'] as bool? ?? true,
    );
  }
}

class TrackGroupInfo {
  const TrackGroupInfo({
    required this.groupIndex,
    required this.trackType,
    required this.tracks,
  });

  final int groupIndex;
  final String trackType; // audio | text | video
  final List<TrackOption> tracks;

  factory TrackGroupInfo.fromMap(Map<Object?, Object?> map) {
    final rawTracks = map['tracks'] as List<Object?>? ?? const [];
    return TrackGroupInfo(
      groupIndex: (map['groupIndex'] as num?)?.toInt() ?? 0,
      trackType: map['trackType'] as String? ?? 'unknown',
      tracks: rawTracks
          .whereType<Map<Object?, Object?>>()
          .map(TrackOption.fromMap)
          .toList(),
    );
  }
}

class PlayerStats {
  const PlayerStats({
    this.protocol,
    this.url,
    this.state = PlaybackLifecycleState.idle,
    this.isPlaying = false,
    this.isLive = false,
    this.positionMs,
    this.durationMs,
    this.liveOffsetMs,
    this.videoWidth,
    this.videoHeight,
    this.videoFrameRate,
    this.videoCodec,
    this.videoBitrate,
    this.audioCodec,
    this.audioSampleRate,
    this.audioChannelCount,
    this.bufferedDurationMs,
    this.bufferCount,
    this.totalBufferDurationMs,
    this.startupMs,
    this.droppedFrames,
    this.renderedFps,
    this.estimatedBandwidthBps,
    this.lastError,
  });

  final String? protocol;
  final String? url;
  final PlaybackLifecycleState state;
  final bool isPlaying;
  final bool isLive;
  final int? positionMs;
  final int? durationMs;
  final int? liveOffsetMs;

  final int? videoWidth;
  final int? videoHeight;
  final double? videoFrameRate;
  final String? videoCodec;
  final int? videoBitrate;

  final String? audioCodec;
  final int? audioSampleRate;
  final int? audioChannelCount;

  final int? bufferedDurationMs;
  final int? bufferCount;
  final int? totalBufferDurationMs;
  final int? startupMs;
  final int? droppedFrames;
  final double? renderedFps;
  final int? estimatedBandwidthBps;
  final PlayerErrorInfo? lastError;

  String get resolutionText => (videoWidth != null && videoHeight != null)
      ? '${videoWidth}x$videoHeight'
      : kEmptyMetric;

  String get frameRateText =>
      videoFrameRate != null ? '${videoFrameRate!.toStringAsFixed(2)} fps' : kEmptyMetric;

  String get renderedFpsText =>
      renderedFps != null ? '${renderedFps!.toStringAsFixed(1)} fps' : kEmptyMetric;

  String get videoBitrateText => _formatBitrate(videoBitrate);

  String get estimatedBandwidthText => _formatBitrate(estimatedBandwidthBps);

  String get audioSampleRateText =>
      audioSampleRate != null ? '${(audioSampleRate! / 1000).toStringAsFixed(1)} kHz' : kEmptyMetric;

  String get audioChannelsText =>
      audioChannelCount != null ? '$audioChannelCount ch' : kEmptyMetric;

  String get bufferedDurationText =>
      (bufferedDurationMs != null &&
              bufferedDurationMs! >= 0 &&
              bufferedDurationMs! <= 86400000)
          ? '${(bufferedDurationMs! / 1000).toStringAsFixed(1)} s'
          : kEmptyMetric;

  String get totalBufferDurationText => totalBufferDurationMs != null
      ? '${(totalBufferDurationMs! / 1000).toStringAsFixed(1)} s'
      : kEmptyMetric;

  String get startupText => startupMs != null ? '$startupMs ms' : kEmptyMetric;

  String get liveOffsetText =>
      liveOffsetMs != null ? '${(liveOffsetMs! / 1000).toStringAsFixed(1)} s' : kEmptyMetric;

  String get sanitizedUrl =>
      (url != null && url!.isNotEmpty) ? UrlSanitizer.sanitize(url!) : kEmptyMetric;

  String get statusLabel {
    if (lastError != null && state == PlaybackLifecycleState.idle) {
      return 'Error';
    }
    switch (state) {
      case PlaybackLifecycleState.buffering:
        return 'Buffering';
      case PlaybackLifecycleState.ready:
        return isPlaying ? 'Playing' : 'Paused';
      case PlaybackLifecycleState.ended:
        return 'Ended';
      case PlaybackLifecycleState.idle:
        return 'Idle';
    }
  }

  PlayerStats copyWith({
    int? startupMs,
    PlayerErrorInfo? lastError,
  }) {
    return PlayerStats(
      protocol: protocol,
      url: url,
      state: state,
      isPlaying: isPlaying,
      isLive: isLive,
      positionMs: positionMs,
      durationMs: durationMs,
      liveOffsetMs: liveOffsetMs,
      videoWidth: videoWidth,
      videoHeight: videoHeight,
      videoFrameRate: videoFrameRate,
      videoCodec: videoCodec,
      videoBitrate: videoBitrate,
      audioCodec: audioCodec,
      audioSampleRate: audioSampleRate,
      audioChannelCount: audioChannelCount,
      bufferedDurationMs: bufferedDurationMs,
      bufferCount: bufferCount,
      totalBufferDurationMs: totalBufferDurationMs,
      startupMs: startupMs ?? this.startupMs,
      droppedFrames: droppedFrames,
      renderedFps: renderedFps,
      estimatedBandwidthBps: estimatedBandwidthBps,
      lastError: lastError ?? this.lastError,
    );
  }

  factory PlayerStats.fromMap(Map<Object?, Object?> map) {
    final lastErrRaw = map['lastError'];
    return PlayerStats(
      protocol: map['protocol'] as String?,
      url: map['url'] as String?,
      state: PlaybackLifecycleState.fromWire(map['state'] as String?),
      isPlaying: map['isPlaying'] as bool? ?? false,
      isLive: map['isLive'] as bool? ?? false,
      positionMs: (map['positionMs'] as num?)?.toInt(),
      durationMs: (map['durationMs'] as num?)?.toInt(),
      liveOffsetMs: (map['liveOffsetMs'] as num?)?.toInt(),
      videoWidth: (map['videoWidth'] as num?)?.toInt(),
      videoHeight: (map['videoHeight'] as num?)?.toInt(),
      videoFrameRate: (map['videoFrameRate'] as num?)?.toDouble(),
      videoCodec: map['videoCodec'] as String?,
      videoBitrate: (map['videoBitrate'] as num?)?.toInt(),
      audioCodec: map['audioCodec'] as String?,
      audioSampleRate: (map['audioSampleRate'] as num?)?.toInt(),
      audioChannelCount: (map['audioChannelCount'] as num?)?.toInt(),
      bufferedDurationMs: (map['bufferedDurationMs'] as num?)?.toInt(),
      bufferCount: (map['bufferCount'] as num?)?.toInt(),
      totalBufferDurationMs: (map['totalBufferDurationMs'] as num?)?.toInt(),
      startupMs: (map['startupMs'] as num?)?.toInt(),
      droppedFrames: (map['droppedFrames'] as num?)?.toInt(),
      renderedFps: (map['renderedFps'] as num?)?.toDouble(),
      estimatedBandwidthBps: (map['estimatedBandwidthBps'] as num?)?.toInt(),
      lastError: lastErrRaw is Map<Object?, Object?>
          ? PlayerErrorInfo.fromMap(lastErrRaw)
          : null,
    );
  }

  /// Generates sanitized plain-text diagnostics suitable for pasting into issues
  /// or support tickets.
  String toDiagnosticText() {
    final errLine = lastError == null
        ? kEmptyMetric
        : '${lastError!.category} | ${lastError!.code} | ${lastError!.timestamp.toIso8601String()}';
    final lines = <String>[
      '=== StreamProbe Diagnostics ===',
      'Protocol: ${protocol?.toUpperCase() ?? kEmptyMetric}',
      'URL: $sanitizedUrl',
      'State: $statusLabel (${isLive ? 'LIVE' : 'VOD'})',
      if (isLive) 'Live Offset: $liveOffsetText',
      'Startup Time: $startupText',
      'Video: $resolutionText | $frameRateText | ${videoCodec ?? kEmptyMetric} | $videoBitrateText',
      'Rendered FPS: $renderedFpsText | Dropped Frames: ${droppedFrames?.toString() ?? kEmptyMetric}',
      'Audio: ${audioCodec ?? kEmptyMetric} | $audioSampleRateText | $audioChannelsText',
      'Buffer: $bufferedDurationText | Rebuffer Count: ${bufferCount?.toString() ?? kEmptyMetric} | Total Rebuffer: $totalBufferDurationText',
      'Est. Bandwidth (Media3): $estimatedBandwidthText',
      'Last Error: $errLine',
    ];
    return UrlSanitizer.sanitize(lines.join('\n'));
  }

  static String _formatBitrate(int? bps) {
    if (bps == null || bps <= 0) return kEmptyMetric;
    if (bps >= 1000000) {
      return '${(bps / 1000000).toStringAsFixed(2)} Mbps';
    }
    if (bps >= 1000) {
      return '${(bps / 1000).toStringAsFixed(0)} kbps';
    }
    return '$bps bps';
  }
}
