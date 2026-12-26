// WellTogether proxy: a Cloudflare Worker (free plan) that sits between the iOS app and two services that need a key:
// OpenRouter (AI assistant) and USDA FoodData Central (food search).
// The keys live ONLY here, as Worker secrets. They are never in the app or in Git.
//
//   GET  /health  -> 200 { "ok": true }
//   POST /chat    { "message": "text (<= 500 chars)", "context": "optional suggestion title (<= 120 chars)" }
//   200           { "reply": "text" }
//   GET  /foods?q=banana   (3 to 60 characters)
//   200           { "foods": [{ id, name, brand, serving, grams, calories, protein, carbs, fat }] }   values per serving
//   429           { "error": "busy" }     (free quota or provider limit reached)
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
// Some free models "think" before they write, and the thinking counts towards this limit. Too low = an empty answer.
const MAX_TOKENS = 2000;
const FIRST_TRY_MS = 15000;
const SECOND_TRY_MS = 12000;
const OPENROUTER_URL = "https://openrouter.ai/api/v1/chat/completions";

export const MIN_QUERY = 3;
export const MAX_QUERY = 60;
const FDC_URL = "https://api.nal.usda.gov/fdc/v1/foods/search";
// FoodData Central's own numbers. Energy is reported in one of three ways.
const NUTRIENTS = { calories: [1008, 2047, 2048], protein: [1003], carbs: [1005], fat: [1004] };

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  });
}

// "BETTER'N PEANUT BUTTER" -> "Better'n peanut butter". Names that are already mixed case stay as they are.
function tidy(text) {
  const clean = String(text ?? "").replace(/\s+/g, " ").trim().slice(0, 80);
  if (!clean || clean !== clean.toUpperCase()) return clean;
  return clean[0] + clean.slice(1).toLowerCase();
}

const round = (value) => Math.round(value * 10) / 10;

/** One search result -> what the app shows, per serving. null when it can't be logged (no energy value). */
export function toFood(item) {
  const per100 = (ids) => {
    for (const id of ids) {
      const value = item?.foodNutrients?.find((n) => n?.nutrientId === id)?.value;
      if (typeof value === "number" && Number.isFinite(value) && value >= 0) return value;
    }
    return null;
  };
  const energy = per100(NUTRIENTS.calories);
  const name = tidy(item?.description);
  if (energy === null || !name || !item?.fdcId) return null;

  // Only branded foods say how big a serving is. "MLT" and "ml" are drinks; 1 ml is counted as 1 g.
  const unit = String(item.servingSizeUnit ?? "").toLowerCase();
  const isWeight = ["g", "grm"].includes(unit);
  const isVolume = ["ml", "mlt"].includes(unit);
  const size = Number(item.servingSize);
  const hasServing = (isWeight || isVolume) && size > 0 && size <= 2000;
  const grams = hasServing ? round(size) : 100;
  const amount = `${grams} ${isVolume && hasServing ? "ml" : "g"}`;
  const household = tidy(item.householdServingFullText);
  const factor = grams / 100;

  return {
    id: String(item.fdcId),
    name,
    brand: tidy(item.brandName || item.brandOwner) || null,
    serving: hasServing && household ? `${household} (${amount})` : amount,
    grams,
    calories: round(energy * factor),
    protein: round((per100(NUTRIENTS.protein) ?? 0) * factor),
    carbs: round((per100(NUTRIENTS.carbs) ?? 0) * factor),
    fat: round((per100(NUTRIENTS.fat) ?? 0) * factor),
  };
}

