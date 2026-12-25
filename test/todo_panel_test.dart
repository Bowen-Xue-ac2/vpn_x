import 'dart:convert';

import 'package:mihomo_tui/src/term/keys.dart';
import 'package:mihomo_tui/src/term/screen.dart';
import 'package:mihomo_tui/src/ui/painter.dart';
import 'package:mihomo_tui/src/ui/theme.dart';
import 'package:mihomo_tui/src/ui/todo_panel.dart';
import 'package:test/test.dart';

void main() {
  test('open details on the visible snapshot and return', () {
    final panel = TodoPanel('sample');
    panel.readSnapshot(jsonEncode({
      'count': 2,
      'rows': [
        {'title': 'one', 'detail': 'first detail'},
        {'title': 'two', 'detail': 'second detail'}
      ]
    }));
    expect(panel.handleKey(const KeyEvent(KeyKind.f8)), isTrue);
    panel.handleKey(const KeyEvent(KeyKind.right));
    panel.readSnapshot('{"count":0,"rows":[]}');
    final s = Screen(80, 20);
    panel.draw(Painter(s, Theme.dark), const Rect(0, 0, 80, 20));
    expect(String.fromCharCodes(s.cells.map((c) => c.rune)),
        contains('second detail'));
    panel.handleKey(const KeyEvent(KeyKind.escape));
    expect(panel.expanded, isFalse);
    expect(panel.click(6, 22), isTrue);
  });
  test('no-color keeps the panel text and suppresses RGB and indexed colors',
      () {
    final s = Screen(96, 18);
    TodoPanel('sample').draw(Painter(s, Theme.dark), const Rect(66, 0, 30, 18));
    final renderer = ScreenRenderer()..noColor = true;
    final output = renderer.render(s);
    expect(output, contains('Todoist'));
    expect(output, isNot(matches(RegExp(r'(38|48);(2|5);'))));
  });
  test('the hub owns the panel, including sizing', () {
    expect(TodoPanel(null).width(200), 0);
    final panel = TodoPanel('fixture');
    expect(panel.width(71), 0);
    expect(panel.width(72), 25);
    expect(panel.width(210), 45);
  });

  test('bounded task labels are rendered inside the rail', () {
    final panel = TodoPanel('fixture');
    panel.readSnapshot(jsonEncode({
      'count': 1,
      'local': false,
      'rows': [
        {'title': '中文测试\u001b[2J\n标题', 'label': 'Telegram'}
      ]
    }));
    final screen = Screen(100, 22);
    final painter = Painter(screen, Theme.dark);
    panel.draw(painter, const Rect(68, 0, 32, 22));
    final text = String.fromCharCodes(screen.cells.map((c) => c.rune));
    expect(text, contains('Todoist'));
    expect(text, contains('Telegram'));
    expect(text, isNot(contains('\u001b')));
    for (var y = 0; y < 22; y++) {
      for (var x = 0; x < 68; x++) {
        expect(screen.cellAt(x, y).rune, 32);
      }
    }
    expect(() => panel.readSnapshot('{"count":-1,"rows":[]}'),
        throwsFormatException);
  });
}
