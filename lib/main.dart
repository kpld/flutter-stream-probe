import 'dart:async';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/native_player_bridge.dart';
import 'state/channel_store.dart';
import 'state/settings_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final settingsStore = SettingsStore();
  final channelStore = ChannelStore();
  final bridge = NativePlayerBridge();

  // Render first frame immediately with built-in defaults, then hydrate
  // persisted settings and channels asynchronously without blocking startup.
  runApp(
    StreamProbeApp(
      channelStore: channelStore,
      settingsStore: settingsStore,
      bridge: bridge,
    ),
  );

  unawaited(
    Future.wait([
      settingsStore.load(),
      channelStore.load(),
    ]),
  );
}
