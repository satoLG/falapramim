// Worker do recorte de fundo (ver recorte.js).
// Entrada do IS-Net. Treinado a 1024; a 640 o recorte fica quase igual e
// sai umas 2,6x mais rápido (o navegador usa um núcleo só).
const SIZE = 640;

let ort = null;
let sessionPromise = null;

async function loadSession(base) {
  // Os arquivos já estão no cache 'fala-recorte-v2'; o service worker
  // entrega de lá, então isto funciona sem internet.
  ort = await import(base + 'ort.wasm.min.mjs');
  ort.env.wasm.numThreads = 1;
  ort.env.wasm.proxy = false;
  ort.env.wasm.wasmPaths = base;
  return ort.InferenceSession.create(base + 'recorte-isnet-w8-640.onnx', {
    executionProviders: ['wasm'],
    graphOptimizationLevel: 'all',
  });
}

async function cut(base, bytes) {
  sessionPromise ??= loadSession(base);
  let session;
  try {
    session = await sessionPromise;
  } catch (e) {
    sessionPromise = null;
    throw e;
  }
  const image = await createImageBitmap(new Blob([bytes]));

  // Entrada: SIZE x SIZE, RGB em [-0.5, 0.5], canais separados.
  const input = new OffscreenCanvas(SIZE, SIZE);
  const ictx = input.getContext('2d', { willReadFrequently: true });
  ictx.drawImage(image, 0, 0, SIZE, SIZE);
  const px = ictx.getImageData(0, 0, SIZE, SIZE).data;
  const n = SIZE * SIZE;
  const data = new Float32Array(3 * n);
  for (let i = 0; i < n; i++) {
    data[i] = px[i * 4] / 255 - 0.5;
    data[n + i] = px[i * 4 + 1] / 255 - 0.5;
    data[2 * n + i] = px[i * 4 + 2] / 255 - 0.5;
  }
  const outputs = await session.run({
    [session.inputNames[0]]: new ort.Tensor('float32', data, [1, 3, SIZE, SIZE]),
  });
  const out = outputs[session.outputNames[0]].data;

  // Máscara normalizada no canal alfa.
  let lo = Infinity;
  let hi = -Infinity;
  for (let i = 0; i < n; i++) {
    if (out[i] < lo) lo = out[i];
    if (out[i] > hi) hi = out[i];
  }
  const range = hi - lo || 1;
  const mask = new ImageData(SIZE, SIZE);
  for (let i = 0; i < n; i++) {
    mask.data[i * 4 + 3] = ((out[i] - lo) / range) * 255;
  }
  const maskCanvas = new OffscreenCanvas(SIZE, SIZE);
  maskCanvas.getContext('2d').putImageData(mask, 0, 0);

  // Imagem no tamanho original (até 1024 no lado maior), só onde a máscara deixa.
  const scale = Math.min(1, 1024 / Math.max(image.width, image.height));
  const w = Math.round(image.width * scale);
  const h = Math.round(image.height * scale);
  const full = new OffscreenCanvas(w, h);
  const fctx = full.getContext('2d', { willReadFrequently: true });
  fctx.drawImage(maskCanvas, 0, 0, w, h);
  fctx.globalCompositeOperation = 'source-in';
  fctx.drawImage(image, 0, 0, w, h);
  image.close();

  // Corta em volta do objeto, com uma folga.
  const alpha = fctx.getImageData(0, 0, w, h).data;
  let x0 = w, y0 = h, x1 = -1, y1 = -1;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      if (alpha[(y * w + x) * 4 + 3] > 40) {
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
    }
  }
  if (x1 < 0 || (x1 - x0) * (y1 - y0) < 64) return null;
  const pad = Math.round(0.04 * Math.max(x1 - x0, y1 - y0));
  x0 = Math.max(0, x0 - pad);
  y0 = Math.max(0, y0 - pad);
  x1 = Math.min(w - 1, x1 + pad);
  y1 = Math.min(h - 1, y1 + pad);
  const cw = x1 - x0 + 1;
  const ch = y1 - y0 + 1;
  const crop = new OffscreenCanvas(cw, ch);
  crop.getContext('2d').drawImage(full, x0, y0, cw, ch, 0, 0, cw, ch);
  const png = await crop.convertToBlob({ type: 'image/png' });
  return png.arrayBuffer();
}

self.addEventListener('message', async ({ data }) => {
  try {
    const png = await cut(data.base, data.bytes);
    self.postMessage({ id: data.id, png }, png ? [png] : []);
  } catch (e) {
    self.postMessage({ id: data.id, error: String(e?.message || e) });
  }
});
