/// Onde os cards ficam dentro da grade quando não a preenchem.
enum GridAlign {
  start,
  center,
  end;

  static GridAlign parse(Object? value) => switch (value) {
    'start' => GridAlign.start,
    'end' => GridAlign.end,
    _ => GridAlign.center,
  };
}

/// Uma prancha: cards numa grade de [gridColumns] x [gridRows].
///
/// A grade define o tamanho de cada card: a tela é dividida em colunas e
/// linhas, e cada card ocupa uma célula. Com mais cards do que células, a
/// prancha rola na vertical mantendo o tamanho.
final class Board {
  const Board({
    required this.id,
    required this.name,
    this.icon,
    this.gridColumns = defaultColumns,
    this.gridRows = defaultRows,
    this.alignX = GridAlign.center,
    this.alignY = GridAlign.center,
    this.position = 0,
  });

  final String id;
  final String name;

  /// Símbolo escolhido (chave de `boardSymbols`); nulo nas pranchas antigas.
  final String? icon;
  final int gridColumns;
  final int gridRows;
  final GridAlign alignX;
  final GridAlign alignY;
  final int position;

  static const minCells = 1;
  static const maxCells = 6;

  /// Por padrão os cards são grandes: 2 x 2 por tela.
  static const defaultColumns = 2;
  static const defaultRows = 2;

  factory Board.fromRow(Map<String, Object?> row) => Board(
    id: row['id'] as String,
    name: (row['name'] as String?) ?? '',
    icon: row['icon'] as String?,
    gridColumns: _cells(row['grid_columns'], defaultColumns),
    gridRows: _cells(row['grid_rows'], defaultRows),
    alignX: GridAlign.parse(row['align_x']),
    alignY: GridAlign.parse(row['align_y']),
    position: (row['position'] as int?) ?? 0,
  );

  static int _cells(Object? value, int fallback) =>
      ((value as int?) ?? fallback).clamp(minCells, maxCells);
}
