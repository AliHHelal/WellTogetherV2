# WellTogether — backend architecture (zero-cost)

**Constraint:** Firebase **Spark** plan only, Cloudinary **Free** plan, no credit card, no Cloud Functions.

```
View ─▶ ViewModel (@Observable, @MainActor) ─▶ Repository protocol ─▶ Demo…Repository (temporary fallback)
                                                                   └▶ Firestore…Repository / Auth / Cloudinary
```

* `BackendConfig.dataSource` picks `.demo` (in-app seed data) or `.firestore`. The default stays `.demo` until Firestore is tested;
  then the demo repositories and seeds are deleted and the same data lives in Firestore (seed script).
* No `GoogleService-Info.plist` (git-ignored) ⇒ the app still builds and runs in demo mode.
* Development uses the Firebase Emulator Suite (`WT_USE_EMULATOR=1`), so day-to-day work spends none of the 50k reads / 20k writes per day.

## Data model (Firestore, default database)

| Path | Who can do what |
|---|---|
| `users/{uid}` (+ `goals`, `checkIns`, `workouts`, `meals`, `badges`, `notifications`, `preferences`) | owner read/write; assigned coach reads `workouts`; assigned advisor reads `meals`, `checkIns`, `goals`; admin reads only the top-level user doc |
| `publicProfiles/{uid}` | any signed-in user reads; owner writes; `avatar.url` must be on our Cloudinary cloud |
| `friendRequests/{from_to}`, `friendships/{a_b}` | sender creates; recipient accepts; friendship created in the same batch as the acceptance |
| `assignments/{staff_member}` | admin only (script/console) |
| `feedback`, `reports`, `moderationAudit` | staff / reporter / admin as in `firestore.rules` (audit log is append-only) |
| `exercises`, `foods`, `catalogMeta` | read-only for clients; seeded by `backend/scripts/seed.mjs` |

## Roles

Auth **custom claim** `role` ∈ `member | fitnessCoach | advisor | admin` (missing = member). Only `backend/scripts/set-role.mjs`
(Admin SDK, run locally by the project owner with credentials kept outside git) can set it. No client-writable field carries a role.

## Cloudinary

Unsigned preset `WellTogether`; the app sends only `upload_preset` + `file`. Formats, transformation and folder are enforced by the
preset, the client validates type/size/dimensions and re-encodes to a ≤1024 px JPEG (strips EXIF/GPS). Firestore stores `secure_url` + `public_id`.

## Accepted limitations (no server)

* Rules can validate identity and shape, not business logic or rate limits: a modified client can award itself badges or edit its own logs.
* Any signed-in user can drop a validated notification into another user's inbox (spam possible, reading is not).
* The unsigned preset name ships in the app: anyone who finds it can upload JPEGs within the preset's limits until the free credits run out.
  Unsigned clients cannot overwrite or delete, so replaced avatars and removed content stay in Cloudinary until deleted in its console.
* Quotas are shared by everyone using the project; exceeding them shuts the service until reset. Daily quotas reset around midnight Pacific
  (≈ 11:00 in Bahrain in winter).
* Role changes need someone to run the admin script; users pick them up after their ID token refreshes.
* No push notifications (needs a server); in-app inbox + local notifications only.
* The AI Wellness Assistant is stubbed.

## Open items when Feature 12 moves to Firestore (Stage 5)

* `UserProfile.username` (Edit Profile / My Profile show `@handle`) is not in `users/{uid}` or `publicProfiles/{uid}` rules yet —
  add `username` to the `hasOnly` lists (and a uniqueness approach: a `usernames/{name}` doc created in the same batch) before wiring it.
* `AppSettings.notifyWorkoutReminders` is local only (it schedules a free local notification); the other notification flags are stored
  in `users/{uid}/preferences`.
