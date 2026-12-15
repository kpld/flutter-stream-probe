import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/m3u_parser.dart';
import '../../models/channel.dart';
import '../../services/native_player_bridge.dart';
import '../../state/channel_store.dart';
import '../../state/settings_store.dart';
import '../widgets/tv_focusable.dart';
import 'channel_editor_screen.dart';
import 'm3u_import_screen.dart';
import 'player_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.channelStore,
    required this.settingsStore,
    required this.bridge,
  });

  final ChannelStore channelStore;
  final SettingsStore settingsStore;
  final NativePlayerBridge bridge;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  late final FocusNode _searchFocusNode;

  @override
  void initState() {
    super.initState();
    _searchFocusNode = FocusNode(
      debugLabel: 'HomeSearchField',
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent) {
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.arrowDown) {
            node.focusInDirection(TraversalDirection.down);
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.arrowUp) {
            node.focusInDirection(TraversalDirection.up);
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.escape ||
              key == LogicalKeyboardKey.goBack) {
            node.unfocus();
            node.focusInDirection(TraversalDirection.down);
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
    );
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openPlayer(Channel channel) async {
    await widget.channelStore.markPlayed(channel.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          channel: channel,
          playlist: widget.channelStore.allChannels,
          bridge: widget.bridge,
          settings: widget.settingsStore.settings,
          onChannelSwitched: (next) => widget.channelStore.markPlayed(next.id),
        ),
      ),
    );
  }

  Future<void> _openEditor(AppStrings s, {Channel? existing}) async {
    final result = await Navigator.of(context).push<Channel>(
      MaterialPageRoute<Channel>(
        builder: (_) => ChannelEditorScreen(
          strings: s,
          initialChannel: existing,
          onTestPlay: (candidate) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PlayerScreen(
                  channel: candidate,
                  playlist: [candidate],
                  bridge: widget.bridge,
                  settings: widget.settingsStore.settings,
                ),
              ),
            );
          },
        ),
      ),
    );
    if (result == null) return;
    if (existing == null) {
      await widget.channelStore.addChannel(result);
    } else {
      await widget.channelStore.updateChannel(result);
    }
  }

  Future<void> _openM3uImport(AppStrings s) async {
    final entries = await Navigator.of(context).push<List<M3uEntry>>(
      MaterialPageRoute<List<M3uEntry>>(
        builder: (_) => M3uImportScreen(
          strings: s,
          bridge: widget.bridge,
        ),
      ),
    );
    if (entries == null || entries.isEmpty) return;
    final addedCount = await widget.channelStore.importM3uEntries(entries);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.t('Imported $addedCount channel(s).', '已导入 $addedCount 个频道。'),
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          settingsStore: widget.settingsStore,
          channelStore: widget.channelStore,
        ),
      ),
    );
  }

  void _showChannelActions(Channel channel, AppStrings s) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF101826),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  channel.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  channel.displayUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  channel.isFavorite ? Icons.star_outline : Icons.star_rounded,
                ),
                title: Text(channel.isFavorite ? s.unfavorite : s.favorite),
                onTap: () {
                  Navigator.of(ctx).pop();
                  widget.channelStore.toggleFavorite(channel.id);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(s.edit),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openEditor(s, existing: channel);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: Text(s.copyMaskedUrl),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await Clipboard.setData(
                    ClipboardData(text: channel.displayUrl),
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.copied)),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.redAccent),
                title: Text(
                  s.delete,
                  style: const TextStyle(color: Colors.redAccent),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  widget.channelStore.deleteChannel(channel.id);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.channelStore, widget.settingsStore]),
      builder: (context, _) {
        final s = AppStrings(widget.settingsStore.settings.isZh);
        final favorites = widget.channelStore.favoriteChannels;
        final recent = widget.channelStore.recentChannels;
        final all = widget.channelStore.filteredChannels;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Icon(
                  Icons.radar_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(s.appTitle),
              ],
            ),
            actions: [
              IconButton(
                tooltip: s.addStream,
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: () => _openEditor(s),
              ),
              IconButton(
                tooltip: s.importM3u,
                icon: const Icon(Icons.playlist_add_rounded),
                onPressed: () => _openM3uImport(s),
              ),
              IconButton(
                tooltip: s.settings,
                icon: const Icon(Icons.settings_outlined),
                onPressed: _openSettings,
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isTvWide = constraints.maxWidth >= 720;
              final crossAxisCount = constraints.maxWidth >= 1100 ? 4 : 3;

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: TextField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) {
                          _searchFocusNode.focusInDirection(
                            TraversalDirection.down,
                          );
                        },
                        onChanged: widget.channelStore.setSearchQuery,
                        decoration: InputDecoration(
                          hintText: s.searchHint,
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: widget.channelStore.searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _searchController.clear();
                                    widget.channelStore.setSearchQuery('');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFF121A26),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: Theme.of(context).colorScheme.primary,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (all.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(
                          s.noChannels,
                          style: const TextStyle(color: Colors.white54),
                        ),
                      ),
                    )
                  else ...[
                    if (favorites.isNotEmpty)
                      ..._buildSection(
                        title: s.favorites,
                        icon: Icons.star_rounded,
                        channels: favorites,
                        isTvWide: isTvWide,
                        crossAxisCount: crossAxisCount,
                        strings: s,
                        autofocusFirst: true,
                      ),
                    if (recent.isNotEmpty)
                      ..._buildSection(
                        title: s.recentlyPlayed,
                        icon: Icons.history_rounded,
                        channels: recent,
                        isTvWide: isTvWide,
                        crossAxisCount: crossAxisCount,
                        strings: s,
                        autofocusFirst: favorites.isEmpty,
                      ),
                    ..._buildSection(
                      title: s.allChannels,
                      icon: Icons.live_tv_rounded,
                      channels: all,
                      isTvWide: isTvWide,
                      crossAxisCount: crossAxisCount,
                      strings: s,
                      autofocusFirst: favorites.isEmpty && recent.isEmpty,
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  List<Widget> _buildSection({
    required String title,
    required IconData icon,
    required List<Channel> channels,
    required bool isTvWide,
    required int crossAxisCount,
    required AppStrings strings,
    bool autofocusFirst = false,
  }) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF00B4D8)),
              const SizedBox(width: 8),
              Text(
                '$title (${channels.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
      if (isTvWide)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.35,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _ChannelCard(
                channel: channels[index],
                autofocus: autofocusFirst && index == 0,
                onTap: () => _openPlayer(channels[index]),
                onMenu: () => _showChannelActions(channels[index], strings),
              ),
              childCount: channels.length,
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: channels.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _ChannelCard(
              channel: channels[index],
              autofocus: autofocusFirst && index == 0,
              onTap: () => _openPlayer(channels[index]),
              onMenu: () => _showChannelActions(channels[index], strings),
            ),
          ),
        ),
    ];
  }
}

class _ChannelCard extends StatelessWidget {
  const _ChannelCard({
    required this.channel,
    required this.onTap,
    required this.onMenu,
    this.autofocus = false,
  });

  final Channel channel;
  final VoidCallback onTap;
  final VoidCallback onMenu;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      onActivate: onTap,
      onLongPress: onMenu,
      onSecondaryTap: onMenu,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00B4D8).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: const Color(0xFF00B4D8).withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                channel.type.label,
                style: const TextStyle(
                  color: Color(0xFF90E0EF),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      if (channel.isFavorite)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: Colors.amber,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          channel.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    channel.displayUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.more_vert_rounded, color: Colors.white54),
              onPressed: onMenu,
            ),
          ],
        ),
      ),
    );
  }
}
