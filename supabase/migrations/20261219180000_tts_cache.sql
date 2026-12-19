-- Cache das falas da voz neural, compartilhado entre todos: mesma voz +
-- mesmo texto = mesmo arquivo. Privado; só a função tts (service role) lê
-- e grava.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('tts-cache', 'tts-cache', false, 1048576, array['audio/mpeg'])
on conflict (id) do nothing;
