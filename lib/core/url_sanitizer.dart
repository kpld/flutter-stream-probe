class UrlSanitizer {
  static final RegExp _urlWithCreds = RegExp(
    r'([a-zA-Z][a-zA-Z0-9+.-]*://)([^/@\s]+)@',
  );

  /// Masks embedded credentials (`user:pass@` or `user@`) in a URL or arbitrary
  /// diagnostic/log text.
  static String sanitize(String input) {
    if (input.isEmpty) return input;
    return input.replaceAllMapped(_urlWithCreds, (match) {
      final scheme = match.group(1)!;
      final userInfo = match.group(2)!;
      final masked = userInfo.contains(':') ? '***:***' : '***';
      return '$scheme$masked@';
    });
  }

  /// Returns true if the URL appears to contain embedded userinfo credentials.
  static bool hasCredentials(String url) => _urlWithCreds.hasMatch(url);
}
