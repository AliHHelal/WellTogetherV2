# WellTogether — backend architecture (zero-cost)

**Constraint:** Firebase **Spark** plan only, Cloudinary **Free** plan, no credit card, no Cloud Functions.

```
View ─▶ ViewModel (@Observable, @MainActor) ─▶ Store (@Observable) ◀─▶ …CloudSync ◀─▶ CloudDatabase ─▶ Firestore
                                                                        AuthService ─▶ Firebase Authentication
```

* **Views, view models and stores don't know about Firebase.** A change in a store appears on screen at once; the feature's `CloudSync`
  sends it. When something changes in the database, `CloudSync` puts it in the store.
* `Core/Cloud`: `CloudDatabase` and `AuthService` are protocols. Only `FirestoreDatabase` and `FirebaseAuthService` import Firebase.
* `AppModel` gives every person who logs in new, empty stores, so nobody sees the previous person's data.
* Inside the app the signed-in person has the id `me`; `CloudContext` translates it to the real id and back.
* `BackendConfig.dataSource` is `.firestore` when `GoogleService-Info.plist` is in the build, otherwise `.demo` (sample data on the device).
* Firestore keeps its own copy on the device, so the app works offline and sends changes later.

## Data model (Firestore, default database)

| Path | Who can do what |
|---|---|
| `users/{uid}` | owner reads and writes; admin reads. Nobody can write `role` |
| `users/{uid}/` `workouts` `routines` `schedule` | owner; assigned coach reads, and adds plans |
| `users/{uid}/` `meals` `foods` `goals` `checkIns` | owner; assigned advisor reads |
| `users/{uid}/` `exercises` `activity` `badges` `preferences` | owner. Coach reads the weekly target, advisor reads and sets the nutrition targets |
| `users/{uid}/notifications` | owner; others can only add one, unless they are blocked |
| `publicProfiles/{uid}` | everyone signed in reads; owner writes |
| `friendRequests/{from_to}`, `friendships/{a_b}` | the two people; only the person who was asked can accept |
| `posts`, `groups/{id}/posts` | public, the author's friends, or the group's members; people change only their own post, like and comment |
| `groups`, `groupRequests` | everyone signed in sees groups; the host manages them; private groups need the host |
| `challenges` | participants and invited people; each person changes only their own total |
| `assignments`, `feedback` | the member and their coach or advisor |
| `reports`, `moderationAudit`, `suspensions`, `removedContent` | members report; only admins decide; decisions can't be changed. A suspended member can't post |

`firestore.rules` is the full definition, and `npm run test:rules` checks it.

## Roles

Auth **custom claim** `role` ∈ `member | fitnessCoach | advisor | admin` (missing = member). Only `backend/scripts/set-role.mjs`
(Admin SDK, run locally by the project owner with credentials kept outside git) can set it. No client-writable field carries a role.

## Cloudinary

Unsigned preset `WellTogether`; the app sends only `upload_preset` + `file`. Formats, size and folder are enforced by the
preset, the client validates type/size/dimensions and re-encodes to a ≤1024 px JPEG (strips EXIF/GPS). Firestore stores the picture's address.

## Online services

| Service | Used for | Key |
|---|---|---|
| wger.de | exercise search (`ExerciseLibraryService`) | none |
| USDA FoodData Central | food search (`FoodLibraryService`) through `backend/ai-proxy` | Worker secret `FDC_API_KEY` |
| OpenRouter free models | AI assistant through `backend/ai-proxy` | Worker secret `OPENROUTER_API_KEY` |

## Accepted limitations (no server)

* Rules can validate identity and shape, not business logic or rate limits: a modified client can award itself badges or edit its own logs.
* Any signed-in user can drop a validated notification into another user's inbox (spam possible, reading is not).
* The unsigned preset name ships in the app: anyone who finds it can upload JPEGs within the preset's limits until the free credits run out.
  Unsigned clients cannot overwrite or delete, so replaced avatars and removed content stay in Cloudinary until deleted in its console.
* Quotas are shared by everyone using the project; exceeding them shuts the service until reset. Daily quotas reset around midnight Pacific
  (≈ 11:00 in Bahrain in winter).
* Role changes need someone to run the admin script; users pick them up after their ID token refreshes.
* No push notifications (needs a server); in-app inbox + local notifications only.
* Usernames are not guaranteed to be unique.
* The AI assistant and food search depend on free limits; the app says so and keeps working when they are reached.
