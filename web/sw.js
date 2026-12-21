// Service worker do PWA: guarda os arquivos do app para abrir offline.
// Os dados (pranchas e cards) ficam no SQLite do PowerSync, não aqui.
//
// - Arquivos do próprio site: rede primeiro, conferindo com o servidor;
//   a cópia salva só entra sem internet.
// - Supabase, PowerSync e outros domínios passam direto.

const CACHE = 'pranchas-shell-v9';

const CORE = [
  './',
  'index.html',
  'manifest.json',
  'favicon.png',
  'flutter.js',
  'flutter_bootstrap.js',
  'main.dart.js',
  'powersync_db.worker.js',
  'sqlite3.wasm',
  'recorte.js',
  'recorte_worker.js',
  'canvaskit/canvaskit.js',
  'canvaskit/canvaskit.wasm',
  'canvaskit/chromium/canvaskit.js',
  'canvaskit/chromium/canvaskit.wasm',
  'assets/AssetManifest.bin.json',
  'assets/FontManifest.json',
  'assets/fonts/MaterialIcons-Regular.otf',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
  'icons/logo.svg',
  'icons/fundo.svg',
  'assets/assets/fonts/Fraunces-SemiBold.ttf',
  'assets/assets/fonts/Literata-Regular.ttf',
  'assets/assets/fonts/Literata-Medium.ttf',
  'assets/assets/fonts/Literata-Bold.ttf',
  'assets/assets/fonts/Literata-Italic.ttf',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) =>
      Promise.all(CORE.map((url) => cache.add(url).catch(() => undefined))),
    ),
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        // 'fala-midia' (imagens e áudios dos cards) e 'fala-recorte-*'
        // (modelo do recorte de fundo) não são do app: ficam.
        keys
          .filter((k) => k !== CACHE && !k.startsWith('fala-'))
          .map((k) => caches.delete(k)),
      );
      await self.clients.claim();
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;

  const url = new URL(request.url);
  // Motor do Rive (balãozinho), baixado do CDN na versão fixa do pacote:
  // guardado na primeira vez, para o balão aparecer também sem internet.
  if (url.hostname === 'cdn.jsdelivr.net' && url.pathname.includes('rive')) {
    event.respondWith(
      (async () => {
        const cache = await caches.open(CACHE);
        const cached = await cache.match(request);
        if (cached) return cached;
        const response = await fetch(request);
        if (response.ok) cache.put(request, response.clone());
        return response;
      })(),
    );
    return;
  }
  if (url.origin !== self.location.origin) return;
  // Motor e modelo do recorte de fundo (ai/): o recorte.js baixa para o
  // cache 'fala-recorte-v2' e daqui saem dele, sem guardar outra cópia de
  // ~57 MB no cache do app.
  if (url.pathname.includes('/ai/')) {
    event.respondWith(
      (async () => {
        const cache = await caches.open('fala-recorte-v2');
        return (await cache.match(request.url)) ?? fetch(request);
      })(),
    );
    return;
  }

  // Rede primeiro, sempre conferindo com o servidor (sem o cache do
  // navegador): uma versão nova aparece já na próxima abertura. Sem
  // internet, usa a cópia salva.
  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE);
      const key = request.mode === 'navigate' ? 'index.html' : request;
      try {
        const response = await fetch(request.url, {
          cache: 'no-cache',
          credentials: 'same-origin',
        });
        if (response.ok) cache.put(key, response.clone());
        return response;
      } catch (error) {
        const cached = await cache.match(key);
        if (cached) return cached;
        throw error;
      }
    })(),
  );
});
