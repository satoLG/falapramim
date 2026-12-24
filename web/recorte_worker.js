// Worker do recorte de fundo e do filtro de aquarela (ver recorte.js).
// Entrada do IS-Net. Treinado a 1024; a 640 o recorte fica quase igual e
// sai umas 2,6x mais rápido (o navegador usa um núcleo só). Se faltar
// memória, recorte.js pede de novo com uma entrada menor.
//
// Cada pedido de recorte traz o jeito de rodar o modelo (`cfg`): motor
// 'wasm' (padrão) ou 'webgpu', e o nível de otimização do grafo. Um worker
// roda sempre do mesmo jeito; recorte.js abre outro worker para trocar.
const SIZE = 640;

let ort = null;
let sessionPromise = null;

async function loadSession(base, cfg) {
  // Os arquivos já estão no cache 'fala-recorte-v2'; o service worker
  // entrega de lá, então isto funciona sem internet. Os do WebGPU só
  // baixam quando usados.
  const gpu = cfg.ep === 'webgpu';
  try {
    ort = await import(base + (gpu ? 'ort.webgpu.min.mjs' : 'ort.wasm.min.mjs'));
    ort.env.wasm.numThreads = 1;
    ort.env.wasm.proxy = false;
    ort.env.wasm.wasmPaths = base;
    return await ort.InferenceSession.create(base + 'recorte-isnet-w8-640.onnx', {
      executionProviders: [gpu ? 'webgpu' : 'wasm'],
      graphOptimizationLevel: cfg.opt || 'all',
      // Sem reserva de memória para as próximas rodadas: no iPhone o
      // worker divide a memória com a aba inteira.
      enableCpuMemArena: false,
      enableMemPattern: false,
    });
  } catch (e) {
    // Motor ou modelo que não abre (arquivo estragado no cache, WebGPU
    // indisponível): recorte.js decide se baixa de novo ou troca o jeito.
    throw new Error((gpu ? 'webgpu: ' : 'modelo: ') + (e?.message || e));
  }
}

// Mínimo, máximo, média e quantos NaN de uma lista de números.
function stats(values, step = 1) {
  let min = Infinity, max = -Infinity, sum = 0, count = 0, nan = 0;
  for (let i = 0; i < values.length; i += step) {
    const v = values[i];
    if (Number.isNaN(v)) { nan++; continue; }
    if (v < min) min = v;
    if (v > max) max = v;
    sum += v;
    count++;
  }
  return { min, max, mean: count ? sum / count : NaN, nan };
}

// Partes ligadas da máscara (acima de metade), da maior para a menor.
// Cada parte: área e caixa em volta, em pixels da máscara.
function blobs(mask, size) {
  const n = size * size;
  const seen = new Uint8Array(n);
  const stack = new Int32Array(n);
  const found = [];
  for (let start = 0; start < n; start++) {
    if (seen[start] || mask[start] < 0.5) continue;
    let top = 0, area = 0;
    let x0 = size, y0 = size, x1 = -1, y1 = -1;
    stack[top++] = start;
    seen[start] = 1;
    while (top) {
      const i = stack[--top];
      const x = i % size, y = (i - x) / size;
      area++;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
      if (x > 0 && !seen[i - 1] && mask[i - 1] >= 0.5) { seen[i - 1] = 1; stack[top++] = i - 1; }
      if (x < size - 1 && !seen[i + 1] && mask[i + 1] >= 0.5) { seen[i + 1] = 1; stack[top++] = i + 1; }
      if (y > 0 && !seen[i - size] && mask[i - size] >= 0.5) { seen[i - size] = 1; stack[top++] = i - size; }
      if (y < size - 1 && !seen[i + size] && mask[i + size] >= 0.5) { seen[i + size] = 1; stack[top++] = i + size; }
    }
    found.push({ area, x0, y0, x1, y1 });
  }
  return found.sort((a, b) => b.area - a.area);
}

// Caixa do objeto principal na máscara, ou null se não há um. Junta a
// maior parte com as que têm pelo menos 15% do tamanho dela (a mão
// segurando um brinquedo, um pé separado do corpo) e ignora pontinhos.
function mainBox(mask, size) {
  const parts = blobs(mask, size);
  // Nada, ou só um pedacinho (foto sem um objeto principal, como uma pilha
  // de frutas): melhor dizer que não achou.
  if (!parts.length || parts[0].area < size * size * 0.01) return null;
  const min = parts[0].area * 0.15;
  let x0 = size, y0 = size, x1 = -1, y1 = -1;
  for (const p of parts) {
    if (p.area < min) break;
    x0 = Math.min(x0, p.x0); y0 = Math.min(y0, p.y0);
    x1 = Math.max(x1, p.x1); y1 = Math.max(y1, p.y1);
  }
  return { x0, y0, x1, y1 };
}

async function cut(base, bytes, size = SIZE, cfg = {}, diag = false) {
  sessionPromise ??= loadSession(base, cfg);
  let session;
  try {
    session = await sessionPromise;
  } catch (e) {
    sessionPromise = null;
    throw e;
  }
  const image = await createImageBitmap(new Blob([bytes]));
  try {
    return await cutImage(session, image, size, diag);
  } finally {
    image.close();
  }
}

