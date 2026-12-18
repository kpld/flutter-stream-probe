import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../state/channel_store.dart';
import '../../state/settings_store.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settingsStore,
    required this.channelStore,
  });

  final SettingsStore settingsStore;
  final ChannelStore channelStore;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settingsStore,
      builder: (context, _) {
        final settings = settingsStore.settings;
        final s = AppStrings(settings.isZh);

        return Scaffold(
          appBar: AppBar(title: Text(s.settings)),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                children: [
                  _SectionHeader(s.t('Playback Engine (Media3)', '播放引擎 (Media3)')),
                  SwitchListTile(
                    autofocus: true,
                    title: Text(s.t('Prefer Hardware Decoder', '优先硬件解码')),
                    subtitle: Text(
                      '${s.t('Uses device MediaCodec hardware decoders first.', '优先调用设备 MediaCodec 硬件解码器。')} (${s.nextPlaybackNote})',
                    ),
                    value: settings.preferHardwareDecoder,
                    onChanged: (v) => settingsStore.update(
                      settings.copyWith(preferHardwareDecoder: v),
                    ),
                  ),
                  ListTile(
                    title: Text(s.t('Minimum Buffer Duration', '最小缓冲时长')),
                    subtitle: Text(
                      '${(settings.minBufferMs / 1000).toStringAsFixed(0)} s · ${s.nextPlaybackNote}',
                    ),
                    trailing: DropdownButton<int>(
                      value: _snapToOption(
                        settings.minBufferMs,
                        const [5000, 10000, 15000, 30000],
                      ),
                      items: const [5000, 10000, 15000, 30000]
                          .map(
                            (ms) => DropdownMenuItem(
                              value: ms,
                              child: Text('${ms ~/ 1000} s'),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        final nextMax =
                            settings.maxBufferMs < val ? val : settings.maxBufferMs;
                        settingsStore.update(
                          settings.copyWith(
                            minBufferMs: val,
                            maxBufferMs: nextMax,
                          ),
                        );
                      },
                    ),
                  ),
                  ListTile(
                    title: Text(s.t('Maximum Buffer Duration', '最大缓冲时长')),
                    subtitle: Text(
                      '${(settings.maxBufferMs / 1000).toStringAsFixed(0)} s · ${s.nextPlaybackNote}',
                    ),
                    trailing: DropdownButton<int>(
                      value: _snapToOption(
                        settings.maxBufferMs,
                        const [15000, 30000, 50000, 90000],
                      ),
                      items: const [15000, 30000, 50000, 90000]
                          .map(
                            (ms) => DropdownMenuItem(
                              value: ms,
                              child: Text('${ms ~/ 1000} s'),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        final nextMin =
                            settings.minBufferMs > val ? val : settings.minBufferMs;
                        settingsStore.update(
                          settings.copyWith(
                            minBufferMs: nextMin,
                            maxBufferMs: val,
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  _SectionHeader(s.t('Diagnostics & Reconnect', '诊断与重连')),
                  SwitchListTile(
                    title: Text(s.t('Show Diagnostics Overlay by Default', '默认开启诊断面板')),
                    subtitle: Text(
                      s.t(
                        'Display real-time 1 Hz metrics when opening the player.',
                        '进入播放页时默认展示每秒刷新的实时诊断浮层。',
                      ),
                    ),
                    value: settings.showDiagnosticsByDefault,
                    onChanged: (v) => settingsStore.update(
                      settings.copyWith(showDiagnosticsByDefault: v),
                    ),
                  ),
                  ListTile(
                    title: Text(s.t('Auto-Reconnect Attempts', '断流自动重连次数')),
                    subtitle: Text(
                      s.t(
                        'Backoff delays: 2s / 5s / 10s (continuous session stats).',
                        '退避间隔：2s / 5s / 10s（重连期间统计连续累计）。',
                      ),
                    ),
                    trailing: DropdownButton<int>(
                      value: settings.maxReconnectAttempts.clamp(0, 5),
                      items: [0, 1, 2, 3, 5]
                          .map(
                            (n) => DropdownMenuItem(
                              value: n,
                              child: Text(n == 0 ? s.t('Off', '关闭') : '$n'),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        settingsStore.update(
                          settings.copyWith(maxReconnectAttempts: val),
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  _SectionHeader(s.t('Interface & Data', '界面与数据')),
                  ListTile(
                    title: Text(s.t('Language', '界面语言')),
                    trailing: SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'system',
                          label: Text(s.t('Auto', '自动')),
                        ),
                        const ButtonSegment(value: 'en', label: Text('EN')),
                        const ButtonSegment(value: 'zh', label: Text('中文')),
                      ],
                      selected: {
                        const {'system', 'en', 'zh'}.contains(settings.localeCode)
                            ? settings.localeCode
                            : 'system',
                      },
                      onSelectionChanged: (selection) {
                        settingsStore.update(
                          settings.copyWith(localeCode: selection.first),
                        );
                      },
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.restore_rounded),
                    title: Text(s.t('Restore Built-in Test Streams', '恢复内置测试流')),
                    subtitle: Text(
                      s.t(
                        'Replaces current channel list with the default public streams.',
                        '用默认公开测试流重置当前频道列表。',
                      ),
                    ),
                    onTap: () async {
                      await channelStore.resetToDefaults();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              s.t('Built-in streams restored.', '已恢复内置测试流。'),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  const Divider(),
                  _SectionHeader(s.t('About', '关于')),
                  const ListTile(
                    leading: Icon(Icons.info_outline_rounded),
                    title: Text('StreamProbe'),
                    subtitle: Text('v1.0.1 · Flutter + Native Android Media3'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(s.t('Open-Source Licenses', '开源许可')),
                    onTap: () {
                      showLicensePage(
                        context: context,
                        applicationName: 'StreamProbe',
                        applicationVersion: '1.0.1',
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static int _snapToOption(int value, List<int> options) {
    if (options.contains(value)) return value;
    var best = options.first;
    var bestDiff = (value - best).abs();
    for (final opt in options) {
      final diff = (value - opt).abs();
      if (diff < bestDiff) {
        best = opt;
        bestDiff = diff;
      }
    }
    return best;
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w600,
          fontSize: 13,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
