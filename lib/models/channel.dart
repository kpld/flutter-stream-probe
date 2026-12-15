import '../core/url_sanitizer.dart';
import 'stream_type.dart';

class Channel {
  const Channel({
    required this.id,
    required this.name,
    required this.url,
    required this.type,
    this.isFavorite = false,
    this.lastPlayedAt,
    this.group,
    this.isBuiltIn = false,
    this.notes,
  });

  final String id;
  final String name;
  final String url;
  final StreamType type;
  final bool isFavorite;
  final DateTime? lastPlayedAt;
  final String? group;
  final bool isBuiltIn;
  final String? notes;

  String get displayUrl => UrlSanitizer.sanitize(url);

  Channel copyWith({
    String? id,
    String? name,
    String? url,
    StreamType? type,
    bool? isFavorite,
    DateTime? lastPlayedAt,
    bool clearLastPlayed = false,
    String? group,
    bool? isBuiltIn,
    String? notes,
  }) {
    return Channel(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      type: type ?? this.type,
      isFavorite: isFavorite ?? this.isFavorite,
      lastPlayedAt: clearLastPlayed ? null : (lastPlayedAt ?? this.lastPlayedAt),
      group: group ?? this.group,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'type': type.wireValue,
        'isFavorite': isFavorite,
        'lastPlayedAt': lastPlayedAt?.toIso8601String(),
        'group': group,
        'isBuiltIn': isBuiltIn,
        'notes': notes,
      };

  factory Channel.fromJson(Map<String, dynamic> json) {
    return Channel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Untitled',
      url: json['url'] as String? ?? '',
      type: StreamType.fromWire(json['type'] as String?),
      isFavorite: json['isFavorite'] as bool? ?? false,
      lastPlayedAt: json['lastPlayedAt'] != null
          ? DateTime.tryParse(json['lastPlayedAt'] as String)
          : null,
      group: json['group'] as String?,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      notes: json['notes'] as String?,
    );
  }
}
