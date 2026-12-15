import 'package:flutter_test/flutter_test.dart';
import 'package:streamprobe/core/url_sanitizer.dart';
import 'package:streamprobe/models/player_models.dart';

void main() {
  group('UrlSanitizer', () {
    test('masks user:pass@host in RTSP and HTTP URLs', () {
      expect(
        UrlSanitizer.sanitize('rtsp://admin:hunter2@192.168.1.20:554/h264'),
        'rtsp://***:***@192.168.1.20:554/h264',
      );
      expect(
        UrlSanitizer.sanitize('https://user:pass@cdn.example.com/live.m3u8'),
        'https://***:***@cdn.example.com/live.m3u8',
      );
    });

    test('masks username-only credentials', () {
      expect(
        UrlSanitizer.sanitize('rtsp://operator@10.0.0.5:8554/cam'),
        'rtsp://***@10.0.0.5:8554/cam',
      );
    });

    test('leaves credential-free URLs untouched', () {
      const clean = 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8';
      expect(UrlSanitizer.sanitize(clean), clean);
      expect(UrlSanitizer.hasCredentials(clean), isFalse);
    });

    test('sanitizes URLs inside diagnostic export text', () {
      const stats = PlayerStats(
        protocol: 'rtsp',
        url: 'rtsp://root:supersecret@192.168.1.10:554/stream',
      );
      final text = stats.toDiagnosticText();
      expect(text, contains('rtsp://***:***@192.168.1.10:554/stream'));
      expect(text, isNot(contains('supersecret')));
      expect(text, isNot(contains('root:')));
    });
  });
}
