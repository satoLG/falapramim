// Recorte de fundo e filtro "aquarela" das imagens dos cards, feitos no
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
      const w = (worker = new Worker(new URL('recorte_worker.js', document.baseURI), {
        type: 'module',
      }));
      w.addEventListener('message', ({ data }) => {
        const p = pending.get(data.id);
        if (!p) return;
        pending.delete(data.id);
        clearTimeout(p.timer);
        if (data.error) p.reject(new Error(data.error));
        else if (p.raw) p.resolve(data);
        else if (!data.png) p.resolve(null);
        else p.resolve(p.full ? { bytes: new Uint8Array(data.png), type: data.type } : new Uint8Array(data.png));
        scheduleIdle();
      });
      w.addEventListener('error', (e) => {
        e.preventDefault();
        fail(w, e.message || 'worker');
      });
      w.addEventListener('messageerror', () => fail(w, 'worker'));
    }
    return worker;
  }

  // Rejeita o que esperava por este worker e solta ele.
  function fail(w, message) {
    for (const [id, p] of pending) {
      if (p.worker !== w) continue;
      clearTimeout(p.timer);
      pending.delete(id);
      p.reject(new Error(message));
    }
    w.terminate();
    if (worker === w) worker = null;
  }

  function pedir(message, transfer, full = false, raw = false) {
    const id = ++nextId;
    const w = getWorker();
    return new Promise((resolve, reject) => {
      // No iPhone, um worker sem memória pode morrer sem avisar: não deixa
      // a tela esperando para sempre.
      const timer = setTimeout(() => fail(w, 'memoria: sem resposta'), 120_000);
      pending.set(id, { resolve, reject, full, raw, worker: w, timer });
      w.postMessage({ id, ...message }, transfer);
    });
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

  const isMemory = (e) => /memoria|memory|allocat|grow|range ?error|out of bounds|aborted/i.test(String(e?.message || e));

  // Jeitos de rodar o modelo, na ordem em que são tentados quando ele
  // devolve um resultado sem sentido (tudo igual ou NaN): o normal, sem
  // otimizar o grafo, e pela placa de vídeo (WebGPU), onde existe.
  const JEITOS = [
    { ep: 'wasm', opt: 'all' },
    { ep: 'wasm', opt: 'disabled' },
    ...('gpu' in navigator ? [{ ep: 'webgpu', opt: 'all' }] : []),
  ];

  const errorKind = (e) => {
    const m = String(e?.message || e);
    if (isMemory(m)) return 'memoria';
    for (const k of ['resultado', 'fraco', 'webgpu', 'modelo']) if (m.startsWith(k)) return k;
    return 'outro';
  };

  // O jeito que funcionou fica para os próximos recortes desta abertura.
  let jeito = 0;

  // Devolve um PNG só com o objeto principal (fundo transparente, cortado
  // justo em volta dele), ou null se não achou nada. Se der erro, tenta de
  // novo num worker novo (memória limpa): com entrada menor se faltou
  // memória, de outro jeito se o modelo devolveu bobagem, ou depois de
  // baixar o modelo outra vez se ele não abriu.
  async function recortar(bytes) {
    let size = 640;
    let error = null;
    let redownloaded = false;
    let others = 0;
    let weak = false;
    for (let attempt = 0; attempt < 6; attempt++) {
      const copy = bytes.slice().buffer;
      try {
        const png = await pedir({ base: BASE, bytes: copy, size, cfg: JEITOS[jeito] }, [copy]);
        return png;
      } catch (e) {
        error = e;
        console.warn('[recorte]', size, JEITOS[jeito], e);
        if (worker) fail(worker, 'reinicio');
        const kind = errorKind(e);
        if (kind === 'memoria') {
          if (size === 448) break;
          size = 448;
        } else if (kind === 'resultado' || kind === 'fraco' || kind === 'webgpu') {
          if (kind === 'fraco') weak = true;
          if (jeito + 1 >= JEITOS.length) break;
          jeito++;
        } else if (kind === 'modelo') {
          if (redownloaded) break;
          redownloaded = true;
          await caches.delete(CACHE);
          if (!(await baixar())) break;
        } else if (++others > 1) {
          break;
        }
      }
    }
    jeito = 0;
    // Todos os jeitos rodaram e nenhum viu um objeto com clareza: a foto
    // não tem um objeto principal.
    if (weak && errorKind(error) !== 'memoria') return null;
    const message = String(error?.message || error);
    throw new Error(isMemory(error) && !message.startsWith('memoria') ? 'memoria: ' + message : message);
  }

  // Página de teste (recorte-teste.html): roda o modelo de um jeito dado,
  // num worker só para isso, e devolve o que entrou e saiu.
  async function diagnosticar(bytes, size, cfg) {
    if (worker) fail(worker, 'reinicio');
    const copy = bytes.slice().buffer;
    try {
      return await pedir({ kind: 'diag', base: BASE, bytes: copy, size, cfg }, [copy], false, true);
    } finally {
      if (worker) fail(worker, 'reinicio');
    }
  }

  // Filtro "aquarela" (tinta clara em camadas, bordas de pigmento, papel).
  // Não precisa de download. Resolve com {bytes, type}: PNG se a imagem
  // tem transparência, senão JPEG.
  function desenhar(bytes, opts) {
    const copy = bytes.slice().buffer;
    return pedir({ kind: 'desenho', bytes: copy, opts }, [copy], true);
  }

  return { supported, baixar, recortar, desenhar, diagnosticar, JEITOS, CACHE, BASE, FILES };
})();
