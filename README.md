# falapramim

App para comunicação alternativa em pranchas customizáveis com imagens, texto e voz.
Tocar num card fala a palavra. Roda em iOS, Android e web (PWA), funciona
offline e sincroniza entre aparelhos da mesma conta.

## Como está montado

| Parte | Escolha |
|---|---|
| App | Flutter 3.50 (Dart 3.14), um código para os três |
| Login | Supabase Auth com Google: login nativo (`google_sign_in` 7) + `signInWithIdToken` no celular, redirecionamento OAuth no web |
| Fonte da verdade | Postgres do Supabase, com RLS por usuário |
| Offline e sincronização | PowerSync: SQLite local no app e no navegador, fila de envio offline, Sync Streams no servidor |
| Imagens e áudios | Supabase Storage (`media/<usuário>/...`) com cópia local pela fila de anexos do PowerSync |
| Conflitos | Última edição vence por linha: o app grava `updated_at` na hora da edição e um gatilho no Postgres ignora escritas mais antigas |
| Exclusão | Lógica (`deleted_at`), para que um aparelho offline não traga de volta o que foi apagado |
| Voz | `flutter_tts` (voz do sistema, offline). A interface `TtsEngine` deixa espaço para Piper via `sherpa_onnx` ou áudio gerado no servidor |

```
lib/
  core/        configuração, banco local, rotas, tema, providers
  features/
    auth/      login (Supabase + Google) e modo local
    boards/    pranchas e cards: modelos, repositório, telas
    media/     imagens e áudios (fila de anexos + Storage)
    speech/    voz
    sync/      conexão do PowerSync com o Supabase
supabase/migrations/   tabelas, RLS, gatilho de última edição, Storage
powersync/sync-config.yaml   Sync Streams
web/sw.js              cache offline do PWA
```

## Card da prancha

Cada prancha tem uma grade de colunas x linhas (1 a 6 cada; prancha nova
abre com 2 x 2). A grade define o tamanho dos cards: a tela é dividida em
células e cada card ocupa uma. Com menos cards do que células, o
alinhamento horizontal e vertical da prancha diz onde eles ficam; com mais,
a prancha rola. Tudo isso fica no botão de grade, no modo de edição.

O card tem regras que não mudam: imagem grande em cima (por padrão
preenchendo o topo todo; o editor sugere o tamanho de foto ideal para a
grade), palavra embaixo em fonte grande e numa linha só (a fonte encolhe, a
palavra não quebra).
Os critérios completos estão em [CLAUDE.md](CLAUDE.md) e
`test/card_criteria_test.dart` cobre cada um.

## Rodar sem backend

```bash
flutter pub get
flutter run
```

Sem `env.json` o app abre direto nas pranchas, sem login nem sincronização,
num banco separado (`pranchas-local.db`). Serve para mexer na interface.

## Configurar o backend

Copie `env.example.json` para `env.json` (já está no `.gitignore`) e rode com:

```bash
flutter run --dart-define-from-file=env.json
```

### 1. Supabase

1. Crie um projeto e aplique a migração:
   `supabase link --project-ref <ref>` e `supabase db push`, ou cole
   `supabase/migrations/20261218000000_pranchas.sql` no SQL Editor.
2. Crie o usuário que o PowerSync usa para ler a replicação (troque a senha):
   ```sql
   create role powersync_role with replication bypassrls login password 'SENHA_FORTE';
   grant select on all tables in schema public to powersync_role;
   alter default privileges in schema public grant select on tables to powersync_role;
   ```
3. Em Project Settings > API, copie a URL e a chave publicável
   (`sb_publishable_...`) para `SUPABASE_URL` e `SUPABASE_PUBLISHABLE_KEY`.
4. Em Authentication > URL Configuration, adicione a URL do web
   (ex.: `http://localhost:3000` em desenvolvimento) às Redirect URLs.

### 2. Google

No Google Cloud (Google Auth Platform > Clients), crie três clientes OAuth:

- **Web**: vai em `GOOGLE_WEB_CLIENT_ID` e, com o secret, em
  Supabase > Authentication > Providers > Google. Adicione
  `https://<ref>.supabase.co/auth/v1/callback` como URI de redirecionamento.
- **iOS** (bundle `com.satolg.pranchas`): vai em `GOOGLE_IOS_CLIENT_ID`.
  Em `ios/Runner/Info.plist`, adicione em `CFBundleURLTypes` o
  `REVERSED_CLIENT_ID` desse cliente.
- **Android** (pacote `com.satolg.pranchas` + SHA-1 da chave de assinatura;
  `cd android && ./gradlew signingReport` mostra o de debug).

No provedor Google do Supabase, ponha os IDs Web, iOS e Android em
Client IDs (Web primeiro, separados por vírgula) e ligue **Skip nonce check**,
que o login nativo do iOS precisa.

### 3. PowerSync

1. Crie uma instância no PowerSync Cloud e conecte ao Postgres do Supabase
   usando o `powersync_role`.
2. Em Client Auth, marque **Use Supabase Auth** (com as chaves JWT novas do
   Supabase, deixe o secret vazio).
3. Publique `powersync/sync-config.yaml` (pelo painel ou `powersync deploy sync-config`).
4. Copie a URL da instância para `POWERSYNC_URL`.

## Web / PWA

```bash
dart run powersync:setup_web     # já rodado; repita ao atualizar o powersync
flutter build web --release --dart-define-from-file=env.json
```

- `web/powersync_db.worker.js` e `web/sqlite3.wasm` são o SQLite do PowerSync
  no navegador.
- O service worker do Flutter foi descontinuado (hoje ele só se desregistra),
  então `web/flutter_bootstrap.js` registra `web/sw.js`, que guarda os
  arquivos do app para abrir offline. O CanvasKit é servido pelo próprio site.
- No web as imagens ficam em memória enquanto a aba está aberta: o PowerSync
  ainda não traz armazenamento de arquivos para o navegador.

## Testes

```bash
flutter analyze
flutter test
```

`test/repository_test.dart` usa o SQLite real do PowerSync (sem servidor).
A migração foi testada num Postgres 16 local, com RLS, Storage e a regra de
última edição.

## Próximos passos

- Gravar áudio no card e tocar (`RecordedAudioPlayer`, com um pacote de player).
- Voz Piper no aparelho com `sherpa_onnx` (nova `TtsEngine`).
- Armazenamento de arquivos no navegador (OPFS ou IndexedDB) para imagens offline no web.
- Reordenar cards arrastando.
