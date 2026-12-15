import 'package:flutter_test/flutter_test.dart';
import 'package:streamprobe/core/error_mapper.dart';

void main() {
  group('ErrorMapper', () {
    test('maps all known native error categories in English and Chinese', () {
      const categories = [
        'network_unreachable',
        'http_404',
        'unsupported_format',
        'decoder_error',
        'timeout',
        'unknown',
      ];

      for (final category in categories) {
        final en = ErrorMapper.describe(category, zh: false);
        final zh = ErrorMapper.describe(category, zh: true);
        expect(en.category, category);
        expect(en.title, isNotEmpty);
        expect(en.hint, isNotEmpty);
        expect(zh.title, isNotEmpty);
        expect(zh.hint, isNotEmpty);
      }
    });

    test('falls back to unknown for unrecognized category strings', () {
      final result = ErrorMapper.describe('future_error_code');
      expect(result.category, 'unknown');
      expect(result.title, contains('Unknown'));
    });
  });
}
