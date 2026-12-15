import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../../core/l10n.dart';
import '../../core/m3u_parser.dart';
import '../../core/url_sanitizer.dart';
import '../../services/native_player_bridge.dart';

class M3uImportScreen extends StatefulWidget {
  const M3uImportScreen({
    super.key,
    required this.strings,
    required this.bridge,
  });

  final AppStrings strings;
  final NativePlayerBridge bridge;

  @override
  State<M3uImportScreen> createState() => _M3uImportScreenState();
}

class _M3uImportScreenState extends State<M3uImportScreen> {
  final _urlController = TextEditingController();
  final _textController = TextEditingController();
  late final FocusNode _urlFocusNode;

  bool _loading = false;
  String? _loadError;
  String? _sourceLabel;
  M3uParseResult? _parseResult;
  Set<int> _selectedIndices = {};

  @override
  void initState() {
    super.initState();
    _urlFocusNode = FocusNode(
      debugLabel: 'M3uUrlField',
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
  void dispose() {
    _urlFocusNode.dispose();
    _urlController.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _fetchFromUrl() async {
    final rawUrl = _urlController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      setState(() {
        _loadError = widget.strings.t(
          'Enter a valid http:// or https:// M3U URL.',
          '请输入有效的 http:// 或 https:// M3U 链接。',
        );
      });
      return;
    }

    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        setState(() {
          _loadError = 'HTTP ${response.statusCode}';
          _loading = false;
        });
        return;
      }
      _applyContent(response.body, UrlSanitizer.sanitize(rawUrl));
    } catch (e) {
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _pickFile() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final picked = await widget.bridge.pickM3uFile();
      if (picked == null) {
        setState(() => _loading = false);
        return;
      }
      _applyContent(picked.content, picked.name);
    } catch (e) {
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  void _parsePastedText() {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _loadError = widget.strings.t('Paste M3U content first.', '请先粘贴 M3U 内容。');
      });
      return;
    }
    _applyContent(text, widget.strings.t('Pasted M3U', '粘贴的 M3U'));
  }

  void _applyContent(String content, String label) {
    final result = M3uParser.parse(content);
    setState(() {
      _loading = false;
      _loadError = null;
      _sourceLabel = label;
      _parseResult = result;
      _selectedIndices = Set<int>.from(
        List<int>.generate(result.entries.length, (i) => i),
      );
    });
  }

  void _confirmImport() {
    final result = _parseResult;
    if (result == null) return;
    final chosen = <M3uEntry>[];
    for (var i = 0; i < result.entries.length; i++) {
      if (_selectedIndices.contains(i)) {
        chosen.add(result.entries[i]);
      }
    }
    Navigator.of(context).pop(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final result = _parseResult;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.importM3u),
        actions: [
          if (result != null && _selectedIndices.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: _confirmImport,
                icon: const Icon(Icons.download_done_rounded, size: 18),
                label: Text(
                  s.t(
                    'Import (${_selectedIndices.length})',
                    '导入 (${_selectedIndices.length})',
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Source controls
              Card(
                color: const Color(0xFF121A26),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s.t('Load from URL or Local File', '从链接或本地文件导入'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _urlController,
                        focusNode: _urlFocusNode,
                        autofocus: true,
                        keyboardType: TextInputType.url,
                        decoration: InputDecoration(
                          labelText: s.t('M3U Playlist URL', 'M3U 播放列表地址'),
                          hintText: 'https://example.com/playlist.m3u8',
                          border: const OutlineInputBorder(),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: Theme.of(context).colorScheme.primary,
                              width: 2.5,
                            ),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: _loading ? null : _fetchFromUrl,
                            icon: const Icon(Icons.cloud_download_outlined, size: 18),
                            label: Text(s.t('Fetch URL', '拉取链接')),
                          ),
                          OutlinedButton.icon(
                            onPressed: _loading ? null : _pickFile,
                            icon: const Icon(Icons.folder_open_rounded, size: 18),
                            label: Text(s.t('Pick Local File', '选择本地文件')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          s.t('Or paste raw M3U text', '或直接粘贴 M3U 文本'),
                          style: const TextStyle(fontSize: 14),
                        ),
                        children: [
                          TextField(
                            controller: _textController,
                            maxLines: 5,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                            decoration: const InputDecoration(
                              hintText: '#EXTM3U\n#EXTINF:-1,Channel Name\nhttps://example.com/live.m3u8',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonal(
                              onPressed: _loading ? null : _parsePastedText,
                              child: Text(s.t('Parse Text', '解析文本')),
                            ),
                          ),
                        ],
                      ),
                      if (_loading) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(),
                      ],
                      if (_loadError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _loadError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (result != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_sourceLabel ?? ''} · ${result.entries.length} ${s.t('valid', '有效')}, ${result.issues.length} ${s.t('failed', '异常')}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          if (_selectedIndices.length == result.entries.length) {
                            _selectedIndices.clear();
                          } else {
                            _selectedIndices = Set<int>.from(
                              List<int>.generate(result.entries.length, (i) => i),
                            );
                          }
                        });
                      },
                      child: Text(
                        _selectedIndices.length == result.entries.length
                            ? s.t('Deselect All', '取消全选')
                            : s.t('Select All', '全选'),
                      ),
                    ),
                  ],
                ),
                if (result.issues.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Card(
                    color: const Color(0xFF2B1818),
                    child: ExpansionTile(
                      leading: const Icon(Icons.warning_amber_rounded,
                          color: Colors.amber),
                      title: Text(
                        s.t(
                          '${result.issues.length} malformed line(s) skipped',
                          '跳过 ${result.issues.length} 条异常行',
                        ),
                      ),
                      children: result.issues
                          .map(
                            (issue) => ListTile(
                              dense: true,
                              title: Text(
                                'Line ${issue.lineNumber}: ${issue.reason}',
                                style: const TextStyle(fontSize: 13),
                              ),
                              subtitle: Text(
                                UrlSanitizer.sanitize(issue.rawLine),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (result.entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        s.t('No valid stream entries found.', '未找到有效的流媒体条目。'),
                      ),
                    ),
                  )
                else
                  ...List.generate(result.entries.length, (index) {
                    final entry = result.entries[index];
                    final checked = _selectedIndices.contains(index);
                    return CheckboxListTile(
                      value: checked,
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedIndices.add(index);
                          } else {
                            _selectedIndices.remove(index);
                          }
                        });
                      },
                      title: Text(entry.name),
                      subtitle: Text(
                        '${entry.type.label} · ${UrlSanitizer.sanitize(entry.url)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
