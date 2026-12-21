// Worker do recorte de fundo e do filtro de aquarela (ver recorte.js).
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
  // Nada, ou só um pedacinho (foto sem um objeto principal, como uma pilha
  // de frutas): melhor dizer que não achou.
  if (x1 < 0 || (x1 - x0 + 1) * (y1 - y0 + 1) < w * h * 0.03) return null;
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

// ---------------------------------------------------------------------------
// Filtro "aquarela": deixa a foto com cara de pintura em aquarela, sem
// modelo nenhum. Cores claras e transparentes, pigmento acumulado nas
// bordas das manchas, variação de tinta e textura de papel, contorno
// levemente tremido. Se a imagem não tem fundo, a borda fica irregular,
// como tinta que acabou no papel.

// Tabela de somas (integral) de um canal, para médias de janelas em O(1).
function integral(src, w, h) {
  const W = w + 1;
  const t = new Float64Array(W * (h + 1));
  for (let y = 0; y < h; y++) {
    let row = 0;
    for (let x = 0; x < w; x++) {
      row += src[y * w + x];
      t[(y + 1) * W + x + 1] = t[y * W + x + 1] + row;
    }
  }
  return t;
}

function boxSum(t, w, h, x0, y0, x1, y1) {
  // soma de [x0, x1] x [y0, y1], já limitados à imagem
  const W = w + 1;
  x0 = Math.max(0, x0); y0 = Math.max(0, y0);
  x1 = Math.min(w - 1, x1); y1 = Math.min(h - 1, y1);
  return t[(y1 + 1) * W + x1 + 1] - t[y0 * W + x1 + 1] - t[(y1 + 1) * W + x0] + t[y0 * W + x0];
}

function boxArea(w, h, x0, y0, x1, y1) {
  return (Math.min(w - 1, x1) - Math.max(0, x0) + 1) * (Math.min(h - 1, y1) - Math.max(0, y0) + 1);
}

function blur(src, w, h, r) {
  const t = integral(src, w, h);
  const out = new Float32Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      out[y * w + x] = boxSum(t, w, h, x - r, y - r, x + r, y + r) / boxArea(w, h, x - r, y - r, x + r, y + r);
    }
  }
  return out;
}

// Kuwahara: cada pixel pega a média do quadrante mais uniforme em volta.
// Tira textura e mantém as bordas, como pinceladas chapadas.
function kuwahara(r, g, b, w, h, rad) {
  const lum = new Float32Array(w * h);
  const lum2 = new Float32Array(w * h);
  for (let i = 0; i < w * h; i++) {
    lum[i] = 0.299 * r[i] + 0.587 * g[i] + 0.114 * b[i];
    lum2[i] = lum[i] * lum[i];
  }
  const tr = integral(r, w, h), tg = integral(g, w, h), tb = integral(b, w, h);
  const tl = integral(lum, w, h), tl2 = integral(lum2, w, h);
  const or = new Float32Array(w * h), og = new Float32Array(w * h), ob = new Float32Array(w * h);
  const quads = [[-rad, -rad, 0, 0], [0, -rad, rad, 0], [-rad, 0, 0, rad], [0, 0, rad, rad]];
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      let best = Infinity, bq = 0, ba = 1;
      for (let q = 0; q < 4; q++) {
        const [dx0, dy0, dx1, dy1] = quads[q];
        const a = boxArea(w, h, x + dx0, y + dy0, x + dx1, y + dy1);
        const m = boxSum(tl, w, h, x + dx0, y + dy0, x + dx1, y + dy1) / a;
        const v = boxSum(tl2, w, h, x + dx0, y + dy0, x + dx1, y + dy1) / a - m * m;
        if (v < best) { best = v; bq = q; ba = a; }
      }
      const [dx0, dy0, dx1, dy1] = quads[bq];
      const i = y * w + x;
      or[i] = boxSum(tr, w, h, x + dx0, y + dy0, x + dx1, y + dy1) / ba;
      og[i] = boxSum(tg, w, h, x + dx0, y + dy0, x + dx1, y + dy1) / ba;
      ob[i] = boxSum(tb, w, h, x + dx0, y + dy0, x + dx1, y + dy1) / ba;
    }
  }
  return [or, og, ob];
}

