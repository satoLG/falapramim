// Gera a fala de um card com uma voz neural do Google Cloud (pt-BR).
//
// Entrada (POST JSON): { "text": "Eu quero pão", "voice": "pt-BR-Chirp3-HD-Kore" }
// Saída: MP3 (application/octet-stream).
//
// Só aceita usuários logados no app. A chave do Google fica no segredo
// GOOGLE_TTS_KEY do Supabase, nunca no app.
//
// Cache: cada fala gerada fica no bucket privado `tts-cache`, com nome
// `<voz>/<sha256 do texto>.mp3`. Se alguém (qualquer usuário) pedir o mesmo
// texto com a mesma voz, devolve o arquivo sem chamar o Google.
import { createClient } from "jsr:@supabase/supabase-js@2";

const MAX_CHARS = 200;
const CACHE_BUCKET = "tts-cache";
const DEFAULT_VOICE = "pt-BR-Chirp3-HD-Kore";
const VOICE_PATTERN = /^pt-BR-[A-Za-z0-9-]+$/;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Expose-Headers": "x-cache",
};

function fail(status: number, message: string): Response {
  return new Response(JSON.stringify({ error: message }), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

/// Texto comparável: espaços normalizados e forma Unicode única (NFC), para
/// "pão" digitado em teclados diferentes cair no mesmo arquivo.
function normalize(text: string): string {
  return text.normalize("NFC").replace(/\s+/g, " ").trim();
}

async function sha256(text: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(text),
  );
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function audio(bytes: ArrayBuffer, cache: "hit" | "miss"): Response {
  return new Response(bytes, {
    headers: {
      ...cors,
      "Content-Type": "application/octet-stream",
      "X-Cache": cache,
    },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return fail(405, "use POST");

  // Quem chamou precisa estar logado.
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return fail(401, "sem login");
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
  );
  const { data: claims, error: authError } = await supabase.auth.getClaims(token);
  if (authError || !claims?.claims?.sub) return fail(401, "login inválido");

  let body: { text?: unknown; voice?: unknown };
  try {
    body = await req.json();
  } catch {
    return fail(400, "JSON inválido");
  }
  const text = typeof body.text === "string" ? normalize(body.text) : "";
  if (!text) return fail(400, "texto vazio");
  if (text.length > MAX_CHARS) return fail(400, `texto acima de ${MAX_CHARS} caracteres`);
  const voice =
    typeof body.voice === "string" && VOICE_PATTERN.test(body.voice)
      ? body.voice
      : DEFAULT_VOICE;

  // 1. Cache.
  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  const path = `${voice}/${await sha256(text)}.mp3`;
  const cached = await admin.storage.from(CACHE_BUCKET).download(path);
  if (cached.data) return audio(await cached.data.arrayBuffer(), "hit");

  // 2. Google.
  const key = Deno.env.get("GOOGLE_TTS_KEY");
  if (!key) return fail(503, "voz neural não configurada");

  const google = await fetch(
    "https://texttospeech.googleapis.com/v1/text:synthesize",
    {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Goog-Api-Key": key },
      body: JSON.stringify({
        input: { text },
        voice: { languageCode: "pt-BR", name: voice },
        audioConfig: { audioEncoding: "MP3", sampleRateHertz: 24000 },
      }),
    },
  );
  if (!google.ok) {
    console.error("google", google.status, await google.text());
    // 429: cota estourada; o app cai na voz do aparelho.
    return fail(google.status === 429 ? 429 : 502, `google ${google.status}`);
  }
  const { audioContent } = await google.json();
  if (typeof audioContent !== "string") return fail(502, "google sem áudio");
  const bytes = Uint8Array.from(atob(audioContent), (c) => c.charCodeAt(0)).buffer;
  const saved = await admin.storage
    .from(CACHE_BUCKET)
    .upload(path, bytes, { contentType: "audio/mpeg", upsert: true });
  if (saved.error) console.error("cache", saved.error.message);
  return audio(bytes, "miss");
});
