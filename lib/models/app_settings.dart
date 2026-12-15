import 'dart:ui';

class AppSettings {
  const AppSettings({
    this.preferHardwareDecoder = true,
    this.minBufferMs = 15000,
    this.maxBufferMs = 50000,
    this.showDiagnosticsByDefault = true,
    this.maxReconnectAttempts = 3,
    this.reconnectDelaysMs = const [2000, 5000, 10000],
    this.localeCode = 'system',
  });

  final bool preferHardwareDecoder;
  final int minBufferMs;
  final int maxBufferMs;
  final bool showDiagnosticsByDefault;
  final int maxReconnectAttempts;
  final List<int> reconnectDelaysMs;
  final String localeCode; // 'system' | 'en' | 'zh'

  bool get isZh {
    if (localeCode == 'zh') return true;
    if (localeCode == 'en') return false;
    return PlatformDispatcher.instance.locale.languageCode
        .toLowerCase()
        .startsWith('zh');
  }

  AppSettings copyWith({
    bool? preferHardwareDecoder,
    int? minBufferMs,
    int? maxBufferMs,
    bool? showDiagnosticsByDefault,
    int? maxReconnectAttempts,
    List<int>? reconnectDelaysMs,
    String? localeCode,
  }) {
    return AppSettings(
      preferHardwareDecoder:
          preferHardwareDecoder ?? this.preferHardwareDecoder,
      minBufferMs: minBufferMs ?? this.minBufferMs,
      maxBufferMs: maxBufferMs ?? this.maxBufferMs,
      showDiagnosticsByDefault:
          showDiagnosticsByDefault ?? this.showDiagnosticsByDefault,
      maxReconnectAttempts: maxReconnectAttempts ?? this.maxReconnectAttempts,
      reconnectDelaysMs: reconnectDelaysMs ?? this.reconnectDelaysMs,
      localeCode: localeCode ?? this.localeCode,
    );
  }

  Map<String, dynamic> toJson() => {
        'preferHardwareDecoder': preferHardwareDecoder,
        'minBufferMs': minBufferMs,
        'maxBufferMs': maxBufferMs,
        'showDiagnosticsByDefault': showDiagnosticsByDefault,
        'maxReconnectAttempts': maxReconnectAttempts,
        'reconnectDelaysMs': reconnectDelaysMs,
        'localeCode': localeCode,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawDelays = json['reconnectDelaysMs'];
    final delays = rawDelays is List
        ? rawDelays.whereType<num>().map((e) => e.toInt()).toList()
        : const [2000, 5000, 10000];
    return AppSettings(
      preferHardwareDecoder: json['preferHardwareDecoder'] as bool? ?? true,
      minBufferMs: (json['minBufferMs'] as num?)?.toInt() ?? 15000,
      maxBufferMs: (json['maxBufferMs'] as num?)?.toInt() ?? 50000,
      showDiagnosticsByDefault:
          json['showDiagnosticsByDefault'] as bool? ?? true,
      maxReconnectAttempts: (json['maxReconnectAttempts'] as num?)?.toInt() ?? 3,
      reconnectDelaysMs: delays.isEmpty ? const [2000, 5000, 10000] : delays,
      localeCode: json['localeCode'] as String? ?? 'system',
    );
  }
}