// Ruído suave (value noise com oitavas), de 0 a 1, com semente fixa.
function noise(w, h, cell, octaves, seed) {
  const out = new Float32Array(w * h);
  let amp = 1, total = 0;
  for (let o = 0; o < octaves; o++) {
    const c = Math.max(1, cell / 2 ** o);
    const gw = Math.ceil(w / c) + 2, gh = Math.ceil(h / c) + 2;
    const grid = new Float32Array(gw * gh);
    let st = (seed + o * 7919) >>> 0;
    for (let i = 0; i < grid.length; i++) {
      st = (st * 1664525 + 1013904223) >>> 0;
      grid[i] = st / 4294967296;
    }
    for (let y = 0; y < h; y++) {
      const gy = y / c, y0 = Math.floor(gy);
      let ty = gy - y0; ty = ty * ty * (3 - 2 * ty);
      for (let x = 0; x < w; x++) {
        const gx = x / c, x0 = Math.floor(gx);
        let tx = gx - x0; tx = tx * tx * (3 - 2 * tx);
        const a = grid[y0 * gw + x0], b2 = grid[y0 * gw + x0 + 1];
        const c2 = grid[(y0 + 1) * gw + x0], d = grid[(y0 + 1) * gw + x0 + 1];
        out[y * w + x] += amp * ((a + (b2 - a) * tx) * (1 - ty) + (c2 + (d - c2) * tx) * ty);
      }
    }
    total += amp;
    amp *= 0.5;
  }
  for (let i = 0; i < out.length; i++) out[i] /= total;
  return out;
}

