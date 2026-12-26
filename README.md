# WellTogether

A health and wellness companion for iPhone and iPad — track workouts, nutrition, water, sleep and mood, set goals,
earn badges, and stay motivated with friends. Built with **SwiftUI** for the IT8108 Mobile Programming group project
(Section 05 · Group 04), following the team's design document and hi-fi Figma prototype.

| | |
|---|---|
| Platform | iOS / iPadOS **26+**, iPhone and iPad (adaptive), light and dark mode |
| Language / UI | Swift 5 mode, SwiftUI, `@Observable`, `NavigationStack` |
| Architecture | **MVVM** (View → ViewModel → Store / Repository) |
| Backend | Firebase **Spark (free)**: Authentication + Firestore · Cloudinary **free** for photos |
| Online services | wger (exercises) · USDA FoodData Central (foods) · OpenRouter free models (AI), the last two through our own free Cloudflare Worker |
| Cost | **0** — no Blaze plan, no Cloud Functions, no signed uploads, no paid services |
| Tools | Xcode 26.2 or newer (campus Macs: Xcode 27) |

## Run it

1. Clone the repo on a Mac and open **`WellTogether.xcodeproj`**.
2. Wait for Xcode to resolve the Swift package (Firebase). It needs internet the first time.
3. Select the **WellTogether** scheme and an **iPhone** or **iPad** simulator (iOS 26+), then press **Run** (⌘R).
4. First time only: **WellTogether target → Signing & Capabilities → Team** — choose your personal team (needed to build for a real device; the Simulator doesn't need it).

5. **Online (the real app):** put the group's `GoogleService-Info.plist` and `Cloudinary.plist` in `WellTogether/Config/`. They are
   shared privately and never committed. Data is then saved in Firebase and shared between devices.

Without those two files the app still builds and runs in **demo mode**: sample data on the device, nothing is sent anywhere.
Demo mode accounts: `member@`, `coach@`, `advisor@`, `admin@` `welltogether.app`, password `welltogether`.
**Settings → Developer tools** (demo mode only) switches role, jumps to any screen and resets the sample data.

## Features

| Feature | Folders | Owner |
|---------|---------|-------|
| Account, profile & analytics | 1, 12 | Ali |
| Personalized recommendations & AI wellness assistant (advanced feature) | 9 | Ali |
| Workout tracking | 2 | Amjad |
| Nutrition & wellness goals | 3, 4 | Amjad |
| Community & social feed | 6, 7 | Sayed |
| Coach & advisor feedback | 10 | Sayed |
| Challenges & badges | 5, 8 | Hussain |
| Admin moderation | 11 | Hussain |

Additional features, separate from the 8 above:

| Additional feature | Source | Developer |
|---|---|---|
| Online exercise library | wger | Amjad |
| Online food database | USDA FoodData Central | Amjad |

See [`docs/TEAM_GUIDE.md`](docs/TEAM_GUIDE.md).

## Libraries and services

| Library or service | Used for | Source |
|---|---|---|
| Firebase iOS SDK | Login and database (Swift Package Manager) | [github.com/firebase/firebase-ios-sdk](https://github.com/firebase/firebase-ios-sdk) |
| Cloudinary Upload API | Stores profile, post and group photos | [cloudinary.com](https://cloudinary.com) |
| wger API | Online exercises, pictures and steps (Creative Commons, author shown in the app) | [wger.de](https://wger.de) |
| USDA FoodData Central API | Online food search | [fdc.nal.usda.gov](https://fdc.nal.usda.gov) |
| OpenRouter API (free models) | AI wellness assistant | [openrouter.ai](https://openrouter.ai) |
| Cloudflare Workers | Our server that hides the API keys | [workers.cloudflare.com](https://workers.cloudflare.com) |
| free-exercise-db | Public-domain photos of built-in exercises | [github.com/yuhonas/free-exercise-db](https://github.com/yuhonas/free-exercise-db) |

Firebase is the only package inside the app. The others are called over the internet.

## Project layout

```
WellTogether/
  App/          @main app, splash, AppEnvironment (all stores), BackendConfig, AppConfig
  Core/         Theme · Components · Navigation (Router, Route) · Models · Services · Cloud (Firebase)
  Features/     01…12, each with Views/, a *Route.swift, a store and (where needed) ViewModels
  Assets.xcassets   app icon, accent colour, launch logo
backend/        Firestore rules + tests, admin and demo data scripts, ai-proxy/ (Cloudflare Worker)
docs/           ARCHITECTURE.md · BACKEND_SETUP.md · TEAM_GUIDE.md
tools/          make_xcodeproj.py (regenerates the .xcodeproj if it ever gets corrupted)
config-examples/  templates for the two local config files (the real ones are git-ignored)
```

## Architecture in one paragraph

Views only lay things out. Form logic and validation live in `@Observable @MainActor` **view models**
(e.g. `CreateGoalViewModel`, `EditProfileViewModel`, `AvatarUploadViewModel`). Data lives in `@Observable` **stores**
(`WellnessStore`, `ProfileStore` …) created once in `AppEnvironment` and read through `@Environment`. Navigation is a single
`Router` with one stack per tab and one `Route` enum, so any screen can open any other without importing it.
Online, one `…CloudSync` class per feature keeps its stores and Firestore in step, so screens never talk to Firebase
(`docs/ARCHITECTURE.md`). `UserDefaults` holds only preferences and unfinished drafts. The app is dark-first (charcoal, hot orange for actions, volt lime for progress) and fully
supports light mode and iPad (content is centred at a readable width, grids adapt).

## Setting up the backend (once, by the owner)

Follow [`docs/BACKEND_SETUP.md`](docs/BACKEND_SETUP.md): Firebase login and database, security rules, Cloudinary preset, the food
search key, roles and demo data.

**Never commit** those two plists, service-account JSON, or any API secret — `.gitignore` blocks them and the app never needs a secret.
Roles (coach, advisor, admin) can only be granted by an administrator running `backend/scripts/set-role.mjs` with their own credentials;
a signed-in user cannot give themselves a role (enforced by Firestore Security Rules).

## Photos (Cloudinary, free plan)

Members can add a profile photo, a photo on a post and a group picture. The app checks the image type from its **content**, shrinks it to
1024 px, re-saves it as JPEG (this removes location data), uploads it directly to Cloudinary with an **unsigned preset**
(restricted to JPG, with an incoming transformation that caps the size), and stores only the returned `secure_url` in the database.
Design-document note: the document says "no file is uploaded"; the group chose to add real uploads. The avatar symbols from
the document are still available.

## Design notes and known limits

* **Hi-fi Figma is the visual reference.** Where Figma and the document differ we followed Figma and kept the document's behaviour
  (e.g. Create Goal shows Water/Sleep chips but explains they are default goals; Settings has all six notification categories).
* The AI Wellness Assistant uses free models through our Worker (`backend/ai-proxy`), which keeps the key out of the app. When the free
  limit is reached or there is no internet, simple built-in answers are shown instead.
* The app works offline: changes are saved on the device and sent when the connection returns.
* No push notifications (they need a paid developer account / server). Notifications are in-app plus free local reminders.
* Firestore rules cannot do rate-limiting or server-side business logic; badges and logs are client-trusted (university scope).
  See "Accepted limitations" in `docs/ARCHITECTURE.md`.

## Accessibility & quality

Dynamic Type friendly layouts, VoiceOver labels on icon-only controls, 44 pt tap targets, light and dark mode, reduced-motion
aware splash, no information conveyed by colour alone.

## Team

Section 05 · Group 04: Ali Hussain (account, profile and analytics; recommendations and AI; project foundation), Amjad Hussain (workouts;
nutrition and goals), Sayed Hadi (community and social; coach and advisor feedback), Hussain Ibrahim (challenges and badges; admin).
