-- Símbolo da prancha (nome de um ícone do app) e como a imagem do card
-- ocupa o espaço: 'cover' preenche o topo inteiro, 'contain' mostra inteira.

alter table public.boards
  add column icon text;

alter table public.cards
  add column image_fit text not null default 'cover'
    check (image_fit in ('cover', 'contain'));
