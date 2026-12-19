# Voz neural (Google Cloud Text-to-Speech)

O app gera a fala de cada card com uma voz neural do Google em português do
Brasil. O áudio é gerado uma vez por card, guardado como um arquivo do card e
sincronizado como as imagens, então depois disso funciona offline. Sem
internet na primeira vez, o card usa a voz do aparelho até conseguir gerar.

A chave do Google fica só no servidor (Supabase Edge Function), nunca no app.

## Custo

O Google tem uma cota grátis mensal de Text-to-Speech que vale para qualquer
conta com faturamento ativo (não é a avaliação de 90 dias). Palavras de
card são curtas e cada texto é gerado uma vez só para todo mundo (cache
abaixo), então o uso normal fica longe da cota. Confira os valores atuais em
<https://cloud.google.com/text-to-speech/pricing>.

## Passo a passo

### 1. Projeto e API

1. Abra <https://console.cloud.google.com/projectcreate> e crie um projeto
   `falapramim` (ou use um projeto que já tenha).
2. Com o projeto selecionado no topo da tela, abra
   <https://console.cloud.google.com/apis/library/texttospeech.googleapis.com>
   e toque em **Ativar**.
3. Se pedir faturamento, vincule a conta de faturamento que você já tem.

### 2. Chave da API

1. Abra <https://console.cloud.google.com/apis/credentials>.
2. **Criar credenciais → Chave de API**.
3. Na chave criada, toque em **Editar chave** (ou no nome dela):
   - **Restrições de API → Restringir chave** → marque só
     **Cloud Text-to-Speech API**.
   - **Restrições de aplicativo**: deixe **Nenhuma** (quem usa a chave é o
     servidor do Supabase, não o navegador).
   - **Salvar**.
4. Copie a chave (**Mostrar chave** → copiar).

### 3. Colocar a chave no Supabase

1. Abra
   <https://supabase.com/dashboard/project/kiwcygtxasxifxtkfscr/functions/secrets>
   (**Edge Functions → Secrets**).
2. **Add new secret**: nome `GOOGLE_TTS_KEY`, valor: a chave copiada.
3. **Save**.

Não mande a chave em chat nem cole em outro lugar.

### 4. Opcional: alerta de gasto

<https://console.cloud.google.com/billing/budgets> → **Criar orçamento** de
US$ 1 por mês com alerta por e-mail.

## Como o app usa

- Função `tts` no Supabase (`supabase/functions/tts`): recebe o texto e a
  voz, confere que quem chamou está logado, pede o MP3 ao Google e devolve.
- Cache compartilhado: cada fala gerada fica no bucket privado `tts-cache`
  do Supabase (`<voz>/<sha256 do texto>.mp3`). Mesmo texto com a mesma voz,
  de qualquer pessoa, sai do cache sem chamar o Google; só textos novos
  gastam a cota. A resposta traz `X-Cache: hit` ou `miss`.
- Ao salvar um card sem voz gravada, o app gera a fala e guarda como
  `tts_audio_id`, junto com a voz e o texto usados (`tts_key`). Se a
  palavra, a fala ou a voz mudarem, gera de novo.
- Ordem ao tocar o card: voz gravada → voz neural → voz do aparelho.
