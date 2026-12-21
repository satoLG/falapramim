// Worker do recorte de fundo e do filtro de desenho (ver recorte.js).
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
// Filtro "desenho": deixa a foto com cara de ilustração, sem modelo nenhum.
// Cores lisas (filtro de Kuwahara + paleta curta), linha escura nos
// contornos e, se a imagem já não tem fundo, borda de adesivo em volta.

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

// Paleta curta por k-médias (numa amostra), como lápis de cor contados.
function palette(r, g, b, alpha, n, k) {
  const sample = [];
  const step = Math.max(1, Math.floor(n / 6000));
  for (let i = 0; i < n; i += step) if (alpha[i] > 128) sample.push(i);
  if (sample.length < k) return null;
  // Início k-means++ (sorteio fixo): cores distantes têm mais chance, então
  // uma área pequena de cor forte (língua, botão) tende a ganhar a sua.
  let seed = 12345;
  const rand = () => ((seed = (seed * 1103515245 + 12345) >>> 0) / 4294967296);
  const c = [];
  const near = new Float32Array(sample.length).fill(Infinity);
  let pick = sample[Math.floor(sample.length / 2)];
  for (let j = 0; j < k; j++) {
    c.push([r[pick], g[pick], b[pick]]);
    let total = 0;
    for (let t = 0; t < sample.length; t++) {
      const i = sample[t];
      const d = (r[i] - r[pick]) ** 2 + (g[i] - g[pick]) ** 2 + (b[i] - b[pick]) ** 2;
      if (d < near[t]) near[t] = d;
      total += near[t];
    }
    let target = rand() * total;
    for (let t = 0; t < sample.length; t++) {
      target -= near[t];
      if (target <= 0) { pick = sample[t]; break; }
    }
  }
  for (let it = 0; it < 10; it++) {
    const acc = c.map(() => [0, 0, 0, 0]);
    for (const i of sample) {
      let bj = 0, bd = Infinity;
      for (let j = 0; j < k; j++) {
        const d = (r[i] - c[j][0]) ** 2 + (g[i] - c[j][1]) ** 2 + (b[i] - c[j][2]) ** 2;
        if (d < bd) { bd = d; bj = j; }
      }
      const a = acc[bj];
      a[0] += r[i]; a[1] += g[i]; a[2] += b[i]; a[3]++;
    }
    for (let j = 0; j < k; j++) {
      if (acc[j][3]) c[j] = [acc[j][0] / acc[j][3], acc[j][1] / acc[j][3], acc[j][2] / acc[j][3]];
    }
  }
  return c;
}

