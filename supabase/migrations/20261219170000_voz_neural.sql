-- Fala do card gerada por voz neural (Azure): o arquivo e o que foi usado
-- para gerá-lo ("voz|texto"). Se a palavra, a fala ou a voz mudarem, o app
-- gera de novo.
alter table public.cards
  add column tts_audio_id text,
  add column tts_key text;
