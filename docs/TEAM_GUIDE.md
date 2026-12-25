# WellTogether — Team Guide

How to build your screens without stepping on each other. Read this once, then open your feature folder.

## Who owns what

Since Sprint 4 there are **8 features, two per member**. Folder names did not change, so nothing had to move.

| Feature | Owner | Folders |
|---------|-------|---------|
| Account, Profile & Analytics | Ali | `Features/01_Authentication`, `Features/12_ProfileSettings` |
| Recommendations & AI Assistant | Ali | `Features/09_Recommendations` |
| Workout Tracking | Amjad | `Features/02_WorkoutTracking` |
| Nutrition & Wellness Goals | Amjad | `Features/03_WellnessGoals`, `Features/04_NutritionLogging` |
| Community & Social Feed | Sayed | `Features/06_CommunityGroups`, `Features/07_ProgressSharing` |
| Coach & Advisor Feedback | Sayed | `Features/10_CoachAdvisorFeedback` |
| Challenges & Badges | Hussain | `Features/05_FriendChallenges`, `Features/08_AchievementBadges` |
| Admin Moderation | Hussain | `Features/11_AdminModeration` |

### Shared code (agree before changing it)

These live in `Core/` because more than one feature uses them. Read them with `@Environment(X.self)`.

| What | Use it for |
|------|------------|
| `PlanStore` | Reusable routines and planned workouts. Amjad builds the screens, a coach (Sayed) or the AI (Ali) can add a routine |
| `ActivityStore` | Steps and active minutes, typed in by the member. Amjad builds the form; challenges, badges and analytics read it |
| `BlockStore` | Blocked people. Sayed builds the buttons; hide a blocked person in **every** list of people |
| `env.weeklySummary` | Totals for the last 7 days. Only `promptText` may go to the AI, and only if the member turned that on |
| `nutrition.setTargets(_:by:)` | Daily calorie and macro targets, from the member or their advisor |
| `moderation.activeSuspension(for:)`, `liftSuspension(…)` | `RootView` shows Account Suspended while a suspension runs |
| `Report.reporterID` | Only to tell the reporter the outcome. **Never show it to anyone** |

New notification kinds: `.postActivity` (target = post id), `.planUpdate` (target = routine id, or none for nutrition
targets), `.accountNotice` (no target). A notification with the same kind, target **and title** is only added once, so put
the person's name in the title ("Sara commented on your post").

**Deleting** anything asks first with `WTConfirmDialog`. Every list needs an **empty state**, and every failed save a message.

Every screen of yours already exists as a file in `Features/<yours>/Views/` with the design-document spec in its header
comment and a `ScreenPlaceholder` body. **Replace the placeholder; keep the struct name and its initialiser** so routing keeps working.
The finished screens in the other folders are the best examples to copy from.

## The five-minute tour

```
WellTogether/
  App/            entry point, AppEnvironment (all stores), BackendConfig, Splash
  Core/
    Theme/        colours, spacing, fonts, glass effect         ← use these, never raw hex
    Components/   WTScreen, WTCard, buttons, fields, chips…     ← build screens from these
    Navigation/   Route (all screens), Router, tab bar
    Models/       models shared by several features
    Services/     Persistence, reminders, Cloudinary upload
  Features/NN_…/  YOUR screens, your store, your *Route.swift
```

### 1. A screen is `WTScreen` + components

```swift
struct MyScreen: View {
    @Environment(WellnessStore.self) private var wellness   // data comes from stores
    @Environment(Router.self) private var router            // navigation

    var body: some View {
        WTScreen(title: "My Screen") {
            WTCard { Text("Hello").foregroundStyle(WTColor.textPrimary) }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save") { … }          // ONE orange button per screen
                SecondaryButton(title: "Cancel") { router.pop() }
            }
        }
        .wtBackPill("Previous Screen")                      // the glass back button from the design
    }
}
```

