import '../models/stream_type.dart';
import 'protocol_detector.dart';

class M3uEntry {
  const M3uEntry({
    required this.name,
    required this.url,
    required this.type,
    this.group,
    required this.lineNumber,
  });

  final String name;
  final String url;
  final StreamType type;
  final String? group;
  final int lineNumber;
}

class M3uParseIssue {
  const M3uParseIssue({
    required this.lineNumber,
    required this.rawLine,
    required this.reason,
  });

  final int lineNumber;
  final String rawLine;
  final String reason;
}

class M3uParseResult {
  const M3uParseResult({
    required this.entries,
    required this.issues,
  });

  final List<M3uEntry> entries;
  final List<M3uParseIssue> issues;
}

class M3uParser {
  static final RegExp _groupTitleRegex = RegExp(
    r'group-title="([^"]*)"',
    caseSensitive: false,
  );
  static final RegExp _tvgNameRegex = RegExp(
    r'tvg-name="([^"]*)"',
    caseSensitive: false,
  );

  /// Parses M3U / M3U8 playlist text without aborting on malformed entries.
  static M3uParseResult parse(String content) {
    final entries = <M3uEntry>[];
    final issues = <M3uParseIssue>[];

    final lines = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');

    String? pendingName;
    String? pendingGroup;
    int? pendingExtInfLine;
    String? pendingExtInfRaw;

    for (var i = 0; i < lines.length; i++) {
      final lineNumber = i + 1;
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#EXTM3U')) {
        continue;
      }

      if (line.startsWith('#EXTINF')) {
        if (pendingExtInfLine != null) {
          issues.add(
            M3uParseIssue(
              lineNumber: pendingExtInfLine,
              rawLine: pendingExtInfRaw ?? '',
              reason: 'Missing stream URL after #EXTINF entry',
            ),
          );
        }
        final commaIdx = line.indexOf(',');
        var parsedName = commaIdx >= 0 ? line.substring(commaIdx + 1).trim() : '';
        if (parsedName.isEmpty) {
          parsedName = _tvgNameRegex.firstMatch(line)?.group(1)?.trim() ?? '';
        }
        final parsedGroup = _groupTitleRegex.firstMatch(line)?.group(1)?.trim();

        pendingName = parsedName;
        pendingGroup = (parsedGroup != null && parsedGroup.isNotEmpty) ? parsedGroup : null;
        pendingExtInfLine = lineNumber;
        pendingExtInfRaw = line;
        continue;
      }

      if (line.startsWith('#')) {
        // Ignore other M3U directives/comments such as #EXTVLCOPT or #EXTGRP
        continue;
      }

      if (!ProtocolDetector.isValidStreamUrl(line)) {
        issues.add(
          M3uParseIssue(
            lineNumber: lineNumber,
            rawLine: line,
            reason: 'Invalid or unsupported stream URL',
          ),
        );
        pendingName = null;
        pendingGroup = null;
        pendingExtInfLine = null;
        pendingExtInfRaw = null;
        continue;
      }

      final fallbackName = _fallbackNameFromUrl(line, entries.length + 1);
      final name = (pendingName != null && pendingName.isNotEmpty)
          ? pendingName
          : fallbackName;

      entries.add(
        M3uEntry(
          name: name,
          url: line,
          type: ProtocolDetector.detect(line),
          group: pendingGroup,
          lineNumber: lineNumber,
        ),
      );

      pendingName = null;
      pendingGroup = null;
      pendingExtInfLine = null;
      pendingExtInfRaw = null;
    }

    if (pendingExtInfLine != null) {
      issues.add(
        M3uParseIssue(
          lineNumber: pendingExtInfLine,
          rawLine: pendingExtInfRaw ?? '',
          reason: 'Trailing #EXTINF entry without stream URL',
        ),
      );
    }

    return M3uParseResult(entries: entries, issues: issues);
  }

  static String _fallbackNameFromUrl(String url, int index) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      final last = uri.pathSegments.last.trim();
      if (last.isNotEmpty) return last;
    }
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return 'Stream #$index';
  }
}
