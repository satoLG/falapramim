-- Pranchas e cards, com RLS por usuário, exclusão lógica e
-- "última edição vence" por linha.

-- ---------------------------------------------------------------------------
-- Tabelas
-- ---------------------------------------------------------------------------

create table public.boards (
  id            uuid primary key default gen_random_uuid(),
  owner_id      uuid not null default auth.uid()
                  references auth.users (id) on delete cascade,
  name          text not null default '',
  grid_columns  integer not null default 3 check (grid_columns between 2 and 6),
  position      integer not null default 0,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  version       integer not null default 1
);

create index boards_owner_idx on public.boards (owner_id);

create table public.cards (
  id            uuid primary key default gen_random_uuid(),
  board_id      uuid not null references public.boards (id) on delete cascade,
  owner_id      uuid not null default auth.uid()
                  references auth.users (id) on delete cascade,
  label         text not null default '',
  speech_text   text,
  image_id      text,
  audio_id      text,
  color         text check (color is null or color ~ '^[0-9A-Fa-f]{8}$'),
  position      integer not null default 0,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  version       integer not null default 1
);

create index cards_owner_idx on public.cards (owner_id);
create index cards_board_idx on public.cards (board_id);

-- Necessário para o PowerSync receber a linha inteira em updates e deletes.
alter table public.boards replica identity full;
alter table public.cards replica identity full;

-- ---------------------------------------------------------------------------
-- Última edição vence
-- ---------------------------------------------------------------------------
-- O app grava updated_at no momento da edição, mesmo offline. Quando a
-- escrita chega ao servidor:
--   * se for mais antiga que a versão salva, é ignorada (a linha fica igual);
--   * se for mais nova, é aplicada e version sobe 1.
-- O dono e a data de criação nunca mudam por update.

create or replace function public.apply_last_write_wins()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.updated_at < old.updated_at then
    return old;
  end if;
  new.owner_id   := old.owner_id;
  new.created_at := old.created_at;
  new.version    := old.version + 1;
  return new;
end;
$$;

create trigger boards_last_write_wins
  before update on public.boards
  for each row execute function public.apply_last_write_wins();

create trigger cards_last_write_wins
  before update on public.cards
  for each row execute function public.apply_last_write_wins();

-- ---------------------------------------------------------------------------
-- Acesso: cada usuário só vê e altera o que é seu
-- ---------------------------------------------------------------------------

alter table public.boards enable row level security;
alter table public.cards enable row level security;

grant select, insert, update, delete on public.boards to authenticated;
grant select, insert, update, delete on public.cards to authenticated;

create policy "boards: dono lê" on public.boards
  for select to authenticated
  using (owner_id = (select auth.uid()));

create policy "boards: dono cria" on public.boards
  for insert to authenticated
  with check (owner_id = (select auth.uid()));

create policy "boards: dono altera" on public.boards
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "boards: dono apaga" on public.boards
  for delete to authenticated
  using (owner_id = (select auth.uid()));

create policy "cards: dono lê" on public.cards
  for select to authenticated
  using (owner_id = (select auth.uid()));

create policy "cards: dono cria na própria prancha" on public.cards
  for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and exists (
      select 1 from public.boards b
      where b.id = board_id and b.owner_id = (select auth.uid())
    )
  );

create policy "cards: dono altera" on public.cards
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (
    owner_id = (select auth.uid())
    and exists (
      select 1 from public.boards b
      where b.id = board_id and b.owner_id = (select auth.uid())
    )
  );

create policy "cards: dono apaga" on public.cards
  for delete to authenticated
  using (owner_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- Storage: imagens e áudios em media/<id do usuário>/<arquivo>
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('media', 'media', false)
on conflict (id) do nothing;

create policy "media: dono lê" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "media: dono envia" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "media: dono substitui" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "media: dono apaga" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- ---------------------------------------------------------------------------
-- Replicação para o PowerSync
-- ---------------------------------------------------------------------------
-- O usuário de replicação (powersync_role) tem senha, então é criado à mão
-- pelo SQL Editor; veja o README.

create publication powersync for table public.boards, public.cards;