### 2. Navigation

```swift
router.push(.wellness(.createGoal))                  // forward
router.pop()                                         // back
router.popTo(.achievements(.dashboard))              // back to a screen already in the stack
router.openTab(.workout)                             // switch tab
```

Adding a screen: add a `case` to **your** `*Route.swift`, show the view in its `destination`, add an example to `samples`
(it appears in Profile → Settings → Developer menu so anyone can jump to your screen). You never edit `Route.swift`.

### 3. MVVM: where code goes

| Layer | Does | Example |
|-------|------|---------|
| **View** | layout, binds to fields, calls methods | `CreateGoalView` |
| **ViewModel** (`@Observable`, `@MainActor`) | form state, validation, "build the thing to save" | `CreateGoalViewModel` |
| **Store** (`@Observable`) | the data + its rules; read by many screens | `WellnessStore` |
| **CloudSync** | keeps the store and Firestore in step (see `docs/ARCHITECTURE.md`) | `ChallengeCloudSync` |

Rules of thumb:
* A view should not parse text, validate, or compute totals — put that in a view model or the store.
* Pass the store INTO the view-model method (`vm.save(into: wellness)`); no globals, easy to test.
* `@Observable` classes can't use `didSet` — expose a method (`setCategory(_:)`) instead.
* Forms edit a **copy** (`EditProfileViewModel.draft`) and write it back only on Save.

### 4. Look & feel rules (from the Figma design system)

* **Orange** is the only filled button colour, one primary button per screen. **Lime** = progress / achievements, never buttons.
  **Blue** = wellness, **violet** = coach / advisor / AI.
* Use `WTColor`, `WTSpace`, `WTRadius`, `.wtTitle()`, `.wtSectionLabel()`, `.wtSecondaryText()`. No hard-coded colours.
* Glass surfaces: `WTCard`, `.wtGlass()`. Don't stack glass on glass.
* Every tappable thing ≥ 44 pt. Add `.accessibilityLabel` to icon-only buttons.
* Must work in **light and dark mode** and on **iPhone and iPad**: use `WTScreen` (it centres content on iPad), `LazyVGrid(.adaptive(...))`
  for grids, no fixed widths. Check with Xcode previews in both modes.
* Medical wording: suggestions are general and non-medical; never ask for diagnoses.

### 5. Things other features expect from you

* After something worked and the screen closes: `router.confirm("Goal saved")`.
* After saving something that can unlock a badge (workout, post, joining a group, meal…) call `env.refreshBadges()`
  (`@Environment(AppEnvironment.self) private var env`).
* To notify a member: `notifications.add(AppNotification(kind: .challengeUpdate, title: "…", body: "…", targetID: id))`.
  Add a new `NotificationKind` only if you also add its icon and routing (`AppNotification.destination`).
* To let a member share something: push `.social(.createPost(draft: PostDraft(text: "…", attachedBadgeID: id)))`.
* Amounts are stored in **ml** and **kg**; show them with `settings.volumeText(ml)` / `settings.weightText(kg)`.

### 6. Test data

Online: `npm run seed-demo` (see `docs/BACKEND_SETUP.md`). In demo mode the first launch fills the app with sample data and **Profile → Settings → Developer menu** can switch
role (member / coach / advisor / admin), jump to any screen, and "Reset local data".

## Working in git

* One branch per screen or feature: `feature/<your-name>/<screen>`; small pull requests into `main`; someone else reviews.
* Don't reformat files you don't own. Ask the owner before changing a shared store or a `Core/` component
  (add a new component rather than changing an existing one's behaviour).
* **Never commit** `GoogleService-Info.plist`, `Cloudinary.plist`, service-account JSON, `.env` files or keys
  (`.gitignore` already blocks them). If you did by accident: tell the team, we rotate the key — deleting the commit is not enough.
* Build must be clean (zero warnings, zero errors) before you open a pull request.
