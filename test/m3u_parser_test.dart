import 'package:flutter_test/flutter_test.dart';
import 'package:streamprobe/core/m3u_parser.dart';
import 'package:streamprobe/models/stream_type.dart';

void main() {
  group('M3uParser', () {
    test('parses valid entries with EXTINF metadata and detects protocols', () {
      const playlist = '''
#EXTM3U
#EXTINF:-1 tvg-id="ch1" group-title="Test",HLS Sample
https://example.com/live/master.m3u8?token=abc
#EXTINF:-1,RTSP Camera
rtsp://admin:secret@192.168.1.50:554/stream1
#EXTINF:-1,DASH Stream
https://example.com/manifest.mpd
''';

      final result = M3uParser.parse(playlist);
      expect(result.issues, isEmpty);
      expect(result.entries, hasLength(3));

      expect(result.entries[0].name, 'HLS Sample');
      expect(result.entries[0].group, 'Test');
      expect(result.entries[0].type, StreamType.hls);

      expect(result.entries[1].name, 'RTSP Camera');
      expect(result.entries[1].type, StreamType.rtsp);

      expect(result.entries[2].name, 'DASH Stream');
      expect(result.entries[2].type, StreamType.dash);
    });

    test('handles missing channel names by falling back to URL segment', () {
      const playlist = '''
#EXTM3U
#EXTINF:-1,
https://cdn.example.com/video/sample.mp4
https://cdn.example.com/live/index.m3u8
''';

      final result = M3uParser.parse(playlist);
      expect(result.issues, isEmpty);
      expect(result.entries, hasLength(2));
      expect(result.entries[0].name, 'sample.mp4');
      expect(result.entries[0].type, StreamType.mp4);
      expect(result.entries[1].name, 'index.m3u8');
      expect(result.entries[1].type, StreamType.hls);
    });

    test('isolates malformed lines and orphan EXTINF without aborting', () {
      const playlist = '''
#EXTM3U
#EXTINF:-1,Orphan Channel
#EXTINF:-1,Valid Stream
https://example.com/ok.m3u8
not-a-valid-url
ftp://unsupported.example.com/file.mp4
#EXTINF:-1,Trailing Orphan
''';

      final result = M3uParser.parse(playlist);
      expect(result.entries, hasLength(1));
      expect(result.entries.first.name, 'Valid Stream');

      expect(result.issues, hasLength(4));
      expect(result.issues[0].lineNumber, 2);
      expect(result.issues[1].lineNumber, 5);
      expect(result.issues[2].lineNumber, 6);
      expect(result.issues[3].lineNumber, 7);
    });
  });
}