// Amostra bilinear de um canal em (x, y) reais.
function sample(src, w, h, x, y) {
  x = Math.min(w - 1, Math.max(0, x));
  y = Math.min(h - 1, Math.max(0, y));
  const x0 = Math.floor(x), y0 = Math.floor(y);
  const x1 = Math.min(w - 1, x0 + 1), y1 = Math.min(h - 1, y0 + 1);
  const tx = x - x0, ty = y - y0;
  const a = src[y0 * w + x0], b = src[y0 * w + x1], c = src[y1 * w + x0], d = src[y1 * w + x1];
  return (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty;
}

async function watercolor(bytes, opts = {}) {
  const o0 = {
    wobble: 3, light: 0.22, sat: 1.15, levels: 6, soft: 0.28, paperAt: 0.82,
    edge: 0.9, blotch: 0.4, grain: 0.35, rim: 0.7, shrink: 3, floor: 0.22, ...opts,
  };
  const image = await createImageBitmap(new Blob([bytes]));
  const scale = Math.min(1, 900 / Math.max(image.width, image.height));
  const w = Math.max(1, Math.round(image.width * scale));
  const h = Math.max(1, Math.round(image.height * scale));
  const canvas = new OffscreenCanvas(w, h);
  const ctx = canvas.getContext('2d', { willReadFrequently: true });
  ctx.drawImage(image, 0, 0, w, h);
  image.close();
  const px = ctx.getImageData(0, 0, w, h).data;
  const n = w * h;
  let r = new Float32Array(n), g = new Float32Array(n), b = new Float32Array(n);
  let alpha = new Float32Array(n);
  let transparent = 0;
  for (let i = 0; i < n; i++) {
    r[i] = px[i * 4] / 255; g[i] = px[i * 4 + 1] / 255; b[i] = px[i * 4 + 2] / 255;
    alpha[i] = px[i * 4 + 3] / 255;
    if (alpha[i] < 0.5) transparent++;
  }
  const cutout = transparent > n * 0.02;
  const unit = Math.max(w, h) / 900;

  // 1. Contorno tremido: desloca a amostragem com um ruído lento.
  const amp = o0.wobble * unit;
  if (amp > 0) {
    const nx = noise(w, h, 40 * unit, 2, 11), ny = noise(w, h, 40 * unit, 2, 29);
    const R = new Float32Array(n), G = new Float32Array(n), B = new Float32Array(n), A = new Float32Array(n);
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        const i = y * w + x;
        const sx = x + (nx[i] - 0.5) * 2 * amp, sy = y + (ny[i] - 0.5) * 2 * amp;
        R[i] = sample(r, w, h, sx, sy); G[i] = sample(g, w, h, sx, sy);
        B[i] = sample(b, w, h, sx, sy); A[i] = sample(alpha, w, h, sx, sy);
      }
    }
    r = R; g = G; b = B; alpha = A;
  }

  // 2. Abstração: pinta numa tela menor (Kuwahara) e amplia, o que dá
  //    áreas lisas de tinta com transição suave.
  {
    const sw = Math.max(8, Math.round(w / o0.shrink)), sh = Math.max(8, Math.round(h / o0.shrink));
    const small = new OffscreenCanvas(sw, sh);
    const sctx = small.getContext('2d', { willReadFrequently: true });
    const full = new ImageData(w, h);
    for (let i = 0; i < n; i++) {
      full.data[i * 4] = r[i] * 255; full.data[i * 4 + 1] = g[i] * 255;
      full.data[i * 4 + 2] = b[i] * 255; full.data[i * 4 + 3] = 255;
    }
    const tmp = new OffscreenCanvas(w, h);
    tmp.getContext('2d').putImageData(full, 0, 0);
    sctx.drawImage(tmp, 0, 0, sw, sh);
    const sp = sctx.getImageData(0, 0, sw, sh);
    const m = sw * sh;
    let sr = new Float32Array(m), sg = new Float32Array(m), sb = new Float32Array(m);
    for (let i = 0; i < m; i++) { sr[i] = sp.data[i * 4]; sg[i] = sp.data[i * 4 + 1]; sb[i] = sp.data[i * 4 + 2]; }
    [sr, sg, sb] = kuwahara(sr, sg, sb, sw, sh, 2);
    for (let i = 0; i < m; i++) { sp.data[i * 4] = sr[i]; sp.data[i * 4 + 1] = sg[i]; sp.data[i * 4 + 2] = sb[i]; }
    sctx.putImageData(sp, 0, 0);
    const big = new OffscreenCanvas(w, h);
    const bctx = big.getContext('2d', { willReadFrequently: true });
    bctx.imageSmoothingQuality = 'high';
    bctx.drawImage(small, 0, 0, w, h);
    const bp = bctx.getImageData(0, 0, w, h).data;
    for (let i = 0; i < n; i++) { r[i] = bp[i * 4] / 255; g[i] = bp[i * 4 + 1] / 255; b[i] = bp[i * 4 + 2] / 255; }
  }

  // 3. Camadas de tinta: o claro-escuro vira poucos tons, com passagem
  //    curta entre eles; onde a camada muda, o pigmento acumula (borda).
  const lum = new Float32Array(n);
  const wash = new Float32Array(n);
  const L = o0.levels;
  for (let i = 0; i < n; i++) {
    const l = 0.299 * r[i] + 0.587 * g[i] + 0.114 * b[i];
    lum[i] = l;
    const x = l * L, f = x - Math.floor(x);
    let t = (f - (0.5 - o0.soft)) / (2 * o0.soft);
    t = Math.min(1, Math.max(0, t)); t = t * t * (3 - 2 * t);
    wash[i] = Math.min(1, (Math.floor(x) + t) / L);
  }
  const grad = new Float32Array(n);
  for (let y = 1; y < h - 1; y++) {
    for (let x = 1; x < w - 1; x++) {
      const i = y * w + x;
      const gx = wash[i + 1] - wash[i - 1], gy = wash[i + w] - wash[i - w];
      grad[i] = Math.sqrt(gx * gx + gy * gy) * L;
    }
  }
  // A borda escura fica do lado escuro da passagem, um pouco espalhada.
  const edgeMap = blur(grad, w, h, Math.max(1, Math.round(unit)));
  for (let i = 0; i < n; i++) {
    const l = lum[i] || 1e-3;
    // Aquarela quase nunca chega ao preto: as sombras sobem um pouco.
    const q = o0.floor + (1 - o0.floor) * wash[i];
    // Mantém o tom (cor) e troca o claro-escuro pelo da camada.
    let cr = q + (r[i] - l) * o0.sat, cg = q + (g[i] - l) * o0.sat, cb = q + (b[i] - l) * o0.sat;
    // Partes bem claras viram o branco do papel.
    if (l > o0.paperAt) {
      const t = Math.min(1, (l - o0.paperAt) / (1 - o0.paperAt) * 1.5);
      cr += (1 - cr) * t; cg += (1 - cg) * t; cb += (1 - cb) * t;
    }
    r[i] = cr; g[i] = cg; b[i] = cb;
  }

  // 4. Variação de tinta (manchas lentas) e grão do papel.
  const blotch = noise(w, h, 70 * unit, 3, 101);
  const grain = noise(w, h, 2.5 * unit, 2, 202);

  // Borda irregular da figura recortada, com pigmento acumulado nela.
  let rimMap = null;
  if (cutout) {
    const ragged = noise(w, h, 12 * unit, 2, 303);
    const soft2 = blur(alpha, w, h, Math.max(1, Math.round(2 * unit)));
    for (let i = 0; i < n; i++) {
      const v = soft2[i] + (ragged[i] - 0.5) * 0.5;
      alpha[i] = Math.min(1, Math.max(0, (v - 0.35) / 0.3));
    }
    const inner = blur(alpha, w, h, Math.max(2, Math.round(4 * unit)));
    rimMap = new Float32Array(n);
    for (let i = 0; i < n; i++) rimMap[i] = alpha[i] > 0 ? Math.max(0, alpha[i] - inner[i]) * 2 : 0;
  }

  const out = new ImageData(w, h);
  const od = out.data;
  for (let i = 0; i < n; i++) {
    // Densidade do pigmento (modelo de Bousseau): >1 escurece, <1 clareia.
    let d = 1 + o0.edge * Math.min(1, edgeMap[i] * 1.5)
      + o0.blotch * (blotch[i] - 0.5) * 2 * 0.5
      + o0.grain * (grain[i] - 0.5) * 2 * 0.5 * (1.4 - lum[i]);
    if (rimMap) d += o0.rim * Math.min(1, rimMap[i]);
    let cr = r[i], cg = g[i], cb = b[i];
    // Tinta transparente: o papel clareia tudo um pouco.
    cr += (1 - cr) * o0.light; cg += (1 - cg) * o0.light; cb += (1 - cb) * o0.light;
    const k = d - 1;
    cr = cr - (cr - cr * cr) * k; cg = cg - (cg - cg * cg) * k; cb = cb - (cb - cb * cb) * k;
    // Papel por baixo: leve textura também onde é claro.
    const paper = 1 - (grain[i] - 0.5) * 0.04;
    od[i * 4] = Math.min(255, Math.max(0, cr * paper * 255));
    od[i * 4 + 1] = Math.min(255, Math.max(0, cg * paper * 255));
    od[i * 4 + 2] = Math.min(255, Math.max(0, cb * paper * 255));
    od[i * 4 + 3] = cutout ? alpha[i] * 255 : 255;
  }
  const result = new OffscreenCanvas(w, h);
  result.getContext('2d').putImageData(out, 0, 0);
  const blob = await result.convertToBlob(
    cutout ? { type: 'image/png' } : { type: 'image/jpeg', quality: 0.9 },
  );
  return { bytes: await blob.arrayBuffer(), type: blob.type };
}

self.addEventListener('message', async ({ data }) => {
  try {
    if (data.kind === 'desenho') {
      const { bytes, type } = await watercolor(data.bytes, data.opts);
      self.postMessage({ id: data.id, png: bytes, type }, [bytes]);
      return;
    }
    const png = await cut(data.base, data.bytes);
    self.postMessage({ id: data.id, png, type: 'image/png' }, png ? [png] : []);
  } catch (e) {
    self.postMessage({ id: data.id, error: String(e?.message || e) });
  }
});