async function cutImage(session, image, size, diag) {
  const started = performance.now();
  // Entrada: size x size, RGB em [-0.5, 0.5], canais separados.
  const input = new OffscreenCanvas(size, size);
  const ictx = input.getContext('2d', { willReadFrequently: true });
  ictx.drawImage(image, 0, 0, size, size);
  const px = ictx.getImageData(0, 0, size, size).data;
  const n = size * size;
  const data = new Float32Array(3 * n);
  for (let i = 0; i < n; i++) {
    data[i] = px[i * 4] / 255 - 0.5;
    data[n + i] = px[i * 4 + 1] / 255 - 0.5;
    data[2 * n + i] = px[i * 4 + 2] / 255 - 0.5;
  }
  const outputs = await session.run(
    { [session.inputNames[0]]: new ort.Tensor('float32', data, [1, 3, size, size]) },
    [session.outputNames[0]],
  );
  const out = await outputs[session.outputNames[0]].getData();

  // O que entrou e o que saiu, para saber se o modelo rodou direito.
  const info = {
    image: [image.width, image.height],
    input: stats(data, 7),
    alpha: stats(px.subarray(3), 4 * 7),
    output: stats(out),
    ms: Math.round(performance.now() - started),
  };
  // Saída sem variação ou com NaN não é "foto sem objeto": é o modelo que
  // não rodou direito neste aparelho. Saída fraca em toda a foto (nenhum
  // ponto acima de metade) pode ser as duas coisas. Nos dois casos
  // recorte.js tenta de outro jeito antes de dizer que não achou.
  const o = info.output;
  const detail = () =>
    ' min ' + o.min.toFixed(4) + ' max ' + o.max.toFixed(4) +
    ' nan ' + o.nan + ' entrada ' + info.input.mean.toFixed(3);
  if (!diag && (o.nan > 0 || !(o.max - o.min > 0.01))) throw new Error('resultado:' + detail());
  if (!diag && o.max < 0.5) throw new Error('fraco:' + detail());

  // Máscara normalizada de 0 a 1.
  const lo = o.min;
  const range = o.max - o.min || 1;
  const m = new Float32Array(n);
  for (let i = 0; i < n; i++) m[i] = (out[i] - lo) / range;

  const box = mainBox(m, size);
  info.found = !!box;
  if (!box) return { png: null, info, mask: diag ? await maskPng(m, size) : null };

  // Alfa da máscara, sem o véu fraco que o modelo deixa no fundo.
  const mask = new ImageData(size, size);
  for (let i = 0; i < n; i++) {
    mask.data[i * 4 + 3] = Math.min(1, Math.max(0, (m[i] - 0.08) / 0.92)) * 255;
  }
  const maskCanvas = new OffscreenCanvas(size, size);
  maskCanvas.getContext('2d').putImageData(mask, 0, 0);

  // Corta em volta do objeto, com uma folga pequena: o card mostra a
  // imagem inteira (sem cortar), então quanto mais justo o recorte, maior
  // o objeto aparece.
  const iw = image.width;
  const ih = image.height;
  const sx = iw / size;
  const sy = ih / size;
  let cx0 = box.x0 * sx, cy0 = box.y0 * sy;
  let cx1 = (box.x1 + 1) * sx, cy1 = (box.y1 + 1) * sy;
  const pad = Math.max(2 * Math.max(sx, sy), 0.02 * Math.max(cx1 - cx0, cy1 - cy0));
  cx0 = Math.max(0, Math.floor(cx0 - pad));
  cy0 = Math.max(0, Math.floor(cy0 - pad));
  cx1 = Math.min(iw, Math.ceil(cx1 + pad));
  cy1 = Math.min(ih, Math.ceil(cy1 + pad));
  const bw = cx1 - cx0;
  const bh = cy1 - cy0;

  // Saída com até 1024 no lado maior.
  const scale = Math.min(1, 1024 / Math.max(bw, bh));
  const ow = Math.max(1, Math.round(bw * scale));
  const oh = Math.max(1, Math.round(bh * scale));
  const crop = new OffscreenCanvas(ow, oh);
  const cctx = crop.getContext('2d');
  cctx.imageSmoothingQuality = 'high';
  cctx.drawImage(maskCanvas, cx0 / sx, cy0 / sy, bw / sx, bh / sy, 0, 0, ow, oh);
  cctx.globalCompositeOperation = 'source-in';
  cctx.drawImage(image, cx0, cy0, bw, bh, 0, 0, ow, oh);
  const png = await crop.convertToBlob({ type: 'image/png' });
  return {
    png: await png.arrayBuffer(),
    info,
    mask: diag ? await maskPng(m, size) : null,
  };
}

// Máscara em cinza, pequena, para a página de teste.
async function maskPng(m, size) {
  const s = 160;
  const img = new ImageData(s, s);
  for (let y = 0; y < s; y++) {
    for (let x = 0; x < s; x++) {
      const v = (m[Math.floor((y * size) / s) * size + Math.floor((x * size) / s)] || 0) * 255;
      const i = (y * s + x) * 4;
      img.data[i] = img.data[i + 1] = img.data[i + 2] = v;
      img.data[i + 3] = 255;
    }
  }
  const c = new OffscreenCanvas(s, s);
  c.getContext('2d').putImageData(img, 0, 0);
  return (await c.convertToBlob({ type: 'image/png' })).arrayBuffer();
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
    const diag = data.kind === 'diag';
    const { png, info, mask } = await cut(data.base, data.bytes, data.size, data.cfg, diag);
    const transfer = [png, mask].filter(Boolean);
    self.postMessage({ id: data.id, png, type: 'image/png', info, mask }, transfer);
  } catch (e) {
    self.postMessage({ id: data.id, error: String(e?.message || e) });
  }
});
