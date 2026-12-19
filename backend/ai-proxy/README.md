# WellTogether AI proxy (Feature 9 · Ali Hussain)

A Cloudflare Worker on the **free plan** that sits between the iOS app and **OpenRouter free models**.
The OpenRouter API key exists only as a Worker secret: it is never in the app or in Git.

```
AIAssistantView → RecommendationStore.send() → RemoteAssistantService → POST /chat → this Worker → OpenRouter
                                                └ MockAssistantService (no URL set, offline, busy, or bad reply)
```

## API

| Request | Response |
|---|---|
| `GET /health` | `200 {"ok":true}` |
| `POST /chat {"message": "...", "context": "..."}` | `200 {"reply": "..."}` |
| message missing / over 500 characters, bad JSON | `400` |
| wrong `x-wt-client` header (only if `CLIENT_TOKEN` is set) | `403` |
| body over 4 KB | `413` |
| OpenRouter rate limit | `429 {"error":"busy"}` |
| key not set | `500 {"error":"not_configured"}` |
| OpenRouter error, unreachable, or empty reply | `502` |

`context` (optional, up to 120 characters) is the title of the suggestion the member is asking about.
The Worker adds the system prompt: general, non-medical wellness tips only; no diagnosis, medication or dosage;
pain, injury, eating problems, mental-health crises and emergencies are sent to a professional or local
emergency services; at most 120 words, plain text.

## Test (no account needed)

```powershell
cd backend\ai-proxy
npm install
npm test
```

The tests replace `fetch` with a stub, so they never call OpenRouter and need no key.

## Deploy (free Cloudflare account + free OpenRouter key)

```powershell
cd backend\ai-proxy
npx wrangler login
npx wrangler secret put OPENROUTER_API_KEY
npx wrangler deploy
```

Then put the printed `https://welltogether-ai.<subdomain>.workers.dev` URL in `AppConfig.aiProxyURL`.
That URL is not a secret.

Optional: `npx wrangler secret put CLIENT_TOKEN` and the same value in `AppConfig.aiClientToken`.
It ships inside the app, so it only stops casual scanners; it is not real authentication.

## Limits (free tiers)

- OpenRouter free models: 20 requests a minute and 50 a day for the **whole account**, so every user of the app shares them.
- The app adds its own cap of 20 messages per device per day.
- `openrouter/free` picks whichever free model is available, so wording and quality vary.
- When any limit is hit, or the Worker is unreachable, the app falls back to the built-in mock replies.
