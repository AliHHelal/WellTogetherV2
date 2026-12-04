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

# terminal 2 — seed the catalogues into the EMULATOR
$env:FIRESTORE_EMULATOR_HOST="127.0.0.1:8085"
$env:FIREBASE_AUTH_EMULATOR_HOST="127.0.0.1:9099"
npm run seed
```
In Xcode: *Product → Scheme → Edit Scheme → Run → Arguments → Environment Variables* add
`WT_USE_EMULATOR = 1` (and `WT_DATA_SOURCE = firestore` once a feature has been wired).
Without these the app uses the in-app demo data and never touches your real project.

## 6. Admin tasks on the REAL project (you run these yourself)

The Admin SDK needs credentials that stay on your machine. **Pick one** (never commit either):

* **Your Google login (no key file):** install the gcloud CLI, then `gcloud auth application-default login`.
* **Service-account key:** Firebase console → ⚙ Project settings → Service accounts → *Generate new private key*.
  Save it as `backend/secrets/serviceAccount.json` (that folder is git-ignored), then
  `$env:GOOGLE_APPLICATION_CREDENTIALS="$PWD\secrets\serviceAccount.json"`.

```powershell
npm run seed                                          # exercise + food catalogues (asks you to type the project id)
node scripts/set-role.mjs you@example.com admin       # the account must have signed up in the app first
node scripts/set-role.mjs coach@example.com fitnessCoach
node scripts/set-role.mjs adviser@example.com advisor
node scripts/assign-staff.mjs coach@example.com member@example.com   # lets that coach see that member's workouts
```
Roles are Auth *custom claims*. A user sees a new role after signing out and in again.

## 7. Cloudinary upload preset (you, in the Cloudinary console)

Settings → Upload → Upload presets → **WellTogether** → set exactly:

| Setting | Value | Why |
|---|---|---|
| Signing mode | **Unsigned** | no API secret in the app |
| Folder (asset folder) | `welltogether/avatars` | keeps uploads in one place |
| Allowed formats | `jpg` | the app always converts to JPEG; blocks PNG/SVG/PDF/etc. |
| Incoming transformation | `c_fill,g_auto,w_512,h_512/q_auto` | square avatar, max 512 px, compressed — caps storage |
| Unique filename | on | no name collisions |
| Overwrite | off | unsigned uploads cannot overwrite anyway |
| Tags | `welltogether-avatar` | find/clean up app uploads quickly |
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
