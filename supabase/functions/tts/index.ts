// Gera a fala de um card com uma voz neural da Azure (pt-BR).
//
// Entrada (POST JSON): { "text": "Eu quero pão", "voice": "pt-BR-FranciscaNeural" }
// Saída: MP3 (application/octet-stream).
//
// Só aceita usuários logados no app. A chave da Azure fica nos segredos
// AZURE_SPEECH_KEY e AZURE_SPEECH_REGION do Supabase, nunca no app.
//
// Cache: cada fala gerada fica no bucket privado `tts-cache`, com nome
// `<voz>/<sha256 do texto>.mp3`. Se alguém (qualquer usuário) pedir o mesmo
// texto com a mesma voz, devolve o arquivo sem chamar a Azure.
import { createClient } from "jsr:@supabase/supabase-js@2";

const MAX_CHARS = 200;
const CACHE_BUCKET = "tts-cache";
const DEFAULT_VOICE = "pt-BR-FranciscaNeural";
const VOICE_PATTERN = /^pt-BR-[A-Za-z]+Neural$/;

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

function escapeXml(text: string): string {
  return text
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&apos;");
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

  // 2. Azure.
  const key = Deno.env.get("AZURE_SPEECH_KEY");
  const region = Deno.env.get("AZURE_SPEECH_REGION");
  if (!key || !region) return fail(503, "voz neural não configurada");

  const ssml =
    `<speak version="1.0" xml:lang="pt-BR">` +
    `<voice name="${voice}">${escapeXml(text)}</voice></speak>`;

  const azure = await fetch(
    `https://${region}.tts.speech.microsoft.com/cognitiveservices/v1`,
    {
      method: "POST",
      headers: {
        "Ocp-Apim-Subscription-Key": key,
        "Content-Type": "application/ssml+xml",
        "X-Microsoft-OutputFormat": "audio-24khz-48kbitrate-mono-mp3",
        "User-Agent": "falapramim",
      },
      body: ssml,
    },
  );
  if (!azure.ok) {
    console.error("azure", azure.status, await azure.text());
    // 429: limite do plano grátis no mês; o app cai na voz do aparelho.
    return fail(azure.status === 429 ? 429 : 502, `azure ${azure.status}`);
  }

  const bytes = await azure.arrayBuffer();
  const saved = await admin.storage
    .from(CACHE_BUCKET)
    .upload(path, bytes, { contentType: "audio/mpeg", upsert: true });
  if (saved.error) console.error("cache", saved.error.message);
  return audio(bytes, "miss");
});
