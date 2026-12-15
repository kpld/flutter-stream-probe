import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/m3u_parser.dart';
import '../data/default_channels.dart';
import '../models/channel.dart';

class ChannelStore extends ChangeNotifier {
  ChannelStore({List<Channel>? initialChannels})
      : _channels = initialChannels != null
            ? List<Channel>.from(initialChannels)
            : buildDefaultChannels();

  static const String _prefsKey = 'streamprobe_channels_v1';

  List<Channel> _channels;
  String _searchQuery = '';

  List<Channel> get allChannels => List.unmodifiable(_channels);
  String get searchQuery => _searchQuery;

  List<Channel> get filteredChannels {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_channels);
    return _channels.where((c) {
      return c.name.toLowerCase().contains(q) ||
          c.displayUrl.toLowerCase().contains(q) ||
          c.type.label.toLowerCase().contains(q) ||
          (c.group?.toLowerCase().contains(q) ?? false);
    }).toList(growable: false);
  }

  List<Channel> get favoriteChannels =>
      filteredChannels.where((c) => c.isFavorite).toList(growable: false);

  List<Channel> get recentChannels {
    final played = filteredChannels.where((c) => c.lastPlayedAt != null).toList();
    played.sort((a, b) => b.lastPlayedAt!.compareTo(a.lastPlayedAt!));
    return played.take(8).toList(growable: false);
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      _channels = buildDefaultChannels();
      notifyListeners();
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final loaded = decoded
            .whereType<Map<String, dynamic>>()
            .map(Channel.fromJson)
            .where((c) => c.url.isNotEmpty)
            .toList();
        if (loaded.isNotEmpty) {
          var migrated = false;
          final defaults = buildDefaultChannels();
          if (!loaded.any((c) => c.id == 'builtin-mp4-xgplayer')) {
            final xgChannel = defaults
                .firstWhere((c) => c.id == 'builtin-mp4-xgplayer');
            final insertIdx = loaded.indexWhere((c) => c.id == 'builtin-mp4-bbb');
            if (insertIdx >= 0) {
              loaded.insert(insertIdx, xgChannel);
            } else {
              loaded.add(xgChannel);
            }
            migrated = true;
          }
          if (!loaded.any((c) => c.id == 'builtin-rtsp-wowza')) {
            final wowza =
                defaults.firstWhere((c) => c.id == 'builtin-rtsp-wowza');
            final localDefault =
                defaults.firstWhere((c) => c.id == 'builtin-rtsp-local');
            final idx = loaded.indexWhere((c) => c.id == 'builtin-rtsp-local');
            if (idx >= 0) {
              if (loaded[idx].url.contains('entrypoint.cloud.wowza.com')) {
                loaded[idx] = localDefault;
              }
              loaded.insert(idx, wowza);
            } else {
              loaded.add(wowza);
            }
            migrated = true;
          }
          _channels = loaded;
          notifyListeners();
          if (migrated) {
            await _persist();
          }
        }
      }
    } catch (_) {
      _channels = buildDefaultChannels();
      notifyListeners();
    }
  }

  Future<void> addChannel(Channel channel) async {
    _channels = [..._channels, channel];
    notifyListeners();
    await _persist();
  }

  Future<void> updateChannel(Channel updated) async {
    _channels = _channels
        .map((c) => c.id == updated.id ? updated : c)
        .toList(growable: false);
    notifyListeners();
    await _persist();
  }

  Future<void> deleteChannel(String id) async {
    _channels = _channels.where((c) => c.id != id).toList(growable: false);
    notifyListeners();
    await _persist();
  }

  Future<void> toggleFavorite(String id) async {
    _channels = _channels
        .map((c) => c.id == id ? c.copyWith(isFavorite: !c.isFavorite) : c)
        .toList(growable: false);
    notifyListeners();
    await _persist();
  }

  Future<void> markPlayed(String id) async {
    final now = DateTime.now();
    _channels = _channels
        .map((c) => c.id == id ? c.copyWith(lastPlayedAt: now) : c)
        .toList(growable: false);
    notifyListeners();
    await _persist();
  }

  Future<int> importM3uEntries(List<M3uEntry> entries) async {
    if (entries.isEmpty) return 0;
    final existingUrls = _channels.map((c) => c.url).toSet();
    final added = <Channel>[];
    final baseTs = DateTime.now().microsecondsSinceEpoch;
    var offset = 0;

    for (final entry in entries) {
      if (existingUrls.contains(entry.url)) continue;
      existingUrls.add(entry.url);
      added.add(
        Channel(
          id: 'm3u-${baseTs + offset}',
          name: entry.name,
          url: entry.url,
          type: entry.type,
          group: entry.group ?? 'Imported M3U',
        ),
      );
      offset += 1;
    }

    if (added.isNotEmpty) {
      _channels = [..._channels, ...added];
      notifyListeners();
      await _persist();
    }
    return added.length;
  }

  Future<void> resetToDefaults() async {
    _channels = buildDefaultChannels();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_channels.map((c) => c.toJson()).toList());
    await prefs.setString(_prefsKey, encoded);
  }
}
