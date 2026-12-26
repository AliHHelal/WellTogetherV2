// Tests for the AI proxy Worker. Run with `npm test` (Node's built-in test runner, no network).
// `fetch` is replaced with a stub, so OpenRouter is never called.
import { test, afterEach } from "node:test";
import assert from "node:assert/strict";
import worker, { MAX_BODY_BYTES, MAX_MESSAGE, SYSTEM_PROMPT, fullSentences, toFood } from "../src/index.js";

const KEY = "test-openrouter-key-do-not-leak";
const env = (extra = {}) => ({ OPENROUTER_API_KEY: KEY, OPENROUTER_MODEL: "openrouter/free", ...extra });
const realFetch = globalThis.fetch;
afterEach(() => { globalThis.fetch = realFetch; });

/** Replaces fetch with a stub; returns the list of calls it received. */
function stubUpstream(respond) {
  const calls = [];
  globalThis.fetch = async (url, init) => { calls.push({ url, init }); return respond(); };
  return calls;
}
const upstreamJSON = (body, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

function chat(body, { headers = {}, method = "POST", path = "/chat" } = {}) {
  const init = { method, headers: { "content-type": "application/json", ...headers } };
  if (method !== "GET" && method !== "HEAD") init.body = typeof body === "string" ? body : JSON.stringify(body);
  return new Request(`https://welltogether-ai.example.workers.dev${path}`, init);
}

/** Runs the Worker and returns { status, body, text }. */
async function call(request, e = env()) {
  const res = await worker.fetch(request, e);
  const text = await res.text();
  assert.ok(!text.includes(KEY), "the API key must never appear in a response");
  return { status: res.status, body: JSON.parse(text), text };
}

test("GET /health returns ok", async () => {
  const r = await call(chat(null, { method: "GET", path: "/health" }));
  assert.equal(r.status, 200);
  assert.deepEqual(r.body, { ok: true });
});

test("wrong method or path returns 404", async () => {
  assert.equal((await call(chat(null, { method: "GET" }))).status, 404);
  assert.equal((await call(chat({ message: "hi" }, { path: "/other" }))).status, 404);
  assert.equal((await call(chat({ message: "hi" }, { method: "PUT" }))).status, 404);
});

test("missing, empty or oversize message returns 400", async () => {
  const calls = stubUpstream(() => upstreamJSON({}));
  assert.equal((await call(chat({}))).status, 400);
  assert.equal((await call(chat({ message: "   " }))).status, 400);
  assert.equal((await call(chat({ message: 42 }))).status, 400);
  assert.equal((await call(chat({ message: "a".repeat(MAX_MESSAGE + 1) }))).status, 400);
  assert.equal((await call(chat("not json"))).status, 400);
  assert.equal((await call(chat("null"))).status, 400);
  assert.equal(calls.length, 0, "bad requests never reach OpenRouter");
});

test("oversize body returns 413", async () => {
  const r = await call(chat({ message: "hi", padding: "x".repeat(MAX_BODY_BYTES) }));
  assert.equal(r.status, 413);
});

test("oversize body counted in bytes, not characters, returns 413", async () => {
  // 2,100 Arabic letters take 4,200 bytes (2 bytes each), so the body is over 4 KB in about 2,130 characters.
  const r = await call(chat({ message: "ب".repeat(400), padding: "ب".repeat(1700) }));
  assert.equal(r.status, 413);
});

test("missing OPENROUTER_API_KEY returns 500", async () => {
  const r = await call(chat({ message: "hi" }), { OPENROUTER_MODEL: "openrouter/free" });
  assert.equal(r.status, 500);
  assert.equal(r.body.error, "not_configured");
});

test("wrong or missing x-wt-client returns 403 when CLIENT_TOKEN is set", async () => {
  stubUpstream(() => upstreamJSON({ choices: [{ message: { content: "ok" } }] }));
  const e = env({ CLIENT_TOKEN: "app-token" });
  assert.equal((await call(chat({ message: "hi" }), e)).status, 403);
  assert.equal((await call(chat({ message: "hi" }, { headers: { "x-wt-client": "wrong" } }), e)).status, 403);
  assert.equal((await call(chat({ message: "hi" }, { headers: { "x-wt-client": "app-token" } }), e)).status, 200);
});

test("upstream 429 returns 429 busy", async () => {
  stubUpstream(() => upstreamJSON({ error: { message: "rate limited" } }, 429));
  const r = await call(chat({ message: "hi" }));
  assert.equal(r.status, 429);
  assert.deepEqual(r.body, { error: "busy" });
});

test("upstream error returns 502 without passing on the upstream body", async () => {
  stubUpstream(() => upstreamJSON({ error: { message: `bad key ${KEY}` } }, 401));
  const r = await call(chat({ message: "hi" }));
  assert.equal(r.status, 502);
  assert.deepEqual(r.body, { error: "upstream_error", status: 401 });
});

test("unreachable upstream returns 502", async () => {
  globalThis.fetch = async () => { throw new TypeError("network down"); };
  const r = await call(chat({ message: "hi" }));
  assert.equal(r.status, 502);
  assert.equal(r.body.error, "upstream_unreachable");
});

test("empty or malformed reply returns 502", async () => {
  stubUpstream(() => upstreamJSON({ choices: [{ message: { content: "   " } }] }));
  assert.equal((await call(chat({ message: "hi" }))).body.error, "empty_reply");
  stubUpstream(() => upstreamJSON({ choices: [] }));
  assert.equal((await call(chat({ message: "hi" }))).status, 502);
  stubUpstream(() => new Response("<html>oops</html>", { status: 200 }));
  assert.equal((await call(chat({ message: "hi" }))).body.error, "upstream_bad_json");
});

test("happy path returns the trimmed reply and sends the system prompt, context and model", async () => {
  const calls = stubUpstream(() => upstreamJSON({ choices: [{ message: { content: "  Drink water regularly.  \n" } }] }));
  const r = await call(chat({ message: "  How much water?  ", context: "Hydration habit" }));
  assert.equal(r.status, 200);
  assert.deepEqual(r.body, { reply: "Drink water regularly." });

  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, "https://openrouter.ai/api/v1/chat/completions");
  assert.equal(calls[0].init.headers.authorization, `Bearer ${KEY}`);
  const sent = JSON.parse(calls[0].init.body);
  assert.equal(sent.model, "openrouter/free");
  assert.equal(sent.messages[0].content, SYSTEM_PROMPT);
  assert.match(sent.messages[1].content, /Hydration habit/);
  assert.deepEqual(sent.messages.at(-1), { role: "user", content: "How much water?" });
});

