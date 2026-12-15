import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/error_mapper.dart';
import '../../core/l10n.dart';
import '../../models/app_settings.dart';
import '../../models/channel.dart';
import '../../models/player_models.dart';
import '../../services/native_player_bridge.dart';
import '../../state/player_view_model.dart';
import '../widgets/diagnostics_overlay.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.channel,
    required this.playlist,
    required this.bridge,
    required this.settings,
    this.onChannelSwitched,
  });

  final Channel channel;
  final List<Channel> playlist;
  final NativePlayerBridge bridge;
  final AppSettings settings;
  final void Function(Channel channel)? onChannelSwitched;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  late final PlayerViewModel _vm;
  final FocusNode _keyboardFocusNode = FocusNode(debugLabel: 'PlayerScreenRoot');
  final FocusNode _volumeFocusNode = FocusNode(debugLabel: 'PlayerVolumeBar');
  final FocusNode _seekSliderFocusNode = FocusNode(debugLabel: 'PlayerSeekBar');
  final FocusNode _playPauseFocusNode = FocusNode(debugLabel: 'PlayerPlayPauseBtn');
  final FocusNode _resizeFocusNode = FocusNode(debugLabel: 'PlayerResizeBtn');
  final FocusNode _tracksFocusNode = FocusNode(debugLabel: 'PlayerTracksBtn');
  final FocusNode _diagnosticsFocusNode = FocusNode(debugLabel: 'PlayerDiagBtn');
  final FocusNode _fullscreenFocusNode = FocusNode(debugLabel: 'PlayerFullscreenBtn');
  final FocusNode _topBackFocusNode = FocusNode(debugLabel: 'PlayerTopBackBtn');

  List<FocusNode> get _bottomBarNodes => [
        _playPauseFocusNode,
        _resizeFocusNode,
        _tracksFocusNode,
        _diagnosticsFocusNode,
        _fullscreenFocusNode,
      ];

  bool _controlsVisible = true;
  bool _volumeOverlayVisible = false;
  bool _isFullscreen = false;
  bool _exitingOnEnd = false;
  bool _wasPlaying = false;
  Timer? _hideControlsTimer;
  Timer? _hideVolumeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vm = PlayerViewModel(
      bridge: widget.bridge,
      settings: widget.settings,
      initialChannel: widget.channel,
    );
    _vm.addListener(_onViewModelChanged);
    _vm.start();
    _scheduleControlsHide();
  }

  bool get _isPausedState =>
      !_vm.isPlaying && _vm.playbackState == PlaybackLifecycleState.ready;

  void _onViewModelChanged() {
    if (!mounted || _exitingOnEnd) return;

    // Keep all controls permanently visible while paused; resume auto-hide when playing.
    if (_isPausedState) {
      _hideControlsTimer?.cancel();
      _hideVolumeTimer?.cancel();
      if (!_controlsVisible) {
        setState(() => _controlsVisible = true);
      }
    } else if (_vm.isPlaying && !_wasPlaying) {
      _scheduleControlsHide();
    }
    _wasPlaying = _vm.isPlaying;

    if (_vm.playbackState == PlaybackLifecycleState.ended &&
        !_vm.isLive &&
        _vm.activeError == null) {
      _exitingOnEnd = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final myRoute = ModalRoute.of(context);
        if (myRoute == null || !myRoute.isActive) return;
        Navigator.of(context).popUntil((r) => r == myRoute);
        Navigator.of(context).pop();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _vm.handleAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      _vm.handleAppResumed();
    }
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _hideVolumeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _keyboardFocusNode.dispose();
    _volumeFocusNode.dispose();
    _seekSliderFocusNode.dispose();
    _playPauseFocusNode.dispose();
    _resizeFocusNode.dispose();
    _tracksFocusNode.dispose();
    _diagnosticsFocusNode.dispose();
    _fullscreenFocusNode.dispose();
    _topBackFocusNode.dispose();
    _vm.removeListener(_onViewModelChanged);
    _vm.dispose();
    super.dispose();
  }

  void _wakeControls() {
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleControlsHide();
  }

  void _scheduleControlsHide() {
    _hideControlsTimer?.cancel();
    if (_isPausedState) return;
    _hideControlsTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _controlsVisible && !_isPausedState) {
        setState(() => _controlsVisible = false);
        // Return focus to video canvas when controls auto-hide
        if (FocusManager.instance.primaryFocus != _keyboardFocusNode) {
          _keyboardFocusNode.requestFocus();
        }
      }
    });
  }

  void _wakeVolumeOverlay() {
    if (!_volumeOverlayVisible) {
      setState(() => _volumeOverlayVisible = true);
    }
    _hideVolumeTimer?.cancel();
    if (_isPausedState) return;
    _hideVolumeTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted && _volumeOverlayVisible && !_isPausedState) {
        setState(() => _volumeOverlayVisible = false);
      }
    });
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _wakeControls();
  }

  Future<void> _switchLiveChannel(int delta) async {
    if (widget.playlist.length <= 1) return;
    final currentIndex =
        widget.playlist.indexWhere((c) => c.id == _vm.channel.id);
    if (currentIndex < 0) return;
    final nextIndex =
        (currentIndex + delta + widget.playlist.length) % widget.playlist.length;
    final nextChannel = widget.playlist[nextIndex];
    widget.onChannelSwitched?.call(nextChannel);
    await _vm.loadChannel(nextChannel);
    _wakeControls();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final isDown = event is KeyDownEvent;
    final isRepeat = event is KeyRepeatEvent;
    if (!isDown && !isRepeat) return KeyEventResult.ignored;

    final key = event.logicalKey;

    // Let Android system Back / PopScope handle hardware Back cleanly so we
    // never double-pop.
    if (key == LogicalKeyboardKey.goBack) {
      return KeyEventResult.ignored;
    }

    if (isDown && key == LogicalKeyboardKey.escape) {
      if (_vm.showDiagnostics) {
        _vm.toggleDiagnostics();
        return KeyEventResult.handled;
      }
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }

    if (ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }

    // Menu button opens the TV player menu from anywhere on PlayerScreen
    if (isDown &&
        (key == LogicalKeyboardKey.contextMenu ||
            key == LogicalKeyboardKey.info ||
            key == LogicalKeyboardKey.keyM ||
            key == LogicalKeyboardKey.keyI)) {
      _showPlayerMenu(AppStrings(widget.settings.isZh));
      return KeyEventResult.handled;
    }

    // Dedicated media Play/Pause key works regardless of which control is focused
    if (isDown &&
        (key == LogicalKeyboardKey.mediaPlayPause ||
            key == LogicalKeyboardKey.space)) {
      _wakeControls();
      _vm.togglePlayPause();
      return KeyEventResult.handled;
    }

    // Only apply video-canvas shortcuts when root canvas itself has focus;
    // when focus is on Volume Bar / Seek Bar / Bottom Buttons, let those controls handle D-pad.
    final isRootFocused = FocusManager.instance.primaryFocus == _keyboardFocusNode;
    if (!isRootFocused) {
      _wakeControls();
      return KeyEventResult.ignored;
    }

    // OK / Enter toggles Play/Pause on video canvas
    if (isDown &&
        (key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      _wakeControls();
      _vm.togglePlayPause();
      return KeyEventResult.handled;
    }

    // Left / Right continuously seeks -10s / +10s on VOD (or switches channel on Live)
    if (key == LogicalKeyboardKey.arrowLeft) {
      _wakeControls();
      if (_vm.isLive) {
        if (isDown) _switchLiveChannel(-1);
      } else {
        _vm.seekRelative(-10000);
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      _wakeControls();
      if (_vm.isLive) {
        if (isDown) _switchLiveChannel(1);
      } else {
        _vm.seekRelative(10000);
      }
      return KeyEventResult.handled;
    }

    // Up focuses the left vertical volume bar (in landscape) and raises volume
    if (key == LogicalKeyboardKey.arrowUp) {
      _wakeControls();
      _wakeVolumeOverlay();
      if (_isLandscapePlayer(context)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _volumeFocusNode.requestFocus();
        });
      }
      _vm.adjustVolume(0.05);
      return KeyEventResult.handled;
    }

    // Down reveals controls and moves focus directly to the bottom control bar
    // (Play/Pause -> Aspect Ratio -> Tracks -> Diagnostics -> Fullscreen)
    if (key == LogicalKeyboardKey.arrowDown) {
      _wakeControls();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _playPauseFocusNode.requestFocus();
        }
      });
      return KeyEventResult.handled;
    }

    _wakeControls();
    return KeyEventResult.ignored;
  }

  void _showPlayerMenu(AppStrings s) {
    _hideControlsTimer?.cancel();
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF101826),
          title: Text(s.t('Player Menu', '播放菜单')),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          content: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  autofocus: true,
                  leading: Icon(
                    Icons.analytics_outlined,
                    color: _vm.showDiagnostics
                        ? Theme.of(context).colorScheme.primary
                        : Colors.white70,
                  ),
                  title: Text(
                    _vm.showDiagnostics
                        ? s.t('Hide Diagnostics Panel', '关闭诊断面板')
                        : s.t('Show Diagnostics Panel', '打开诊断面板'),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _vm.toggleDiagnostics();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.subtitles_rounded),
                  title: Text(s.tracks),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showTracksSheet(s);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.aspect_ratio_rounded),
                  title: Text(
                    '${s.t('Aspect Ratio', '画面比例')}: ${_resizeLabel(_vm.resizeMode, s)}',
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _vm.cycleResizeMode();
                  },
                ),
                ListTile(
                  leading: Icon(
                    _vm.isMuted
                        ? Icons.volume_up_rounded
                        : Icons.volume_off_rounded,
                  ),
                  title: Text(
                    _vm.isMuted
                        ? s.t('Unmute', '取消静音')
                        : s.t('Mute', '静音'),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _vm.toggleMute();
                  },
                ),
                ListTile(
                  leading: Icon(
                    _isFullscreen
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                  ),
                  title: Text(_isFullscreen ? s.exitFullscreen : s.fullscreen),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _toggleFullscreen();
                  },
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() {
      if (mounted) {
        _keyboardFocusNode.requestFocus();
        _scheduleControlsHide();
      }
    });
  }

  void _showTracksSheet(AppStrings s) {
    _hideControlsTimer?.cancel();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF101826),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            final audioGroups =
                _vm.trackGroups.where((g) => g.trackType == 'audio').toList();
            final textGroups =
                _vm.trackGroups.where((g) => g.trackType == 'text').toList();

            if (audioGroups.isEmpty && textGroups.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(s.noTracksAvailable),
              );
            }

            return SafeArea(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    s.tracks,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (audioGroups.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      s.audioTracks,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    for (final group in audioGroups)
                      for (final track in group.tracks)
                        ListTile(
                          dense: true,
                          enabled: track.supported,
                          leading: Icon(
                            track.selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                          ),
                          title: Text(track.label),
                          subtitle: track.codecs != null
                              ? Text(track.codecs!)
                              : null,
                          onTap: () {
                            _vm.selectTrack(group.groupIndex, track.trackIndex);
                            Navigator.of(ctx).pop();
                          },
                        ),
                  ],
                  if (textGroups.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      s.subtitleTracks,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.subtitles_off_outlined),
                      title: Text(s.disableSubtitles),
                      onTap: () {
                        _vm.selectTrack(textGroups.first.groupIndex, -1);
                        Navigator.of(ctx).pop();
                      },
                    ),
                    for (final group in textGroups)
                      for (final track in group.tracks)
                        ListTile(
                          dense: true,
                          enabled: track.supported,
                          leading: Icon(
                            track.selected
                                ? Icons.check_circle
                                : Icons.subtitles_outlined,
                          ),
                          title: Text(track.label),
                          onTap: () {
                            _vm.selectTrack(group.groupIndex, track.trackIndex);
                            Navigator.of(ctx).pop();
                          },
                        ),
                  ],
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(_scheduleControlsHide);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.isZh);

    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        return PopScope(
          canPop: !_vm.showDiagnostics,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _vm.showDiagnostics) {
              _vm.toggleDiagnostics();
              _keyboardFocusNode.requestFocus();
            }
          },
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Focus(
              focusNode: _keyboardFocusNode,
              autofocus: true,
              onKeyEvent: _handleKeyEvent,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_controlsVisible) {
                    setState(() => _controlsVisible = false);
                    _hideControlsTimer?.cancel();
                  } else {
                    _wakeControls();
                  }
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                  // Native Media3 TextureView PlatformView
                  _buildVideoSurface(),

                  // Buffering spinner
                  if (_vm.playbackState == PlaybackLifecycleState.buffering &&
                      _vm.activeError == null)
                    const Center(
                      child: CircularProgressIndicator(),
                    ),

                  // Diagnostics HUD (top-right, clamped for narrow phone screens)
                  if (_vm.showDiagnostics)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 56,
                      left: 12,
                      right: 12,
                      bottom: 96,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: DiagnosticsOverlay(
                          stats: _vm.stats,
                          strings: s,
                          onClose: _vm.toggleDiagnostics,
                          onCopied: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(s.copied)),
                            );
                          },
                        ),
                      ),
                    ),

                  // Reconnecting banner
                  if (_vm.reconnectStatus != null)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 56,
                      left: 16,
                      child: _ReconnectBanner(
                        status: _vm.reconnectStatus!,
                        strings: s,
                        onCancel: _vm.cancelReconnect,
                      ),
                    ),

                  // Fatal / terminal error overlay
                  if (_vm.activeError != null && _vm.reconnectStatus == null)
                    Center(
                      child: _ErrorCard(
                        error: _vm.activeError!,
                        strings: s,
                        onRetry: _vm.retry,
                      ),
                    ),

                  // Left-side vertical volume slider in landscape / TV mode
                  if (_isLandscapePlayer(context) &&
                      (_controlsVisible || _volumeOverlayVisible || _isPausedState))
                    Positioned(
                      left: 16,
                      top: MediaQuery.of(context).padding.top + 64,
                      bottom: 96,
                      child: Center(
                        child: _VerticalVolumeBar(
                          focusNode: _volumeFocusNode,
                          volume: _vm.isMuted ? 0.0 : _vm.volume,
                          isMuted: _vm.isMuted,
                          onChanged: (v) {
                            _wakeVolumeOverlay();
                            _vm.setVolume(v);
                          },
                          onAdjustVolume: (delta) {
                            _wakeControls();
                            _wakeVolumeOverlay();
                            _vm.adjustVolume(delta);
                          },
                          onToggleMute: () {
                            _wakeControls();
                            _wakeVolumeOverlay();
                            _vm.toggleMute();
                          },
                          onMoveRight: () {
                            _wakeControls();
                            if (!_vm.isLive &&
                                _vm.durationMs != null &&
                                _vm.durationMs! > 0) {
                              _seekSliderFocusNode.requestFocus();
                            } else {
                              _playPauseFocusNode.requestFocus();
                            }
                          },
                        ),
                      ),
                    ),

                  // Top & Bottom controls (stay visible while paused)
                  if (_controlsVisible || _isPausedState) ...[
                    _buildTopBar(context, s),
                    _buildBottomBar(context, s),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
    );
  }

  Widget _buildVideoSurface() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return const AndroidView(
        viewType: NativePlayerBridge.platformViewType,
        creationParamsCodec: StandardMessageCodec(),
      );
    }
    return const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Text(
          'Media3 PlatformView (Android)',
          style: TextStyle(color: Colors.white38),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, AppStrings s) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          8,
          MediaQuery.of(context).padding.top + 4,
          12,
          12,
        ),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xCC000000), Colors.transparent],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              focusNode: _topBackFocusNode,
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _vm.channel.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    _vm.channel.displayUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            if (_vm.isLive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  _vm.liveOffsetMs != null
                      ? '${s.live} · ${(_vm.liveOffsetMs! / 1000).toStringAsFixed(1)}s'
                      : s.live,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, AppStrings s) {
    final durationMs = _vm.durationMs;
    final canSeek = !_vm.isLive && durationMs != null && durationMs > 0;
    final sliderValue = canSeek
        ? _vm.positionMs.clamp(0, durationMs).toDouble()
        : 0.0;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          12,
          14,
          12,
          MediaQuery.of(context).padding.bottom + 8,
        ),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xDD000000), Colors.transparent],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canSeek)
              Focus(
                focusNode: _seekSliderFocusNode,
                onKeyEvent: (node, event) {
                  final isDown = event is KeyDownEvent;
                  final isRepeat = event is KeyRepeatEvent;
                  if (!isDown && !isRepeat) return KeyEventResult.ignored;
                  final key = event.logicalKey;
                  if (key == LogicalKeyboardKey.arrowLeft) {
                    _wakeControls();
                    _vm.seekRelative(-10000);
                    return KeyEventResult.handled;
                  }
                  if (key == LogicalKeyboardKey.arrowRight) {
                    _wakeControls();
                    _vm.seekRelative(10000);
                    return KeyEventResult.handled;
                  }
                  if (isDown && key == LogicalKeyboardKey.arrowDown) {
                    _wakeControls();
                    _playPauseFocusNode.requestFocus();
                    return KeyEventResult.handled;
                  }
                  if (isDown && key == LogicalKeyboardKey.arrowUp) {
                    _wakeControls();
                    if (_isLandscapePlayer(context)) {
                      _volumeFocusNode.requestFocus();
                    } else {
                      _topBackFocusNode.requestFocus();
                    }
                    return KeyEventResult.handled;
                  }
                  if (isDown &&
                      (key == LogicalKeyboardKey.select ||
                          key == LogicalKeyboardKey.enter ||
                          key == LogicalKeyboardKey.numpadEnter)) {
                    _wakeControls();
                    _vm.togglePlayPause();
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: Builder(
                  builder: (ctx) {
                    final focused = Focus.of(ctx).hasFocus;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: focused
                            ? Border.all(
                                color: const Color(0xFF00B4D8),
                                width: 2,
                              )
                            : null,
                        color: focused ? const Color(0x2200B4D8) : null,
                      ),
                      child: Row(
                        children: [
                          Text(
                            _formatDuration(_vm.positionMs),
                            style: const TextStyle(
                              color: Colors.white,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                          Expanded(
                            child: ExcludeFocus(
                              child: Slider(
                                value: sliderValue,
                                max: durationMs.toDouble(),
                                onChanged: (v) {
                                  _wakeControls();
                                  _vm.seekTo(v.toInt());
                                },
                              ),
                            ),
                          ),
                          Text(
                            _formatDuration(durationMs),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                final isCompactPhone = constraints.maxWidth < 460;
                final useLeftVerticalVolume = _isLandscapePlayer(context);
                final nodes = _bottomBarNodes;
                return Focus(
                  skipTraversal: true,
                  onKeyEvent: (node, event) {
                    if (event is! KeyDownEvent) return KeyEventResult.ignored;
                    final key = event.logicalKey;
                    final currentIdx = nodes.indexWhere((n) => n.hasFocus);
                    if (key == LogicalKeyboardKey.arrowRight && currentIdx >= 0) {
                      _wakeControls();
                      final nextIdx = (currentIdx + 1).clamp(0, nodes.length - 1);
                      nodes[nextIdx].requestFocus();
                      return KeyEventResult.handled;
                    }
                    if (key == LogicalKeyboardKey.arrowLeft && currentIdx >= 0) {
                      _wakeControls();
                      if (currentIdx == 0 && useLeftVerticalVolume) {
                        _volumeFocusNode.requestFocus();
                      } else {
                        final prevIdx = (currentIdx - 1).clamp(0, nodes.length - 1);
                        nodes[prevIdx].requestFocus();
                      }
                      return KeyEventResult.handled;
                    }
                    if (key == LogicalKeyboardKey.arrowUp) {
                      _wakeControls();
                      if (canSeek) {
                        _seekSliderFocusNode.requestFocus();
                      } else if (useLeftVerticalVolume) {
                        _volumeFocusNode.requestFocus();
                      } else {
                        _topBackFocusNode.requestFocus();
                      }
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: isCompactPhone
                      ? Row(
                          children: [
                            _PlayerBarButton(
                              focusNode: _playPauseFocusNode,
                              tooltip: _vm.isPlaying ? s.pause : s.play,
                              compact: true,
                              onPressed: () {
                                _wakeControls();
                                _vm.togglePlayPause();
                              },
                              child: Icon(
                                _vm.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            if (!useLeftVerticalVolume)
                              _PlayerBarButton(
                                tooltip: _vm.isMuted
                                    ? s.t('Unmute', '取消静音')
                                    : s.t('Mute', '静音'),
                                compact: true,
                                onPressed: () {
                                  _wakeControls();
                                  _vm.toggleMute();
                                },
                                child: Icon(
                                  _vm.isMuted || _vm.volume == 0
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            const Spacer(),
                            _PlayerBarButton(
                              focusNode: _resizeFocusNode,
                              tooltip: s.t('Aspect Ratio', '画面比例'),
                              compact: true,
                              horizontalPadding: 8,
                              onPressed: () {
                                _wakeControls();
                                _vm.cycleResizeMode();
                              },
                              child: Text(
                                _resizeLabel(_vm.resizeMode, s),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            _PlayerBarButton(
                              focusNode: _tracksFocusNode,
                              tooltip: s.tracks,
                              compact: true,
                              onPressed: () => _showTracksSheet(s),
                              child: const Icon(
                                Icons.subtitles_rounded,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 4),
                            _PlayerBarButton(
                              focusNode: _diagnosticsFocusNode,
                              tooltip: s.diagnostics,
                              compact: true,
                              onPressed: () {
                                _wakeControls();
                                _vm.toggleDiagnostics();
                              },
                              child: Icon(
                                Icons.analytics_outlined,
                                color: _vm.showDiagnostics
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.white,
                              ),
                            ),
                            const SizedBox(width: 4),
                            _PlayerBarButton(
                              focusNode: _fullscreenFocusNode,
                              tooltip: _isFullscreen
                                  ? s.exitFullscreen
                                  : s.fullscreen,
                              compact: true,
                              onPressed: _toggleFullscreen,
                              child: Icon(
                                _isFullscreen
                                    ? Icons.fullscreen_exit_rounded
                                    : Icons.fullscreen_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        )
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            // Centered Play / Pause button
                            _PlayerBarButton(
                              focusNode: _playPauseFocusNode,
                              tooltip: _vm.isPlaying ? s.pause : s.play,
                              onPressed: () {
                                _wakeControls();
                                _vm.togglePlayPause();
                              },
                              child: Icon(
                                _vm.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),
                            Row(
                              children: [
                                if (!useLeftVerticalVolume) ...[
                                  _PlayerBarButton(
                                    tooltip: _vm.isMuted
                                        ? s.t('Unmute', '取消静音')
                                        : s.t('Mute', '静音'),
                                    onPressed: () {
                                      _wakeControls();
                                      _vm.toggleMute();
                                    },
                                    child: Icon(
                                      _vm.isMuted || _vm.volume == 0
                                          ? Icons.volume_off_rounded
                                          : Icons.volume_up_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 90,
                                    child: Slider(
                                      value: _vm.isMuted ? 0.0 : _vm.volume,
                                      onChanged: (v) {
                                        _wakeControls();
                                        _vm.setVolume(v);
                                      },
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                _PlayerBarButton(
                                  focusNode: _resizeFocusNode,
                                  tooltip: s.t('Aspect Ratio', '画面比例'),
                                  horizontalPadding: 12,
                                  onPressed: () {
                                    _wakeControls();
                                    _vm.cycleResizeMode();
                                  },
                                  child: Text(
                                    _resizeLabel(_vm.resizeMode, s),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                _PlayerBarButton(
                                  focusNode: _tracksFocusNode,
                                  tooltip: s.tracks,
                                  onPressed: () => _showTracksSheet(s),
                                  child: const Icon(
                                    Icons.subtitles_rounded,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                _PlayerBarButton(
                                  focusNode: _diagnosticsFocusNode,
                                  tooltip: s.diagnostics,
                                  onPressed: () {
                                    _wakeControls();
                                    _vm.toggleDiagnostics();
                                  },
                                  child: Icon(
                                    Icons.analytics_outlined,
                                    color: _vm.showDiagnostics
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                _PlayerBarButton(
                                  focusNode: _fullscreenFocusNode,
                                  tooltip: _isFullscreen
                                      ? s.exitFullscreen
                                      : s.fullscreen,
                                  onPressed: _toggleFullscreen,
                                  child: Icon(
                                    _isFullscreen
                                        ? Icons.fullscreen_exit_rounded
                                        : Icons.fullscreen_rounded,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  bool _isLandscapePlayer(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return size.width > size.height || size.width >= 720;
  }

  String _resizeLabel(VideoResizeMode mode, AppStrings s) {
    switch (mode) {
      case VideoResizeMode.fit:
        return s.fit;
      case VideoResizeMode.fill:
        return s.fill;
      case VideoResizeMode.stretch:
        return s.stretch;
    }
  }

  static String _formatDuration(int ms) {
    final totalSeconds = (ms / 1000).floor();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    if (hours > 0) return '$hours:${two(minutes)}:${two(seconds)}';
    return '${two(minutes)}:${two(seconds)}';
  }
}

class _PlayerBarButton extends StatefulWidget {
  const _PlayerBarButton({
    this.focusNode,
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.compact = false,
    this.horizontalPadding,
  });

  final FocusNode? focusNode;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  final bool compact;
  final double? horizontalPadding;

  @override
  State<_PlayerBarButton> createState() => _PlayerBarButtonState();
}

class _PlayerBarButtonState extends State<_PlayerBarButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final hPad = widget.horizontalPadding ?? (widget.compact ? 6.0 : 10.0);
    final vPad = widget.compact ? 6.0 : 8.0;
    return Tooltip(
      message: widget.tooltip,
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) {
            final key = event.logicalKey;
            if (key == LogicalKeyboardKey.select ||
                key == LogicalKeyboardKey.enter ||
                key == LogicalKeyboardKey.numpadEnter) {
              widget.onPressed();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
            decoration: BoxDecoration(
              color: _focused ? const Color(0x5500B4D8) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _focused ? const Color(0xFF00B4D8) : Colors.transparent,
                width: 2.5,
              ),
              boxShadow: _focused
                  ? [
                      BoxShadow(
                        color: const Color(0xFF00B4D8).withValues(alpha: 0.4),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _VerticalVolumeBar extends StatefulWidget {
  const _VerticalVolumeBar({
    required this.focusNode,
    required this.volume,
    required this.isMuted,
    required this.onChanged,
    required this.onAdjustVolume,
    required this.onToggleMute,
    required this.onMoveRight,
  });

  final FocusNode focusNode;
  final double volume;
  final bool isMuted;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onAdjustVolume;
  final VoidCallback onToggleMute;
  final VoidCallback onMoveRight;

  @override
  State<_VerticalVolumeBar> createState() => _VerticalVolumeBarState();
}

class _VerticalVolumeBarState extends State<_VerticalVolumeBar> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final percent = (widget.volume * 100).round();
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) {
        if (_focused != focused) {
          setState(() => _focused = focused);
        }
      },
      onKeyEvent: (node, event) {
        final isDown = event is KeyDownEvent;
        final isRepeat = event is KeyRepeatEvent;
        if (!isDown && !isRepeat) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowUp) {
          widget.onAdjustVolume(0.05);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowDown) {
          widget.onAdjustVolume(-0.05);
          return KeyEventResult.handled;
        }
        if (isDown &&
            (key == LogicalKeyboardKey.select ||
                key == LogicalKeyboardKey.enter ||
                key == LogicalKeyboardKey.numpadEnter)) {
          widget.onToggleMute();
          return KeyEventResult.handled;
        }
        if (isDown && key == LogicalKeyboardKey.arrowRight) {
          widget.onMoveRight();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 56,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: _focused ? const Color(0xEE102036) : const Color(0xCC09101C),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _focused
                ? const Color(0xFF00B4D8)
                : const Color(0x5500B4D8),
            width: _focused ? 2.5 : 1.0,
          ),
          boxShadow: _focused
              ? [
                  BoxShadow(
                    color: const Color(0xFF00B4D8).withValues(alpha: 0.35),
                    blurRadius: 12,
                  ),
                ]
              : null,
        ),
        child: ExcludeFocus(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$percent%',
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 150,
                child: RotatedBox(
                  quarterTurns: 3,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 7),
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 14),
                    ),
                    child: Slider(
                      value: widget.volume.clamp(0.0, 1.0),
                      onChanged: widget.onChanged,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  widget.isMuted || widget.volume == 0
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                onPressed: widget.onToggleMute,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReconnectBanner extends StatelessWidget {
  const _ReconnectBanner({
    required this.status,
    required this.strings,
    required this.onCancel,
  });

  final ReconnectStatus status;
  final AppStrings strings;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final delaySec = (status.nextDelayMs / 1000).toStringAsFixed(0);
    return Material(
      color: const Color(0xDD2E1F08),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text(
              strings.t(
                'Reconnecting (${status.attempt}/${status.maxAttempts}) in ${delaySec}s...',
                '正在重连 (${status.attempt}/${status.maxAttempts})，${delaySec}s 后重试...',
              ),
              style: const TextStyle(color: Colors.amberAccent, fontSize: 13),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onCancel,
              child: Text(strings.cancel),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.error,
    required this.strings,
    required this.onRetry,
  });

  final PlayerErrorInfo error;
  final AppStrings strings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final presentation =
        ErrorMapper.describe(error.category, zh: strings.isZh);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Card(
        color: const Color(0xEE1A1114),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Colors.redAccent),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: Colors.redAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      presentation.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                presentation.hint,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${error.code}\n${error.message}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: Colors.white70,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: '${error.code}: ${error.message}'),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(strings.copied)),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text(strings.t('Copy Code', '复制错误码')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(strings.retry),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
