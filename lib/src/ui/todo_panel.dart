/// Only the X_WORK hub enables this panel. It reads task labels and titles
/// from the local client, keeping Todoist credentials outside the VPN process.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../term/style.dart';
import '../term/width.dart';
import 'painter.dart';

class TodoPanel {
  TodoPanel(this.executable);

  factory TodoPanel.fromHub() {
    final appData = Platform.environment['LOCALAPPDATA'];
    if (!Platform.isWindows ||
        Platform.environment['X_WORK_TODO_PANEL'] != '1' ||
        appData == null) {
      return TodoPanel(null);
    }
    final path = '$appData\\Programs\\X_work\\x_todo.exe';
    return TodoPanel(File(path).existsSync() ? path : null);
  }

  final String? executable;
  int? _count;
  bool _local = false;
  bool _closed = false;
  bool _loading = false;
  List<({String label, String due, String title})> _rows = [];
  DateTime? _checked;
  Process? _process;

  int width(int total) {
    if (executable == null || total < 72) return 0;
    return (total ~/ 3).clamp(25, 45);
  }

  void dispose() {
    _closed = true;
    _process?.kill();
  }

  String _clean(Object? field) => (field is String ? field : '')
      .replaceAll(
          RegExp(r'[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]'), ' ')
      .trim();

  void readSnapshot(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final rows = data['rows'] as List;
    final count = data['count'] as int;
    if (count < rows.length || rows.length > 30) {
      throw const FormatException('Invalid task count');
    }
    _rows = rows.map((entry) {
      final item = entry as Map<String, dynamic>;
      return (
        label: _clean(item['label']),
        due: _clean(item['due']),
        title: _clean(item['title']),
      );
    }).toList();
    _count = count;
    _local = data['local'] == true;
  }

  Future<void> refresh(void Function() repaint) async {
    final path = executable;
    if (_closed || path == null || _loading) return;
    final now = DateTime.now();
    if (_checked != null && now.difference(_checked!).inSeconds < 30) return;
    _checked = now;
    _loading = true;
    try {
      final child = await Process.start(path, ['panel']);
      if (_closed) {
        child.kill();
        return;
      }
      _process = child;
      unawaited(child.stdin.close());
      unawaited(child.stderr.drain<void>());
      final text = child.stdout.transform(utf8.decoder).join();
      final payload = await text.timeout(const Duration(seconds: 25));
      if (await child.exitCode != 0) throw const FormatException('No panel');
      readSnapshot(payload);
    } catch (_) {
      _process?.kill();
      _local = true;
    } finally {
      _process = null;
      _loading = false;
      if (!_closed) repaint();
    }
  }

  void draw(Painter p, Rect r) {
    if (r.width < 20 || r.height < 8) return;
    final theme = p.theme;
    p.fill(r, Style(bg: theme.panel));
    p.drawBox(r,
        title: 'Todoist', titleStyle: Style(fg: theme.green, bold: true));
    void line(int row, String text, int color, {bool bold = false}) {
      final space = r.width - 4;
      p.text(r.x + 2, r.y + row, truncate(text, space),
          Style(bg: theme.panel, fg: color, bold: bold),
          maxWidth: space);
    }

    final total = _count;
    final message = total == null
        ? (_local ? 'Unavailable' : 'Syncing…')
        : '$total open${_local ? '  ·  local' : ''}';
    line(1, message, _local ? theme.yellow : theme.muted);
    var y = 3;
    for (var i = 0; i < _rows.length && y + 1 < r.height - 3; i++) {
      final item = _rows[i];
      final key = (i + 1).toString().padLeft(2, '0');
      line(y, 'T$key  ${item.label}  ${item.due}', theme.cyan, bold: true);
      line(y + 1, item.title, theme.text);
      y += r.height >= 21 ? 3 : 2;
    }
    if (total == 0) line(3, '没有待办', theme.muted);
    line(r.height - 2, 'x_work todo', theme.purple);
  }
}
