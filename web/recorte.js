// Recorte de fundo e filtro "desenho" das imagens dos cards, feitos no
// próprio aparelho.
//
// Os arquivos (motor ONNX Runtime e o modelo IS-Net, ~57 MB) baixam em
// segundo plano quando a pessoa entra no app e ficam no cache
// 'fala-recorte-v2', de onde o service worker os entrega (também sem
// internet). Só com tudo baixado o app mostra a opção. O recorte roda num
// worker (recorte_worker.js), sem travar a tela.
window.falaRecorte = (() => {
  const CACHE = 'fala-recorte-v2';
  const BASE = new URL('ai/', document.baseURI).href;
  const FILES = [
    'ort.wasm.min.mjs',
    'ort-wasm-simd-threaded.mjs',
    'ort-wasm-simd-threaded.wasm',
    'recorte-isnet-w8-640.onnx',
  ];
  const supported =
    'caches' in window &&
    typeof Worker === 'function' &&
    typeof OffscreenCanvas === 'function' &&
    typeof createImageBitmap === 'function' &&
    typeof WebAssembly === 'object';

  let downloading = null;
  let worker = null;
  let idleTimer = 0;
  let nextId = 0;
  const pending = new Map();

  async function allCached(cache) {
    for (const f of FILES) {
      if (!(await cache.match(BASE + f))) return false;
    }
    return true;
  }

  // Baixa o que faltar. Resolve com true quando tudo está no aparelho.
  function baixar() {
    if (!supported) return Promise.resolve(false);
    downloading ??= (async () => {
      for (const k of await caches.keys()) {
        if (k.startsWith('fala-recorte-') && k !== CACHE) await caches.delete(k);
      }
      const cache = await caches.open(CACHE);
      if (await allCached(cache)) return true;
      if (!navigator.onLine || navigator.connection?.saveData) return false;
      for (const f of FILES) {
        if (await cache.match(BASE + f)) continue;
        const response = await fetch(BASE + f, { cache: 'no-store' });
        if (!response.ok) return false;
        await cache.put(BASE + f, response);
      }
      return allCached(cache);
    })()
      .catch(() => false)
      .finally(() => {
        downloading = null;
      });
    return downloading;
  }

  function getWorker() {
    clearTimeout(idleTimer);
    if (!worker) {
      worker = new Worker(new URL('recorte_worker.js', document.baseURI), {
        type: 'module',
      });
      worker.addEventListener('message', ({ data }) => {
        const p = pending.get(data.id);
        if (!p) return;
        pending.delete(data.id);
        if (data.error) p.reject(new Error(data.error));
        else if (!data.png) p.resolve(null);
        else p.resolve(p.full ? { bytes: new Uint8Array(data.png), type: data.type } : new Uint8Array(data.png));
        scheduleIdle();
      });
      worker.addEventListener('error', (e) => {
        for (const p of pending.values()) p.reject(new Error(e.message || 'worker'));
        pending.clear();
        worker?.terminate();
        worker = null;
      });
    }
    return worker;
  }

  // O modelo ocupa bastante memória: solta o worker depois de um tempo sem uso.
  function scheduleIdle() {
    clearTimeout(idleTimer);
    if (pending.size) return;
    idleTimer = setTimeout(() => {
      worker?.terminate();
      worker = null;
    }, 90_000);
  }

  // Devolve um PNG só com o objeto principal (fundo transparente, cortado
  // em volta dele), ou null se não achou nada.
  function recortar(bytes) {
    const id = ++nextId;
    const copy = bytes.slice().buffer;
    return new Promise((resolve, reject) => {
      pending.set(id, { resolve, reject });
      getWorker().postMessage({ id, base: BASE, bytes: copy }, [copy]);
    });
  }

  // Filtro "desenho" (cores lisas, contorno de caneta, borda de adesivo
  // se não tem fundo). Não precisa de download. Resolve com
  // {bytes, type}: PNG se a imagem tem transparência, senão JPEG.
  function desenhar(bytes, opts) {
    const id = ++nextId;
    const copy = bytes.slice().buffer;
    return new Promise((resolve, reject) => {
      pending.set(id, { resolve, reject, full: true });
      getWorker().postMessage({ id, kind: 'desenho', bytes: copy, opts }, [copy]);
    });
  }

  return { supported, baixar, recortar, desenhar };
})();
