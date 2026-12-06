# WellTogether

A health and wellness companion for iPhone and iPad — track workouts, nutrition, water, sleep and mood, set goals,
earn badges, and stay motivated with friends. Built with **SwiftUI** for the IT8108 Mobile Programming group project
(Section 05 · Group 04), following the team's design document and hi-fi Figma prototype.

| | |
|---|---|
| Platform | iOS / iPadOS **26+**, iPhone and iPad (adaptive), light and dark mode |
| Language / UI | Swift 5 mode, SwiftUI, `@Observable`, `NavigationStack` |
| Architecture | **MVVM** (View → ViewModel → Store / Repository) |
| Backend | Firebase **Spark (free)** — Auth + Firestore · Cloudinary **free** for profile photos |
| Cost | **0** — no Blaze plan, no Cloud Functions, no signed uploads, no paid services |
| Tools | Xcode 26.2 or newer (campus Macs: Xcode 27) |

## Run it (2 minutes, no accounts needed)

1. Clone the repo on a Mac and open **`WellTogether.xcodeproj`**.
2. Wait for Xcode to resolve the Swift package (Firebase). It needs internet the first time.
3. Select the **WellTogether** scheme and an **iPhone** or **iPad** simulator (iOS 26+), then press **Run** (⌘R).
4. First time only: **WellTogether target → Signing & Capabilities → Team** — choose your personal team (needed to build for a real device; the Simulator doesn't need it).

Without any config files the app runs in **demo mode** on realistic built-in test data, so every screen works immediately.
Demo mode skips sign-in and opens as a member (`AppConfig.bypassAuth`). **Settings → Developer tools** switches between
member / coach / advisor / admin, jumps to any screen, and resets the demo data.

Demo accounts (used by the Login screen once it is built): `member@`, `coach@`, `advisor@`, `admin@` `welltogether.app`,
password `welltogether`.

## Features

| # | Feature | Status |
|---|---------|--------|
| 1 | Authentication & onboarding | Built — Sayed |
| 2 | Workout tracking | Built — Amjad |
| 3 | **Wellness goals** (water, sleep, mood, custom goals, daily check-in, history) | **built — Ali** |
| 4 | Nutrition logging | skeleton — Amjad |
| 5 | Friend challenges | Built — Hussain |
| 6 | Community groups | skeleton — Hussain |
| 7 | Progress sharing & friends | skeleton — Sayed |
| 8 | **Achievement badges** (rule-based, with progress and history) | ** skeleton— Ali** |
| 9 | **Recommendations & AI Wellness Assistant** (explainable, non-medical) | ** skeleton— Ali** (assistant is a free, offline stub) |
| 10 | Coach & advisor feedback | skeleton — Sayed |
| 11 | Admin moderation | skeleton — Hussain |
| 12 | **Home, profile, settings, notifications, analytics, friend search & requests** | **skeleton — Ali** |

Every skeleton file contains the design-document spec for its screen. See [`docs/TEAM_GUIDE.md`](docs/TEAM_GUIDE.md).

## Project layout

```
WellTogether/
  App/          @main app, splash, AppEnvironment (all stores), BackendConfig, AppConfig
  Core/         Theme · Components · Navigation (Router, Route) · Models · Services
  Features/     01…12, each with Views/, a *Route.swift, a store and (where needed) ViewModels
  Assets.xcassets   app icon, accent colour, launch logo
backend/        Firestore rules + tests, seed scripts, admin scripts (Node, free tools only)
docs/           ARCHITECTURE.md · BACKEND_SETUP.md · TEAM_GUIDE.md
tools/          make_xcodeproj.py (regenerates the .xcodeproj if it ever gets corrupted)
config-examples/  templates for the two local config files (the real ones are git-ignored)
```

## Architecture in one paragraph

Views only lay things out. Form logic and validation live in `@Observable @MainActor` **view models**
(e.g. `CreateGoalViewModel`, `EditProfileViewModel`, `AvatarUploadViewModel`). Data lives in `@Observable` **stores**
(`WellnessStore`, `ProfileStore` …) created once in `AppEnvironment` and read through `@Environment`. Navigation is a single
`Router` with one stack per tab and one `Route` enum, so any screen can open any other without importing it.
Stores persist to `UserDefaults` in demo mode; with Firebase turned on they sit behind repository protocols
(`docs/ARCHITECTURE.md`). The app is dark-first (charcoal, hot orange for actions, volt lime for progress) and fully
supports light mode and iPad (content is centred at a readable width, grids adapt).

## Optional: use the real backend (Firebase + Cloudinary)

Not needed to run or demo the app. Follow [`docs/BACKEND_SETUP.md`](docs/BACKEND_SETUP.md):

1. Create a free Firebase project (Spark plan), enable Email/Password, deploy `backend/firestore.rules`.
2. Copy `config-examples/GoogleService-Info.plist.example` → `WellTogether/Config/GoogleService-Info.plist` and fill in your values.
3. Copy `config-examples/Cloudinary.plist.example` → `WellTogether/Config/Cloudinary.plist` (cloud name + **unsigned** preset name only).
4. In the scheme's environment variables, tick `WT_DATA_SOURCE = firestore` (and `WT_USE_EMULATOR = 1` to use the local Emulator Suite).

**Never commit** those two plists, service-account JSON, or any API secret — `.gitignore` blocks them and the app never needs a secret.
Roles (coach, advisor, admin) can only be granted by an administrator running `backend/scripts/set-role.mjs` with their own credentials;
a signed-in user cannot give themselves a role (enforced by Firestore Security Rules).

## Profile photos (Cloudinary, free plan)

Edit Profile → *Change photo or avatar* → *Choose photo*. The app checks the image type from its **content**, shrinks it to
1024 px, re-saves it as JPEG (this removes location data), uploads it directly to Cloudinary with an **unsigned preset**
(restricted to JPG, with an incoming transformation that caps the size), and stores only the returned `secure_url` on the member's profile.
Design-document note: the document says "no file is uploaded"; the group chose to add real uploads. The avatar symbols from
the document are still available.

## Design notes and known limits

* **Hi-fi Figma is the visual reference.** Where Figma and the document differ we followed Figma and kept the document's behaviour
  (e.g. Create Goal shows Water/Sleep chips but explains they are default goals; Settings has all six notification categories).
* The AI Wellness Assistant is a **local rule-based stub** (`MockAssistantService`) — no live AI, no keys, no cost.
  A real model can be plugged in behind `AssistantService` later; it must stay free.
* No push notifications (they need a paid developer account / server). Notifications are in-app plus free local reminders.
* Firestore rules cannot do rate-limiting or server-side business logic; badges and logs are client-trusted (university scope).
  See "Accepted limitations" in `docs/ARCHITECTURE.md`.

## Accessibility & quality

Dynamic Type friendly layouts, VoiceOver labels on icon-only controls, 44 pt tap targets, light and dark mode, reduced-motion
aware splash, no information conveyed by colour alone.

## Team

Section 05 · Group 04 — Ali Hussain (features 3, 8, 9, 12 and the project foundation), Sayed (1, 7, 10), Amjad (2, 4, 9),
Hussain (5, 6, 11).
