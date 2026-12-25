/// Only the X_WORK hub enables this panel. It reads a task snapshot
/// from the local client, keeping Todoist credentials outside the VPN process.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../term/keys.dart';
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
  List<({String label, String due, String title, String detail})> _rows = [];
  int? _selected;
  int _offset = 0;
  int _maxOffset = 0;
  bool get expanded => _selected != null;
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
    if (expanded) return;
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
        detail: (item['detail'] is String ? item['detail'] as String : '')
            .split('\n')
            .map(_clean)
            .join('\n'),
      );
    }).toList();
    _count = count;
    _local = data['local'] == true;
  }

  Future<void> refresh(void Function() repaint) async {
    final path = executable;
    if (_closed || path == null || _loading || expanded) return;
    final now = DateTime.now();
    if (_checked != null && now.difference(_checked!).inSeconds < 30) return;
    _checked = now;
    _loading = true;
    try {
      final child = await Process.start(path, ['panel', 'details']);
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

  bool select(int index) {
    if (index < 0 || index >= _rows.length) return false;
    _selected = index;
    _offset = 0;
    return true;
  }

  bool handleKey(KeyEvent key) {
    if (executable == null) return false;
    if (!expanded) return key.kind == KeyKind.f8 && select(0);
    final index = _selected!;
    if (key.kind == KeyKind.escape ||
        key.kind == KeyKind.f8 ||
        key.isChar('q')) {
      _selected = null;
    } else if (key.kind == KeyKind.left) {
      select(index - 1);
    } else if (key.kind == KeyKind.right) {
      select(index + 1);
    } else if (key.kind == KeyKind.down || key.kind == KeyKind.pageDown) {
      _offset =
          (_offset + (key.kind == KeyKind.down ? 1 : 8)).clamp(0, _maxOffset);
    } else if (key.kind == KeyKind.up || key.kind == KeyKind.pageUp) {
      _offset =
          (_offset - (key.kind == KeyKind.up ? 1 : 8)).clamp(0, _maxOffset);
    }
    return true;
  }

  bool click(int y, int h) {
    if (expanded || y < 3 || y >= h - 3) return false;
    final step = h >= 21 ? 3 : 2;
    if ((y - 3) % step > 1 || y - (y - 3) % step + 1 >= h - 3) return false;
    return select((y - 3) ~/ step);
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

    if (expanded) {
      final item = _rows[_selected!];
      final lines = <String>[];
      final text = item.detail.isEmpty ? item.title : item.detail;
      for (final paragraph in text.split('\n')) {
        var buf = StringBuffer();
        var cells = 0;
        for (final rune in paragraph.runes) {
          final width = runeWidth(rune);
          if (cells + width > r.width - 4) {
            lines.add(buf.toString());
            buf = StringBuffer();
            cells = 0;
          }
          buf.writeCharCode(rune);
          cells += width;
        }
        lines.add(buf.toString());
      }
      _maxOffset = (lines.length - r.height + 3).clamp(0, lines.length);
      _offset = _offset.clamp(0, _maxOffset);
      for (var y = 1; y < r.height - 2 && y - 1 + _offset < lines.length; y++) {
        line(y, lines[y - 1 + _offset], theme.text);
      }
      line(r.height - 2, '←/→ task   ↑/↓ scroll   Esc back', theme.purple);
      return;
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
    line(r.height - 2, 'F8 details · ←/→ task', theme.purple);
  }
}
