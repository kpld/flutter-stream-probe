import 'package:flutter_test/flutter_test.dart';
import 'package:streamprobe/core/protocol_detector.dart';
import 'package:streamprobe/models/stream_type.dart';

void main() {
  group('ProtocolDetector', () {
    test('detects RTSP, HLS, DASH, MP4 and falls back to auto', () {
      expect(
        ProtocolDetector.detect('rtsp://192.168.1.5:8554/live'),
        StreamType.rtsp,
      );
      expect(
        ProtocolDetector.detect('rtsps://cam.example.com/ch1'),
        StreamType.rtsp,
      );
      expect(
        ProtocolDetector.detect('https://example.com/master.m3u8?auth=123'),
        StreamType.hls,
      );
      expect(
        ProtocolDetector.detect('https://example.com/stream/manifest.mpd#t=10'),
        StreamType.dash,
      );
      expect(
        ProtocolDetector.detect('https://example.com/media/movie.mp4'),
        StreamType.mp4,
      );
      expect(
        ProtocolDetector.detect('https://example.com/live/channel42'),
        StreamType.auto,
      );
    });

    test('validates supported stream URLs', () {
      expect(ProtocolDetector.isValidStreamUrl('https://example.com/a.m3u8'), isTrue);
      expect(ProtocolDetector.isValidStreamUrl('rtsp://10.0.0.2/live'), isTrue);
      expect(ProtocolDetector.isValidStreamUrl(''), isFalse);
      expect(ProtocolDetector.isValidStreamUrl('not a url'), isFalse);
      expect(ProtocolDetector.isValidStreamUrl('ftp://example.com/a.mp4'), isFalse);
    });
  });
}