async function searchFoods(text, env) {
  const query = (text ?? "").replace(/\s+/g, " ").trim();
  if (query.length < MIN_QUERY || query.length > MAX_QUERY) return json({ error: "bad_query" }, 400);
  if (!env.FDC_API_KEY) return json({ error: "not_configured" }, 503);

  // Plain foods ("Bananas, raw") are asked for separately, or brands would push them off the first page.
  const ask = (dataType, pageSize) => {
    const params = new URLSearchParams({ query, dataType, pageSize: String(pageSize), requireAllWords: "true" });
    return fetch(`${FDC_URL}?${params}`, {
      headers: { "x-api-key": env.FDC_API_KEY },   // a header, so the key is never part of a logged address
      cf: { cacheEverything: true, cacheTtlByStatus: { "200-299": 86400, "300-599": 0 } },
    });
  };

  let answers;
  try {
    answers = await Promise.all([ask("Foundation,SR Legacy", 10), ask("Branded", 20)]);
  } catch {
    return json({ error: "upstream_unreachable" }, 502);
  }
  if (answers.some((a) => a.status === 429)) return json({ error: "busy" }, 429);
  if (answers.some((a) => !a.ok)) return json({ error: "upstream_error", status: answers.find((a) => !a.ok).status }, 502);

  let pages;
  try { pages = await Promise.all(answers.map((a) => a.json())); } catch { return json({ error: "upstream_bad_json" }, 502); }

  const seen = new Set();
  const foods = pages.flatMap((page) => (Array.isArray(page?.foods) ? page.foods : [])).map(toFood).filter((food) => {
    if (!food) return false;
    const key = `${food.name}|${food.brand}`.toLowerCase();
    return seen.has(key) ? false : seen.add(key);
  });
  return json({ foods });
}

/** The text up to its last full sentence, for an answer that was cut off. "" when there is none. */
export function fullSentences(text) {
  return text.match(/^[\s\S]*[.!?](?=\s|$)/)?.[0].trim() ?? "";
}

/** One request to OpenRouter -> { reply } or { error, status }. `retry` is true when another try could do better. */
async function askModel(messages, env, options, timeout) {
  let upstream, data;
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
        max_tokens: MAX_TOKENS,
        temperature: 0.5,
        ...options,
      }),
      signal: AbortSignal.timeout(timeout),
    });
    if (upstream.ok) data = await upstream.text();
  } catch {
    return { error: { error: "upstream_unreachable" }, status: 502, retry: true };
  }

  if (upstream.status === 429) return { error: { error: "busy" }, status: 429, retry: false };
  // Only the status code is passed on; the upstream body could echo request details.
  if (!upstream.ok) {
    const retry = ![401, 402, 403].includes(upstream.status);   // a key or credit problem won't fix itself
    return { error: { error: "upstream_error", status: upstream.status }, status: 502, retry };
  }

  try { data = JSON.parse(data); } catch { return { error: { error: "upstream_bad_json" }, status: 502, retry: true }; }
  const choice = data?.choices?.[0];
  const text = typeof choice?.message?.content === "string" ? choice.message.content.trim() : "";
  const isCut = choice?.finish_reason === "length";
  const reply = isCut ? fullSentences(text) : text;
  if (!reply) return { error: { error: "empty_reply" }, status: 502, retry: true };
  return { reply, retry: isCut };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/health" && request.method === "GET") return json({ ok: true });
    const isFoods = url.pathname === "/foods" && request.method === "GET";
    const isChat = url.pathname === "/chat" && request.method === "POST";
    if (!isFoods && !isChat) return json({ error: "not_found" }, 404);

    // Optional shared token. It ships inside the app so it is NOT a secret; it only filters casual scanners.
    if (env.CLIENT_TOKEN && request.headers.get("x-wt-client") !== env.CLIENT_TOKEN) {
      return json({ error: "forbidden" }, 403);
    }
    if (isFoods) return searchFoods(url.searchParams.get("q"), env);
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

    // One retry: the free router can pick another model the second time. Both tries fit in the app's 30 s limit.
    let answer = await askModel(messages, env, { reasoning: { effort: "low" } }, FIRST_TRY_MS);
    if (answer.retry) {
      const second = await askModel(messages, env, {}, SECOND_TRY_MS);
      if (second.reply || !answer.reply) answer = second;
    }
    return answer.reply ? json({ reply: answer.reply.slice(0, MAX_REPLY) }) : json(answer.error, answer.status);
  },
};
