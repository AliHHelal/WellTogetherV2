// WellTogether AI proxy: a Cloudflare Worker (free plan) that sits between the iOS app and OpenRouter.
// The OpenRouter API key lives ONLY here, as a Worker secret. It is never in the app or in Git.
//
//   GET  /health  -> 200 { "ok": true }
//   POST /chat    { "message": "text (<= 500 chars)", "context": "optional suggestion title (<= 120 chars)" }
//   200           { "reply": "text" }
//   429           { "error": "busy" }     (OpenRouter free quota or provider limit reached)
//   4xx / 5xx     { "error": "..." }

export const SYSTEM_PROMPT = [
  "You are the WellTogether Wellness Assistant inside a fitness and wellbeing app.",
  "Give general, non-medical tips about workouts, hydration, sleep, nutrition habits and motivation.",
  "Never diagnose, never recommend medication or supplements, and never give dosage or treatment advice.",
  "If the user describes pain, injury, illness, an eating problem, a mental health crisis or an emergency,",
  "say you cannot help with that, and tell them to speak to a qualified professional or local emergency services.",
  "Do not ask for or repeat personal or health details. Stay on wellness topics and politely decline anything else.",
  "Be friendly and concise: at most 120 words, plain text only, no markdown, no lists longer than 4 items.",
].join(" ");

export const MAX_MESSAGE = 500;
export const MAX_CONTEXT = 120;
export const MAX_BODY_BYTES = 4096;
const MAX_REPLY = 1200;
const OPENROUTER_URL = "https://openrouter.ai/api/v1/chat/completions";

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/health" && request.method === "GET") return json({ ok: true });
    if (url.pathname !== "/chat" || request.method !== "POST") return json({ error: "not_found" }, 404);

    // Optional shared token. It ships inside the app so it is NOT a secret; it only filters casual scanners.
    if (env.CLIENT_TOKEN && request.headers.get("x-wt-client") !== env.CLIENT_TOKEN) {
      return json({ error: "forbidden" }, 403);
    }
    if (!env.OPENROUTER_API_KEY) return json({ error: "not_configured" }, 500);

    // Reject large bodies by their declared size first, then by their real size in bytes (not characters).
    const declared = Number(request.headers.get("content-length") || 0);
    if (declared > MAX_BODY_BYTES) return json({ error: "too_large" }, 413);
    const raw = await request.text();
    if (new TextEncoder().encode(raw).length > MAX_BODY_BYTES) return json({ error: "too_large" }, 413);

    let payload;
    try { payload = JSON.parse(raw); } catch { return json({ error: "bad_json" }, 400); }
    if (!payload || typeof payload !== "object") return json({ error: "bad_json" }, 400);

    const message = typeof payload.message === "string" ? payload.message.trim() : "";
    if (!message || message.length > MAX_MESSAGE) return json({ error: "bad_message" }, 400);
    const context = typeof payload.context === "string" ? payload.context.trim().slice(0, MAX_CONTEXT) : "";

    const messages = [{ role: "system", content: SYSTEM_PROMPT }];
    if (context) messages.push({ role: "system", content: `The member is asking about this suggestion: "${context}".` });
    messages.push({ role: "user", content: message });

    let upstream;
    try {
      upstream = await fetch(OPENROUTER_URL, {
        method: "POST",
        headers: {
          authorization: `Bearer ${env.OPENROUTER_API_KEY}`,
          "content-type": "application/json",
          "x-title": "WellTogether",
        },
        body: JSON.stringify({
          model: env.OPENROUTER_MODEL || "openrouter/free",
          messages,
          max_tokens: 400,
          temperature: 0.5,
        }),
      });
    } catch {
      return json({ error: "upstream_unreachable" }, 502);
    }

    if (upstream.status === 429) return json({ error: "busy" }, 429);
    // Only the status code is passed on; the upstream body could echo request details.
    if (!upstream.ok) return json({ error: "upstream_error", status: upstream.status }, 502);

    let data;
    try { data = await upstream.json(); } catch { return json({ error: "upstream_bad_json" }, 502); }
    const reply = data?.choices?.[0]?.message?.content;
    if (typeof reply !== "string" || !reply.trim()) return json({ error: "empty_reply" }, 502);

    return json({ reply: reply.trim().slice(0, MAX_REPLY) });
  },
};
