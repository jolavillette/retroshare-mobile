import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart';
import 'package:retroshare/common/html_table.dart';
import 'package:retroshare/ui/gxs/gxs_body.dart';

void main() {
  List<List<String?>> grid(String html) => [
        for (final row in tableGrid(parse(html).querySelector('table')!))
          [for (final cell in row) cell?.text],
      ];

  test('rows of the same length', () {
    expect(
      grid('<table><thead><tr><th>#</th><th>State</th></tr></thead>'
          '<tbody><tr><td>31</td><td>open</td></tr>'
          '<tr><td>32</td></tr></tbody></table>'),
      [
        ['#', 'State'],
        ['31', 'open'],
        ['32', null],
      ],
    );
  });

  test('cells over several columns and rows', () {
    expect(
      grid('<table><tr><td colspan="2">a</td><td rowspan="9">b</td></tr>'
          '<tr><td>c</td><td>d</td></tr></table>'),
      [
        ['a', null, 'b'],
        ['c', 'd', null],
      ],
    );
  });

  test('no cell, or a huge colspan', () {
    expect(grid('<table></table>'), isEmpty);
    expect(grid('<table><tr></tr></table>'), isEmpty);
    expect(
      grid('<table><tr><td colspan="999999999">a</td></tr></table>')
          .first
          .length,
      50,
    );
  });

  testWidgets('a post shows its tables, one inside another too', (t) async {
    final long = 'word ' * 60;
    const picture = '<img src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEA'
        'AAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='
        '"/>';
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: GxsBody('<p>before</p><table><tr><th>Project</th><th>Use</th></tr>'
              '<tr><td>librnp</td><td>$long</td></tr>'
              '<tr><td>$picture</td><td><a href="https://a.org">link</a></td></tr>'
              '<tr><td colspan="2"><table><tr><td>inner</td><td>x</td></tr>'
              '</table></td></tr></table><p>after</p>'),
        ),
      ),
    ),);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    for (final text in ['before', 'Project', 'librnp', 'inner', 'after']) {
      final found = find.textContaining(text, findRichText: true);
      expect(found, findsWidgets, reason: text);
      expect(t.getSize(found.last).height, greaterThan(0), reason: text);
    }
    final project = t.getTopLeft(find.textContaining('Project', findRichText: true).last);
    final use = t.getTopLeft(find.textContaining('Use', findRichText: true).last);
    expect(use.dx, greaterThan(project.dx));
    expect((use.dy - project.dy).abs(), lessThan(2));
  });
}