test("reply is capped at 1200 characters", async () => {
  stubUpstream(() => upstreamJSON({ choices: [{ message: { content: "a".repeat(5000) } }] }));
  const r = await call(chat({ message: "hi" }));
  assert.equal(r.body.reply.length, 1200);
});

/** Answers each call with the next item; returns the calls. */
function stubInOrder(...answers) {
  let n = 0;
  return stubUpstream(() => answers[n++]());
}
const answer = (content, finish_reason = "stop") => () => upstreamJSON({ choices: [{ finish_reason, message: { content } }] });

test("an empty answer (a model that only 'thought') is tried once more", async () => {
  const calls = stubInOrder(answer("", "length"), answer("Well done this week!"));
  const r = await call(chat({ message: "hi" }));
  assert.deepEqual([r.status, r.body.reply, calls.length], [200, "Well done this week!", 2]);
  const [first, second] = calls.map((c) => JSON.parse(c.init.body));
  assert.deepEqual(first.reasoning, { effort: "low" });
  assert.equal(second.reasoning, undefined, "in case the model refuses that option");
  assert.ok(first.max_tokens >= 1500 && calls.every((c) => c.init.signal));
});

test("never more than two tries, and none after a limit or key problem", async () => {
  let calls = stubUpstream(answer(null, "length"));
  assert.equal((await call(chat({ message: "hi" }))).body.error, "empty_reply");
  assert.equal(calls.length, 2);
  for (const status of [429, 401, 402, 403]) {
    calls = stubUpstream(() => upstreamJSON({}, status));
    await call(chat({ message: "hi" }));
    assert.equal(calls.length, 1, `status ${status}`);
  }
});

