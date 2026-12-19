# Voz neural da Azure

O app gera a fala de cada card com uma voz neural da Microsoft Azure
(Francisca, Thalita ou Antonio, em português do Brasil). O áudio é gerado
uma vez por card, guardado como um arquivo do card e sincronizado como as
imagens, então depois disso funciona offline. Sem internet na primeira vez,
o card usa a voz do aparelho até conseguir gerar.

A chave da Azure fica só no servidor (Supabase Edge Function), nunca no app.

## Custo

Plano grátis (F0): 500 mil caracteres por mês de voz neural. Uma palavra de
card tem uns 10 caracteres, e cada uma é gerada uma vez só, então o uso
normal fica bem longe do limite. No F0 a Azure não cobra: passou do limite,
ela recusa até o mês virar (o card fica com a voz do aparelho).

## Passo a passo

### 1. Conta Azure

1. Abra <https://azure.microsoft.com/pt-br/free/> e toque em
   **Comece gratuitamente** (ou entre com uma conta Microsoft que já tenha).
2. A Azure pede telefone e cartão de crédito para confirmar a identidade.
   Com o plano F0 nada é cobrado.

### 2. Recurso de Fala

1. Abra
   <https://portal.azure.com/#create/Microsoft.CognitiveServicesSpeechServices>
   (é a tela **Criar Fala** / *Speech service*).
2. Preencha:
   - **Assinatura**: a sua (ex.: "Avaliação gratuita" ou "Azure subscription 1").
   - **Grupo de recursos**: **Criar novo** → `falapramim`.
   - **Região**: **Brazil South**.
   - **Nome**: `falapramim-voz` (se disser que já existe, acrescente um
     número, ex. `falapramim-voz-1`).
   - **Tipo de preço**: **Free F0**.
3. Toque em **Examinar + criar** e depois em **Criar**.
4. Quando terminar ("A implantação foi concluída"), toque em
   **Ir para o recurso**.

### 3. Copiar chave e região

1. No menu do recurso, abra **Chaves e Ponto de Extremidade**
   (*Keys and Endpoint*; no celular fica no menu ☰ à esquerda, em
   **Gerenciamento de Recursos**).
2. Copie a **CHAVE 1** (ícone de copiar ao lado dela).
3. Confira a **Localização/Região**: deve ser `brazilsouth`.

### 4. Colocar a chave no Supabase

1. Abra
   <https://supabase.com/dashboard/project/kiwcygtxasxifxtkfscr/functions/secrets>
   (**Edge Functions → Secrets**).
2. Adicione dois segredos (**Add new secret**):
   - Nome `AZURE_SPEECH_KEY`, valor: a CHAVE 1 que você copiou.
   - Nome `AZURE_SPEECH_REGION`, valor: `brazilsouth`.
3. Salve (**Save**).

Pronto. Não mande a chave em chat nem cole em outro lugar: ela só precisa
existir nesses segredos.

### 5. Opcional: alerta de gasto

Para ter certeza de que nada é cobrado:
<https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/budgets>
→ **Adicionar** → orçamento mensal de US$ 1 com alerta por e-mail.

## Como o app usa

- Função `tts` no Supabase (`supabase/functions/tts`): recebe o texto e a
  voz, confere que quem chamou está logado, pede o áudio à Azure (MP3) e
  devolve.
- Ao salvar um card sem voz gravada, o app gera o áudio da fala do card e
  guarda como `tts_audio_id`, junto com o texto e a voz usados. Se a
  palavra, a fala ou a voz mudarem, gera de novo.
- Ordem ao tocar o card: voz gravada → voz neural → voz do aparelho.
- Cache compartilhado: cada fala gerada fica no bucket privado `tts-cache`
  do Supabase (`<voz>/<sha256 do texto>.mp3`). Mesmo texto com a mesma voz,
  de qualquer pessoa, sai do cache sem chamar a Azure; só palavras novas
  gastam a cota. A resposta traz `X-Cache: hit` ou `miss`.
