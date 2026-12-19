// Gera a fala de um card com uma voz neural da Azure (pt-BR).
//
// Entrada (POST JSON): { "text": "Eu quero pão", "voice": "pt-BR-FranciscaNeural" }
// Saída: MP3 (application/octet-stream).
//
// Só aceita usuários logados no app. A chave da Azure fica nos segredos
// AZURE_SPEECH_KEY e AZURE_SPEECH_REGION do Supabase, nunca no app.
import { createClient } from "jsr:@supabase/supabase-js@2";

const MAX_CHARS = 200;
const DEFAULT_VOICE = "pt-BR-FranciscaNeural";
const VOICE_PATTERN = /^pt-BR-[A-Za-z]+Neural$/;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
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

  const key = Deno.env.get("AZURE_SPEECH_KEY");
  const region = Deno.env.get("AZURE_SPEECH_REGION");
  if (!key || !region) return fail(503, "voz neural não configurada");

  let body: { text?: unknown; voice?: unknown };
  try {
    body = await req.json();
  } catch {
    return fail(400, "JSON inválido");
  }
  const text = typeof body.text === "string" ? body.text.trim() : "";
  if (!text) return fail(400, "texto vazio");
  if (text.length > MAX_CHARS) return fail(400, `texto acima de ${MAX_CHARS} caracteres`);
  const voice =
    typeof body.voice === "string" && VOICE_PATTERN.test(body.voice)
      ? body.voice
      : DEFAULT_VOICE;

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

  return new Response(await azure.arrayBuffer(), {
    headers: { ...cors, "Content-Type": "application/octet-stream" },
  });
});