async function drawn(bytes, opts = {}) {
  // Padrão escolhido comparando variações: paleta de 20 cores chapadas,
  // manchinhas limpas e linha nas divisas.
  const o0 = { rad: 5, passes: 3, mix: 1, k: 20, sat: 1.15, inkT: 9, inkK: 10, flat: 2, edgeT: 40, ...opts };
  const image = await createImageBitmap(new Blob([bytes]));
  const scale = Math.min(1, 900 / Math.max(image.width, image.height));
  const w = Math.max(1, Math.round(image.width * scale));
  const h = Math.max(1, Math.round(image.height * scale));
  const canvas = new OffscreenCanvas(w, h);
  const ctx = canvas.getContext('2d', { willReadFrequently: true });
  ctx.drawImage(image, 0, 0, w, h);
  image.close();
  const src = ctx.getImageData(0, 0, w, h);
  const px = src.data;
  const n = w * h;
  let r = new Float32Array(n), g = new Float32Array(n), b = new Float32Array(n);
  const alpha = new Float32Array(n);
  let transparent = 0;
  for (let i = 0; i < n; i++) {
    r[i] = px[i * 4]; g[i] = px[i * 4 + 1]; b[i] = px[i * 4 + 2];
    alpha[i] = px[i * 4 + 3];
    if (alpha[i] < 128) transparent++;
  }
  const cutout = transparent > n * 0.02;

  const unit = Math.max(w, h) / 900; // escala dos traços
  const rad = Math.max(2, Math.round(o0.rad * unit));
  for (let p = 0; p < o0.passes; p++) {
    [r, g, b] = kuwahara(r, g, b, w, h, Math.max(2, Math.round(rad * (p ? 0.6 : 1))));
  }

  // Cores mais vivas e puxadas para a paleta (mistura, para não ficar duro).
  const pal = o0.mix > 0 ? palette(r, g, b, alpha, n, o0.k) : null;
  let edge = null;
  if (pal && o0.flat) {
    // Cores chapadas: cada pixel vira uma cor da paleta, e manchinhas
    // somem pela cor mais comum em volta (filtro de maioria).
    let lab = new Uint8Array(n);
    for (let i = 0; i < n; i++) {
      let bj = 0, bd = Infinity;
      for (let j = 0; j < pal.length; j++) {
        const d = (r[i] - pal[j][0]) ** 2 + (g[i] - pal[j][1]) ** 2 + (b[i] - pal[j][2]) ** 2;
        if (d < bd) { bd = d; bj = j; }
      }
      lab[i] = bj;
    }
    const mr = Math.max(2, Math.round(o0.flat * unit));
    const cnt = new Uint16Array(pal.length);
    for (let it = 0; it < 2; it++) {
      const next = new Uint8Array(n);
      for (let y = 0; y < h; y++) {
        for (let x = 0; x < w; x++) {
          cnt.fill(0);
          for (let yy = Math.max(0, y - mr); yy <= Math.min(h - 1, y + mr); yy += 2) {
            for (let xx = Math.max(0, x - mr); xx <= Math.min(w - 1, x + mr); xx += 2) cnt[lab[yy * w + xx]]++;
          }
          let bj = lab[y * w + x], bc = 0;
          for (let j = 0; j < pal.length; j++) if (cnt[j] > bc) { bc = cnt[j]; bj = j; }
          next[y * w + x] = bj;
        }
      }
      lab = next;
    }
    const plum = pal.map((c) => 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]);
    edge = new Float32Array(n);
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        const i = y * w + x;
        const c = pal[lab[i]];
        r[i] = c[0]; g[i] = c[1]; b[i] = c[2];
        const right = x + 1 < w ? lab[i + 1] : lab[i];
        const down = y + 1 < h ? lab[i + w] : lab[i];
        const dl = Math.max(Math.abs(plum[lab[i]] - plum[right]), Math.abs(plum[lab[i]] - plum[down]));
        edge[i] = Math.min(1, Math.max(0, (dl - o0.edgeT) / 20));
      }
    }
  }
  for (let i = 0; i < n; i++) {
    let cr = r[i], cg = g[i], cb = b[i];
    if (pal && !o0.flat) {
      let bj = 0, bd = Infinity;
      for (let j = 0; j < pal.length; j++) {
        const d = (cr - pal[j][0]) ** 2 + (cg - pal[j][1]) ** 2 + (cb - pal[j][2]) ** 2;
        if (d < bd) { bd = d; bj = j; }
      }
      cr = cr * (1 - o0.mix) + pal[bj][0] * o0.mix;
      cg = cg * (1 - o0.mix) + pal[bj][1] * o0.mix;
      cb = cb * (1 - o0.mix) + pal[bj][2] * o0.mix;
    }
    const l = 0.299 * cr + 0.587 * cg + 0.114 * cb;
    r[i] = l + (cr - l) * o0.sat;
    g[i] = l + (cg - l) * o0.sat;
    b[i] = l + (cb - l) * o0.sat;
  }

  // Linha de contorno: diferença de desfoques (lado escuro das bordas).
  const lum = new Float32Array(n);
  for (let i = 0; i < n; i++) lum[i] = 0.299 * r[i] + 0.587 * g[i] + 0.114 * b[i];
  const s1 = Math.max(1, Math.round(unit));
  const g1 = blur(lum, w, h, s1);
  const g2 = blur(lum, w, h, s1 * 3);
  const ink = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const d = g2[i] - g1[i];
    ink[i] = Math.min(1, Math.max(0, (d - o0.inkT) / o0.inkK));
  }
  if (edge) {
    // Linha nas divisas entre cores bem diferentes, com a espessura do traço.
    const thick = blur(edge, w, h, Math.max(1, Math.round(unit)));
    for (let i = 0; i < n; i++) ink[i] = Math.max(ink[i] * 0.5, Math.min(1, thick[i] * 2.2));
  }

  // Borda de adesivo para imagem sem fundo: contorno escuro + margem branca.
  const line = Math.max(2, Math.round(4 * unit));
  const margin = cutout ? Math.max(4, Math.round(14 * unit)) : 0;
  const W = w + 2 * margin, H = h + 2 * margin;
  const out = new ImageData(W, H);
  const o = out.data;
  let solid = null, outlined = null, white = null;
  if (cutout) {
    const big = new Float32Array(W * H);
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) big[(y + margin) * W + x + margin] = alpha[y * w + x] > 128 ? 1 : 0;
    }
    solid = big;
    const grow = (m, rr) => {
      const bl = blur(m, W, H, rr);
      const res = new Float32Array(W * H);
      for (let i = 0; i < W * H; i++) res[i] = Math.min(1, bl[i] * 3);
      return res;
    };
    outlined = grow(big, line);
    white = grow(outlined.map((v) => (v > 0.5 ? 1 : 0)), margin - line);
  }
  const DARK = [38, 34, 30];
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const oi = y * W + x;
      const sx = x - margin, sy = y - margin;
      let cr = 255, cg = 255, cb = 255, ca = 0;
      if (cutout) {
        if (white[oi] > 0) { ca = white[oi] * 255; }
        if (outlined[oi] > 0) {
          const t = outlined[oi];
          cr = cr + (DARK[0] - cr) * t; cg = cg + (DARK[1] - cg) * t; cb = cb + (DARK[2] - cb) * t;
          ca = 255;
        }
      }
      if (sx >= 0 && sy >= 0 && sx < w && sy < h) {
        const i = sy * w + sx;
        const a = cutout ? alpha[i] / 255 : 1;
        if (a > 0) {
          const k = 1 - 0.85 * ink[i];
          const pr = Math.min(255, Math.max(0, r[i])) * k + DARK[0] * (1 - k);
          const pg = Math.min(255, Math.max(0, g[i])) * k + DARK[1] * (1 - k);
          const pb = Math.min(255, Math.max(0, b[i])) * k + DARK[2] * (1 - k);
          cr = cr * (1 - a) + pr * a; cg = cg * (1 - a) + pg * a; cb = cb * (1 - a) + pb * a;
          ca = Math.max(ca, a * 255);
        }
      }
      o[oi * 4] = cr; o[oi * 4 + 1] = cg; o[oi * 4 + 2] = cb; o[oi * 4 + 3] = cutout ? ca : 255;
    }
  }
  const result = new OffscreenCanvas(W, H);
  result.getContext('2d').putImageData(out, 0, 0);
  const blob = await result.convertToBlob(
    cutout ? { type: 'image/png' } : { type: 'image/jpeg', quality: 0.9 },
  );
  return { bytes: await blob.arrayBuffer(), type: blob.type };
}

self.addEventListener('message', async ({ data }) => {
  try {
    if (data.kind === 'desenho') {
      const { bytes, type } = await drawn(data.bytes, data.opts);
      self.postMessage({ id: data.id, png: bytes, type }, [bytes]);
      return;
    }
    const png = await cut(data.base, data.bytes);
    self.postMessage({ id: data.id, png, type: 'image/png' }, png ? [png] : []);
  } catch (e) {
    self.postMessage({ id: data.id, error: String(e?.message || e) });
  }
});
