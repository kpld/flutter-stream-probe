import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamprobe/app.dart';
import 'package:streamprobe/core/l10n.dart';
import 'package:streamprobe/models/channel.dart';
import 'package:streamprobe/models/player_models.dart';
import 'package:streamprobe/models/stream_type.dart';
import 'package:streamprobe/services/native_player_bridge.dart';
import 'package:streamprobe/state/channel_store.dart';
import 'package:streamprobe/state/settings_store.dart';
import 'package:streamprobe/ui/widgets/diagnostics_overlay.dart';

void main() {
  testWidgets('HomeScreen renders channels, masks credentials, and filters by search',
      (tester) async {
    final channelStore = ChannelStore(
      initialChannels: const [
        Channel(
          id: 'c1',
          name: 'Mux HLS Demo',
          url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
          type: StreamType.hls,
          isFavorite: true,
        ),
        Channel(
          id: 'c2',
          name: 'Lab RTSP Cam',
          url: 'rtsp://admin:topsecret@192.168.1.99:554/stream',
          type: StreamType.rtsp,
        ),
      ],
    );
    final settingsStore = SettingsStore();
    final bridge = NativePlayerBridge();

    await tester.pumpWidget(
      StreamProbeApp(
        channelStore: channelStore,
        settingsStore: settingsStore,
        bridge: bridge,
      ),
    );

    expect(find.text('Mux HLS Demo'), findsWidgets);
    expect(find.text('Lab RTSP Cam'), findsOneWidget);
    // Credentials must be masked in the channel list
    expect(find.textContaining('topsecret'), findsNothing);
    expect(find.textContaining('rtsp://***:***@192.168.1.99:554/stream'), findsOneWidget);

    // Search filter
    await tester.enterText(find.byType(TextField), 'RTSP');
    await tester.pumpAndSettle();

    expect(find.text('Lab RTSP Cam'), findsOneWidget);
    expect(find.text('Mux HLS Demo'), findsNothing);
    // Verify D-pad Down moves focus out of the search TextField (Android TV fix)
    final searchField = find.byType(TextField);
    await tester.tap(searchField);
    await tester.pump();
    final beforeFocus = FocusManager.instance.primaryFocus;
    expect(beforeFocus?.debugLabel, 'HomeSearchField');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, isNot('HomeSearchField'));
  });

  testWidgets('DiagnosticsOverlay renders em-dash (—) for unavailable metrics',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DiagnosticsOverlay(
            stats: PlayerStats(),
            strings: AppStrings(false),
          ),
        ),
      ),
    );

    expect(find.text('Diagnostics'), findsOneWidget);
    // Multiple null fields should render as "—" rather than fabricated zeros
    expect(find.text(kEmptyMetric), findsAtLeastNWidgets(8));
    expect(find.text('— (est.)'), findsOneWidget);
  });
}
