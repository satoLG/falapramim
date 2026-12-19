-- Grade da prancha: colunas x linhas definem o tamanho de cada card,
-- e o alinhamento diz onde os cards ficam quando não enchem a grade.

alter table public.boards
  drop constraint if exists boards_grid_columns_check;

alter table public.boards
  alter column grid_columns set default 2,
  add constraint boards_grid_columns_check check (grid_columns between 1 and 6),
  add column grid_rows integer not null default 2
    check (grid_rows between 1 and 6),
  add column align_x text not null default 'center'
    check (align_x in ('start', 'center', 'end')),
  add column align_y text not null default 'center'
    check (align_y in ('start', 'center', 'end'));
