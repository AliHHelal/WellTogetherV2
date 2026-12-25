# Backend setup (Firebase Spark + Cloudinary free) — zero cost

Everything here works **without a credit card**. Never click "Upgrade", never add a billing account, and never enable
Cloud Functions or Cloud Storage for Firebase (both require the paid Blaze plan).

Commands are for a terminal inside the `backend/` folder. You need Node 20+ and, for the emulator, JDK 21+.

## 1. One-time Firebase console setup (you, in the browser)

1. Firebase console → your project `welltogether-e7f3f` → confirm the plan says **Spark**.
2. **Build → Authentication → Sign-in method** → enable **Email/Password**.
3. **Build → Firestore Database → Create database** → *default* database, **production mode**, pick a region. Do not create extra
   named databases (only the default one gets the free quota). The region cannot be changed later.
   If the console ever asks for billing for an option, pick another option.
4. Do **not** open *Storage* or *Functions*.

## 2. Log the Firebase CLI in (you — I never see your credentials)

```powershell
cd backend
npm install
npx firebase login            # opens your browser; sign in with your Google account
npx firebase use welltogether-e7f3f
```

## 3. Deploy the security rules (free on Spark)

```powershell
npx firebase deploy --only firestore:rules,firestore:indexes
```

## 4. Test the rules locally (emulator, no network cost)

```powershell
npm run test:rules
```
All tests must pass before deploying. (The first run downloads the emulator jar.)

## 5. Day-to-day development against the emulator

```powershell
# terminal 1 — leave running (Emulator UI: http://127.0.0.1:4000)
npm run emulators

# terminal 2 — demo accounts and sample data in the EMULATOR
$env:FIRESTORE_EMULATOR_HOST="127.0.0.1:8085"
$env:FIREBASE_AUTH_EMULATOR_HOST="127.0.0.1:9099"
$env:DEMO_PASSWORD="<choose one>"
npm run seed-demo
```
In Xcode: *Product → Scheme → Edit Scheme → Run → Arguments → Environment Variables*, tick `WT_USE_EMULATOR = 1`.
Tick `WT_DATA_SOURCE = demo` to use the sample data on the device instead of Firebase.

## 6. Roles and demo data on the REAL project (you run these yourself)

The Admin SDK needs credentials that stay on your machine. **Pick one** (never commit either):

* **Service-account key:** Firebase console → ⚙ Project settings → Service accounts → *Generate new private key*.
  Save it as `backend/secrets/serviceAccount.json` (that folder is git-ignored), then
  `$env:GOOGLE_APPLICATION_CREDENTIALS="$PWD\secrets\serviceAccount.json"`. Delete the key after the demo.
* **Your Google login (no key file):** install the gcloud CLI, then `gcloud auth application-default login`.

Each script asks you to type the project id before it changes anything.

```powershell
$env:DEMO_PASSWORD="<choose one>"                     # at least 8 characters, with a letter and a number
npm run seed-demo                                     # 7 demo accounts (all roles) with a week of data; safe to run again
```
Run `seed-demo` again on the morning of the demo: it moves the dates to the current week and reopens the sample report.

For your own accounts (log in to the app once first):

```powershell
node scripts/set-role.mjs you@example.com admin
node scripts/set-role.mjs coach@example.com fitnessCoach
node scripts/set-role.mjs adviser@example.com advisor
node scripts/assign-staff.mjs coach@example.com member@example.com   # that coach now sees that member's training
```
Roles are Auth *custom claims*. A user sees a new role after signing out and in again.

## 6b. Food search key (Cloudflare Worker)

The food database needs a free key from https://fdc.nal.usda.gov/api-key-signup. It is stored only in our Worker, never in the app.

```powershell
cd ai-proxy
npx wrangler secret put FDC_API_KEY
npx wrangler deploy
```
The exercise library (wger.de) needs no key.

## 7. Cloudinary upload preset (you, in the Cloudinary console)

Settings → Upload → Upload presets → **WellTogether** → set exactly:

| Setting | Value | Why |
|---|---|---|
| Signing mode | **Unsigned** | no API secret in the app |
| Folder (asset folder) | `welltogether` | keeps uploads in one place |
| Allowed formats | `jpg` | the app always converts to JPEG; blocks PNG/SVG/PDF/etc. |
| Incoming transformation | `c_limit,w_1024,h_1024/q_auto` | at most 1024 px, whole picture kept (posts are not square), compressed |
| Unique filename | on | no name collisions |
| Overwrite | off | unsigned uploads cannot overwrite anyway |
| Tags | `welltogether` | find/clean up app uploads quickly |
| Eager transformations, auto-tagging, moderation | none | each one spends your 25 monthly credits |

Also recommended: Settings → Security → turn on **Strict transformations** so nobody can generate arbitrary transformed
copies of your images by editing URLs (the app only uses the plain `secure_url`). Check the label in your console.

Then verify the preset really enforces this (creates a few tiny test assets; no secret needed):

```powershell
npm run verify:cloudinary
```
Delete the test assets it lists from the Cloudinary Media Library afterwards.

## What must never be committed

`GoogleService-Info.plist`, `Cloudinary.plist`, service-account JSON, `.env` files, and the Cloudinary **API secret**
(the app never needs it). All are in `.gitignore`. Before every push: `git status` and `git diff --cached --stat`.
