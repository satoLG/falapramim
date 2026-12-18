/// Uma prancha: um conjunto de cards mostrados em grade.
final class Board {
  const Board({
    required this.id,
    required this.name,
    this.gridColumns = 3,
    this.position = 0,
  });

  final String id;
  final String name;
  final int gridColumns;
  final int position;

  static const minColumns = 2;
  static const maxColumns = 6;

  factory Board.fromRow(Map<String, Object?> row) => Board(
    id: row['id'] as String,
    name: (row['name'] as String?) ?? '',
    gridColumns: (row['grid_columns'] as int?) ?? 3,
    position: (row['position'] as int?) ?? 0,
  );

  /// Próximo número de colunas, voltando ao mínimo depois do máximo.
  int get nextGridColumns =>
      gridColumns >= maxColumns ? minColumns : gridColumns + 1;
}
