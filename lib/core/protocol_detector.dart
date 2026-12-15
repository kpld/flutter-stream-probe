import '../models/stream_type.dart';

class ProtocolDetector {
  static StreamType detect(String rawUrl) {
    final trimmed = rawUrl.trim().toLowerCase();
    if (trimmed.isEmpty) return StreamType.auto;

    if (trimmed.startsWith('rtsp://') || trimmed.startsWith('rtsps://')) {
      return StreamType.rtsp;
    }

    final withoutFragment = trimmed.split('#').first;
    final pathOnly = withoutFragment.split('?').first;

    if (pathOnly.endsWith('.m3u8') || pathOnly.contains('.m3u8/')) {
      return StreamType.hls;
    }
    if (pathOnly.endsWith('.mpd')) {
      return StreamType.dash;
    }
    if (pathOnly.endsWith('.mp4') ||
        pathOnly.endsWith('.m4v') ||
        pathOnly.endsWith('.mkv') ||
        pathOnly.endsWith('.webm') ||
        pathOnly.endsWith('.mov')) {
      return StreamType.mp4;
    }

    return StreamType.auto;
  }

  static bool isValidStreamUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return false;
    const allowedSchemes = {'http', 'https', 'rtsp', 'rtsps', 'file'};
    if (!allowedSchemes.contains(uri.scheme.toLowerCase())) return false;
    if (uri.scheme.toLowerCase() != 'file' && uri.host.isEmpty) return false;
    return true;
  }
}
