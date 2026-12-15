import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../core/protocol_detector.dart';
import '../../models/channel.dart';
import '../../models/stream_type.dart';

class ChannelEditorScreen extends StatefulWidget {
  const ChannelEditorScreen({
    super.key,
    required this.strings,
    this.initialChannel,
    required this.onTestPlay,
  });

  final AppStrings strings;
  final Channel? initialChannel;
  final void Function(Channel candidate) onTestPlay;

  @override
  State<ChannelEditorScreen> createState() => _ChannelEditorScreenState();
}

class _ChannelEditorScreenState extends State<ChannelEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _groupController;
  late final FocusNode _nameFocusNode;
  late final FocusNode _urlFocusNode;
  late final FocusNode _groupFocusNode;

  late StreamType _selectedType;
  bool _userOverrodeType = false;

  FocusNode _createFieldFocusNode(String label) {
    return FocusNode(
      debugLabel: label,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            node.focusInDirection(TraversalDirection.down);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            node.focusInDirection(TraversalDirection.up);
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
    );
  }

  @override
  void initState() {
    super.initState();
    final c = widget.initialChannel;
    _nameController = TextEditingController(text: c?.name ?? '');
    _urlController = TextEditingController(text: c?.url ?? '');
    _groupController = TextEditingController(text: c?.group ?? '');
    _nameFocusNode = _createFieldFocusNode('EditorNameField');
    _urlFocusNode = _createFieldFocusNode('EditorUrlField');
    _groupFocusNode = _createFieldFocusNode('EditorGroupField');
    _selectedType = c?.type ?? StreamType.auto;
    _userOverrodeType = c != null;
  }

  @override
  void dispose() {
    _nameFocusNode.dispose();
    _urlFocusNode.dispose();
    _groupFocusNode.dispose();
    _nameController.dispose();
    _urlController.dispose();
    _groupController.dispose();
    super.dispose();
  }

  void _onUrlChanged(String value) {
    if (!_userOverrodeType) {
      final detected = ProtocolDetector.detect(value);
      if (detected != _selectedType) {
        setState(() => _selectedType = detected);
      }
    }
  }

  Channel _buildCandidate() {
    final existing = widget.initialChannel;
    final url = _urlController.text.trim();
    final rawName = _nameController.text.trim();
    final group = _groupController.text.trim();
    return Channel(
      id: existing?.id ?? 'ch-${DateTime.now().microsecondsSinceEpoch}',
      name: rawName.isNotEmpty ? rawName : url,
      url: url,
      type: _selectedType,
      isFavorite: existing?.isFavorite ?? false,
      lastPlayedAt: existing?.lastPlayedAt,
      group: group.isEmpty ? null : group,
      isBuiltIn: existing?.isBuiltIn ?? false,
      notes: existing?.notes,
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_buildCandidate());
  }

  void _testPlay() {
    if (!_formKey.currentState!.validate()) return;
    widget.onTestPlay(_buildCandidate());
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final isEdit = widget.initialChannel != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? s.t('Edit Stream', '编辑流地址') : s.addStream),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    focusNode: _nameFocusNode,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: s.t('Channel Name', '频道名称'),
                      hintText: s.t('e.g. Lab RTSP Camera 1', '例如：实验室 RTSP 摄像头 1'),
                      border: const OutlineInputBorder(),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2.5,
                        ),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return s.t('Please enter a channel name', '请输入频道名称');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _urlController,
                    focusNode: _urlFocusNode,
                    onChanged: _onUrlChanged,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: s.t('Stream URL', '流媒体地址'),
                      hintText: 'rtsp://... | https://.../master.m3u8 | .mpd | .mp4',
                      border: const OutlineInputBorder(),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2.5,
                        ),
                      ),
                      helperText: s.t(
                        'Credentials (user:pass@host) are masked in lists and diagnostic exports.',
                        '包含账号密码（user:pass@host）的地址在列表和诊断导出中会自动脱敏。',
                      ),
                    ),
                    validator: (v) {
                      if (v == null || !ProtocolDetector.isValidStreamUrl(v)) {
                        return s.t(
                          'Enter a valid http, https, rtsp, or rtsps URL',
                          '请输入有效的 http / https / rtsp / rtsps 地址',
                        );
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<StreamType>(
                    initialValue: _selectedType,
                    decoration: InputDecoration(
                      labelText: s.t('Protocol Type', '协议类型'),
                      border: const OutlineInputBorder(),
                    ),
                    items: StreamType.values
                        .map(
                          (type) => DropdownMenuItem(
                            value: type,
                            child: Text(type.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedType = value;
                          _userOverrodeType = true;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _groupController,
                    focusNode: _groupFocusNode,
                    decoration: InputDecoration(
                      labelText: s.t('Group (Optional)', '分组（可选）'),
                      hintText: s.t('e.g. Live, QA, Lab', '例如：直播、测试环境'),
                      border: const OutlineInputBorder(),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _testPlay,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(s.testPlay),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _submit,
                          icon: const Icon(Icons.save_rounded),
                          label: Text(s.save),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