test("a cut-off answer is tried again, or shown up to its last full sentence", async () => {
  stubInOrder(answer("You did 3 workouts. You slept", "length"), answer("A complete answer."));
  assert.equal((await call(chat({ message: "hi" }))).body.reply, "A complete answer.");
  stubInOrder(answer("You did 3 workouts. You slept", "length"), answer("", "length"));
  assert.equal((await call(chat({ message: "hi" }))).body.reply, "You did 3 workouts.");
  assert.equal(fullSentences("You slept 7.2 hours"), "");
});

// ---- Food search ----

const FOOD_KEY = "test-food-key-do-not-leak";
const foods = (query, e = env({ FDC_API_KEY: FOOD_KEY }), headers = {}) =>
  call(new Request(`https://welltogether-ai.example.workers.dev/foods${query}`, { headers }), e);
const nutrients = (kcal, protein, carbs, fat) => [
  { nutrientId: 1008, value: kcal }, { nutrientId: 1003, value: protein },
  { nutrientId: 1005, value: carbs }, { nutrientId: 1004, value: fat },
];
const banana = { fdcId: 1, description: "Bananas, raw", foodNutrients: nutrients(89, 1.09, 22.8, 0.33) };
const spread = {
  fdcId: 2, description: "PEANUT SPREAD", brandName: "GOOD NUTS", servingSize: 32, servingSizeUnit: "g",
  householdServingFullText: "2 Tbsp", foodNutrients: nutrients(400, 12.5, 40.6, 6.25),
};

test("GET /foods returns plain foods and brands, per serving", async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, init });
    return upstreamJSON({ foods: url.includes("Branded") ? [spread, spread] : [banana] });
  };
  const r = await foods("?q=%20banana%20");
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.foods, [
    { id: "1", name: "Bananas, raw", brand: null, serving: "100 g", grams: 100, calories: 89, protein: 1.1, carbs: 22.8, fat: 0.3 },
    { id: "2", name: "Peanut spread", brand: "Good nuts", serving: "2 Tbsp (32 g)", grams: 32, calories: 128, protein: 4, carbs: 13, fat: 2 },
  ]);
  assert.equal(calls.length, 2);
  assert.ok(calls.every((c) => c.init.headers["x-api-key"] === FOOD_KEY && !c.url.includes(FOOD_KEY)));
  assert.ok(!r.text.includes(FOOD_KEY));
});

test("GET /foods refuses short or long searches without calling the food service", async () => {
  const calls = stubUpstream(() => upstreamJSON({ foods: [] }));
  for (const q of ["", "?q=", "?q=ab", `?q=${"a".repeat(61)}`]) assert.equal((await foods(q)).status, 400);
  assert.equal(calls.length, 0);
});

test("GET /foods without a key is 503, and the chat still works without the food key", async () => {
  stubUpstream(() => upstreamJSON({ choices: [{ message: { content: "Hi" } }] }));
  assert.equal((await foods("?q=banana", env())).status, 503);
  assert.equal((await call(chat({ message: "hi" }))).status, 200);
});

test("GET /foods passes on limits and errors without details", async () => {
  stubUpstream(() => upstreamJSON({ error: FOOD_KEY }, 429));
  assert.deepEqual((await foods("?q=banana")).body, { error: "busy" });
  stubUpstream(() => upstreamJSON({ error: FOOD_KEY }, 403));
  const r = await foods("?q=banana");
  assert.equal(r.status, 502);
  assert.ok(!r.text.includes(FOOD_KEY));
  globalThis.fetch = async () => { throw new Error("down"); };
  assert.equal((await foods("?q=banana")).status, 502);
});

test("GET /foods respects the optional client token", async () => {
  stubUpstream(() => upstreamJSON({ foods: [] }));
  const e = env({ FDC_API_KEY: FOOD_KEY, CLIENT_TOKEN: "t" });
  assert.equal((await foods("?q=banana", e)).status, 403);
  assert.equal((await foods("?q=banana", e, { "x-wt-client": "t" })).status, 200);
});

test("foods without an energy value are skipped, other energy numbers are used", () => {
  assert.equal(toFood({ fdcId: 1, description: "Salt", foodNutrients: [] }), null);
  assert.equal(toFood(null), null);
  assert.equal(toFood({ ...banana, foodNutrients: [{ nutrientId: 2047, value: 98 }] }).calories, 98);
  assert.equal(toFood({ ...spread, servingSize: 240, servingSizeUnit: "ml", householdServingFullText: "" }).serving, "240 ml");
});
