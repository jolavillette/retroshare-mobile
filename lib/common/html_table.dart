import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:html/dom.dart' as dom;

/// The cells of a row at most: a colspan written by a stranger is not trusted.
const _maxColumns = 50;

/// The rows of a table, not those of a table inside one of its cells.
List<dom.Element> _rowsOf(dom.Element table) => [
      for (final child in table.children)
        if (child.localName == 'tr')
          child
        else if (const {'thead', 'tbody', 'tfoot'}.contains(child.localName))
          ...child.children.where((row) => row.localName == 'tr'),
    ];

int _span(dom.Element cell, String name, int most) =>
    (int.tryParse(cell.attributes[name] ?? '') ?? 1).clamp(1, max(1, most));

/// The cells of [table] in a grid, every row with the same number of columns.
/// A cell over several columns or rows is in the first one, the others are
/// null. Empty when the table has no cell.
List<List<dom.Element?>> tableGrid(dom.Element table) {
  final rows = _rowsOf(table);
  final grid = [for (final _ in rows) <int, dom.Element?>{}];
  var columns = 0;
  for (var y = 0; y < rows.length; y++) {
    var x = 0;
    for (final cell in rows[y].children) {
      if (cell.localName != 'td' && cell.localName != 'th') continue;
      while (grid[y].containsKey(x)) {
        x++;
      }
      if (x >= _maxColumns) break;
      final width = _span(cell, 'colspan', _maxColumns - x);
      final height = _span(cell, 'rowspan', rows.length - y);
      for (var dy = 0; dy < height; dy++) {
        for (var dx = 0; dx < width; dx++) {
          grid[y + dy].putIfAbsent(x + dx, () => null);
        }
      }
      grid[y][x] = cell;
      x += width;
      columns = max(columns, x);
    }
  }
  if (columns == 0) return const [];
  return [
    for (final row in grid) [for (var x = 0; x < columns; x++) row[x]],
  ];
}

/// Shows the tables of a message, which flutter_html leaves out. A table wider
/// than the screen scrolls sideways. [cell] shows the HTML of one cell.
HtmlExtension tableExtension(Widget Function(String html) cell) => TagExtension(
      tagsToExtend: {'table'},
      builder: (context) {
        final table = context.element;
        final grid = table == null ? const <List<dom.Element?>>[] : tableGrid(table);
        if (grid.isEmpty) return const SizedBox.shrink();
        return _HtmlTable(grid, cell);
      },
    );

class _HtmlTable extends StatelessWidget {
  const _HtmlTable(this.grid, this.cell);

  final List<List<dom.Element?>> grid;
  final Widget Function(String html) cell;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    // A table of one column is used for the layout of a page: no frame.
    final single = grid.first.length == 1;
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: MinColumnWidth(
          const IntrinsicColumnWidth(),
          FixedColumnWidth(screen * (single ? 0.7 : 0.5)),
        ),
        border: single ? null : TableBorder.all(color: colors.outlineVariant),
        children: [
          for (final row in grid)
            TableRow(
              children: [
                for (final element in row)
                  if (element == null)
                    const SizedBox.shrink()
                  else
                    Padding(
                      padding: single
                          ? EdgeInsets.zero
                          : const EdgeInsets.symmetric(horizontal: 4),
                      child: cell(
                        element.localName == 'th'
                            ? '<b>${element.innerHtml}</b>'
                            : element.innerHtml,
                      ),
                    ),
              ],
            ),
        ],
      ),
    );
  }
}
