# Regras do projeto

## Nome

O app se chama **Fala pra mim**. "Pranchas" é só o nome do conteúdo (as
pranchas de comunicação) e o identificador técnico antigo do pacote
(`pranchas`, `com.satolg.pranchas`); nunca o nome mostrado ao usuário.

## Card da prancha: critérios fixos

O card é o centro do app. Estas regras não mudam sem decisão explícita do
dono do projeto, mesmo num redesenho:

1. **A imagem é o maior elemento do card e fica em cima.** Por padrão
   preenche o topo inteiro, de ponta a ponta (`BoxFit.cover`); cada card
   pode trocar para imagem inteira (`BoxFit.contain`). O editor sugere o
   tamanho de foto que encaixa na grade da prancha.
2. **A palavra fica embaixo da imagem, em fonte grande**, proporcional à
   altura do card (hoje 22% da altura reservada para ela).
3. **A palavra nunca quebra linha.** Uma linha só (`maxLines: 1`,
   `softWrap: false`); se não couber na largura, a fonte diminui
   (`FittedBox` com `scaleDown`). Nada de reticências.
4. **Por padrão os cards são grandes:** prancha nova abre com grade de
   2 colunas x 2 linhas.

O teste `test/card_criteria_test.dart` verifica os itens 1 a 3. Se ele
falhar, conserte o código, não o teste.

## Interface

- Visual neutro e minimalista: tons de cinza. Tema claro ou escuro; até a
  pessoa escolher, segue o do aparelho. A cor fica com o conteúdo (imagens
  e cores dos cards).
- Ícones de ação são SVG, via `AppIcon` (`lib/core/ui/app_icon.dart`,
  arquivos em `assets/icons`). Não usar `Icons.*` nem emoji.
- Botão de fundo cheio é sempre `FilledIconAction`, que pinta o ícone com a
  cor de contraste do fundo. `IconButton.filled` direto deixa o ícone
  quase invisível.
- Cada prancha tem um símbolo (`assets/symbols`, catálogo em
  `lib/core/ui/board_symbol.dart`). Há símbolos de sobra para não repetir.
- Prancha nova abre no modo de edição; prancha vazia mostra um botão
  grande para o primeiro card.
- Textos da interface em português, curtos e diretos.

## Voz e áudio

- A voz automática nunca usa só o idioma: escolhe uma voz pt-BR de verdade
  (`pickBestVoice`), porque o Safari do iPhone com só `pt-BR` pronuncia
  errado. A pessoa pode trocar a voz e a velocidade em "Voz"; fica salvo
  por aparelho.
- Card pode ter voz gravada (até 10 s). Ela toca no lugar da voz automática
  e sincroniza entre aparelhos pela mesma fila das imagens. Grava em AAC;
  navegador que não grava AAC grava WAV. Nada de Opus/WebM, que não toca
  em todo iPhone.
- Voz neural (Google Cloud Text-to-Speech, `docs/voz-neural.md`): a função `tts` do Supabase gera
  MP3 da fala do card; o app guarda em `tts_audio_id` com `tts_key`
  (`voz|texto`) e refaz quando o texto ou a voz mudam. Ordem ao tocar:
  gravada → neural → aparelho. A chave do Google só existe nos segredos
  do Supabase. A função guarda cada fala no bucket privado `tts-cache`
  (voz + hash do texto) e reaproveita para qualquer pessoa: o Google só é
  chamado para texto novo.

## Rastreio ocular

- Ajustes no ícone de olho da lista de pranchas, salvos por aparelho
  (`lib/features/gaze`): o modo "Rastreio ocular" (com o tempo da
  permanência), espaço entre os cards e trava de edição. Tudo desligado
  por padrão. O nome visível do modo é sempre "Rastreio ocular".
- Com o modo ligado, botões de ícone, ícones da barra e botão flutuante
  crescem (`AppTheme.forGaze`, botões de 64) e os da barra ganham espaço
  entre si (`gazeSpaced`). O botão do tema sai da barra para tudo caber
  num iPhone de 375 de largura.
- No iPhone e no iPad, o Rastreamento Ocular e o AssistiveTouch com
  Permanência viram um toque comum: o card tem que funcionar só com isso.
  Cada card tem rótulo e ação de toque na acessibilidade (o "Ajustar ao
  item" usa); com o modo ou a trava ligados, a árvore de acessibilidade
  fica sempre montada (no navegador ela não existe sem isso).
- A permanência do app só age com ponteiro que passa por cima (mouse,
  rastreador no iPad, Windows). Depois de falar, só fala de novo quando o
  ponteiro sai e volta, e ignora o toque da Permanência do sistema que
  chega em seguida.
- Com a trava, fora da edição, botões da barra só agem segurando
  (`HoldToPress`) e somem os que criam ou apagam. Na edição, tudo normal.

## Web

Em HTML, CSS ou JS de navegador (pasta `web/`), seguir a skill
`modern-web-guidance` antes de escrever código.
