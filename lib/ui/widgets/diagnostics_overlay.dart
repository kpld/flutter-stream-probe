import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/error_mapper.dart';
import '../../core/l10n.dart';
import '../../models/player_models.dart';

class DiagnosticsOverlay extends StatelessWidget {
  const DiagnosticsOverlay({
    super.key,
    required this.stats,
    required this.strings,
    this.onClose,
    this.onCopied,
  });

  final PlayerStats stats;
  final AppStrings strings;
  final VoidCallback? onClose;
  final VoidCallback? onCopied;

  @override
  Widget build(BuildContext context) {
    final lastErr = stats.lastError;
    final errText = lastErr == null
        ? kEmptyMetric
        : '${ErrorMapper.describe(lastErr.category, zh: strings.isZh).title} (${lastErr.code})';

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xCC09101C),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0x6600B4D8)),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            color: Colors.white,
            height: 1.35,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.analytics_outlined,
                        size: 16, color: Color(0xFF00B4D8)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        strings.diagnostics,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: Color(0xFF00B4D8),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: strings.copyDiagnostics,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white70),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: stats.toDiagnosticText()),
                        );
                        onCopied?.call();
                      },
                    ),
                    if (onClose != null)
                      IconButton(
                        tooltip: strings.cancel,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        icon: const Icon(Icons.close, size: 16, color: Colors.white70),
                        onPressed: onClose,
                      ),
                  ],
                ),
                const Divider(height: 10, color: Colors.white24),
                _row(strings.t('Protocol', '协议'),
                    stats.protocol?.toUpperCase() ?? kEmptyMetric),
                _row(strings.t('URL', '地址'), stats.sanitizedUrl, maxLines: 2),
                _row(
                  strings.t('State', '状态'),
                  '${_localizedStatus(stats, strings)}${stats.isLive ? ' (LIVE)' : ''}',
                ),
                if (stats.isLive)
                  _row(strings.t('Live Offset', '直播延迟'), stats.liveOffsetText),
                _row(strings.t('Startup', '首帧耗时'), stats.startupText),
                const SizedBox(height: 4),
                _section(strings.t('VIDEO', '视频')),
                _row(strings.t('Resolution', '分辨率'), stats.resolutionText),
                _row(strings.t('Frame Rate', '视频帧率'), stats.frameRateText),
                _row(strings.t('Rendered FPS', '渲染帧率'), stats.renderedFpsText),
                _row(strings.t('Codec', '编码格式'), stats.videoCodec ?? kEmptyMetric),
                _row(strings.t('Bitrate', '码率'), stats.videoBitrateText),
                _row(
                  strings.t('Dropped', '丢帧数'),
                  stats.droppedFrames?.toString() ?? kEmptyMetric,
                ),
                const SizedBox(height: 4),
                _section(strings.t('AUDIO', '音频')),
                _row(strings.t('Codec', '编码格式'), stats.audioCodec ?? kEmptyMetric),
                _row(strings.t('Sample Rate', '采样率'), stats.audioSampleRateText),
                _row(strings.t('Channels', '声道数'), stats.audioChannelsText),
                const SizedBox(height: 4),
                _section(strings.t('BUFFER & NETWORK', '缓冲与网络')),
                _row(strings.t('Buffered', '当前缓冲'), stats.bufferedDurationText),
                _row(
                  strings.t('Rebuffers', '卡顿缓冲'),
                  stats.bufferCount != null
                      ? '${stats.bufferCount} (${stats.totalBufferDurationText})'
                      : kEmptyMetric,
                ),
                _row(
                  strings.t('Est. BW', '估算带宽'),
                  '${stats.estimatedBandwidthText} ${strings.t('(est.)', '(估算)')}',
                ),
                _row(strings.t('Last Error', '最近错误'), errText, maxLines: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _localizedStatus(PlayerStats stats, AppStrings s) {
    if (stats.lastError != null && stats.state == PlaybackLifecycleState.idle) {
      return s.t('Error', '错误');
    }
    switch (stats.state) {
      case PlaybackLifecycleState.buffering:
        return s.t('Buffering', '缓冲中');
      case PlaybackLifecycleState.ready:
        return stats.isPlaying ? s.t('Playing', '播放中') : s.t('Paused', '已暂停');
      case PlaybackLifecycleState.ended:
        return s.t('Ended', '已结束');
      case PlaybackLifecycleState.idle:
        return s.t('Idle', '空闲');
    }
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: Color(0xFF90E0EF),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white60),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
