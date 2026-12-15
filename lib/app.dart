import 'package:material_ui/material_ui.dart';

import 'services/native_player_bridge.dart';
import 'state/channel_store.dart';
import 'state/settings_store.dart';
import 'ui/screens/home_screen.dart';

class StreamProbeApp extends StatelessWidget {
  const StreamProbeApp({
    super.key,
    required this.channelStore,
    required this.settingsStore,
    required this.bridge,
  });

  final ChannelStore channelStore;
  final SettingsStore settingsStore;
  final NativePlayerBridge bridge;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF00B4D8),
      brightness: Brightness.dark,
      surface: const Color(0xFF0B111A),
    );

    const focusAccent = Color(0xFF00B4D8);
    const focusFill = Color(0x3800B4D8);
    const focusBorder = BorderSide(color: focusAccent, width: 2.5);

    return MaterialApp(
      title: 'StreamProbe',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFF0B111A),
        focusColor: focusFill,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F1724),
          elevation: 0,
        ),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            side: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.focused)
                  ? focusBorder
                  : BorderSide.none,
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.focused) ? focusFill : null,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: ButtonStyle(
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            side: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.focused)
                  ? focusBorder
                  : BorderSide.none,
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.focused) ? focusFill : null,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: ButtonStyle(
            side: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.focused)
                  ? focusBorder
                  : const BorderSide(color: Colors.white24),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.focused) ? focusFill : null,
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: ButtonStyle(
            side: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.focused)
                  ? const BorderSide(color: Colors.white, width: 2.5)
                  : BorderSide.none,
            ),
          ),
        ),
        listTileTheme: ListTileThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      home: HomeScreen(
        channelStore: channelStore,
        settingsStore: settingsStore,
        bridge: bridge,
      ),
    );
  }
}
