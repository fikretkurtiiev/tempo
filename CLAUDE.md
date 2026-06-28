# CLAUDE.md

Guidance for Claude Code when working in this repository.

> **Working name:** `Tempo` — a placeholder. Rename the product, bundle ID, and scheme before first release.

---

## 1. Project Overview

`Tempo` is a **macOS-only menu bar app** for tracking working hours. It lives in the
status bar (no Dock icon), exposes a single Start/Stop control, nudges the user to take
breaks, and shows a small dashboard backed by **Supabase**.

It is **open source (MIT)**. Any developer should be able to clone it, point it at their own
Supabase project, build it locally with a free Apple ID, and run it. Keep the codebase
self-contained, free of personal credentials, and easy to fork.

**Non-goals:** no iOS/iPadOS targets, no screen recording, no activity/keystroke
monitoring, no team/multi-tenant features, no App Store distribution tooling.

---

## 2. Tech Stack & Requirements

| Concern            | Choice                                                        |
|--------------------|---------------------------------------------------------------|
| Language           | Swift 6 (strict concurrency enabled)                          |
| UI                 | SwiftUI only (drop to AppKit *only* where noted in §9)        |
| Menu bar           | `MenuBarExtra` with `.menuBarExtraStyle(.window)`             |
| State              | `@Observable` (Observation framework)                         |
| Charts             | Swift Charts (`import Charts`)                                |
| Launch at login    | `ServiceManagement` → `SMAppService.mainApp`                  |
| Notifications      | `UserNotifications` (`UNUserNotificationCenter`)              |
| Backend / data     | `supabase-swift` (official SDK, via Swift Package Manager)    |
| Deployment target  | **macOS 14.0** (required by `@Observable`)                    |
| Project generation | **XcodeGen** (`project.yml`) — keep the project text-based    |

The deployment target is macOS 14 specifically because `@Observable`, the modern
`MenuBarExtra` window style, and Swift Charts are all available there. Do not lower it
without removing those dependencies.

---

## 3. Build & Run

The Xcode project is **generated from `project.yml`** so it stays diffable and reviewable.
Do not hand-edit `.xcodeproj` internals; edit `project.yml` and regenerate.

```bash
# one-time
brew install xcodegen

# generate / regenerate the Xcode project
xcodegen generate

# build from CLI
xcodebuild -scheme Tempo -configuration Debug build

# or just open and run in Xcode
open Tempo.xcodeproj
```

**No paid Apple Developer account is required** to build and run on the developer's own
Mac. A free Apple ID set as the signing team (or ad-hoc/local signing) is sufficient.
A paid account is only needed for notarized distribution to *other* machines or the Mac
App Store — out of scope for this repo.

---

## 4. Architecture

Pattern: **MVVM**, SwiftUI views over `@Observable` view models, async repository for I/O.
All UI-facing state mutates on `@MainActor`; all network/database work is `async`.

```
Views ──(bind)──> ViewModels ──(call)──> Services ──(async)──> Supabase / OS frameworks
```

### Core services

- **`TimerEngine`** — single source of truth for the active session. Holds `startedAt`,
  exposes `isTracking`, `start()`, `stop()`. Owns the **midnight auto-close** logic (§6.2)
  and reacts to sleep/wake. Persists the in-progress session so a crash/relaunch can
  recover it.
- **`SupabaseRepository`** — all reads/writes against `time_entries`. Methods:
  `insertOpenEntry`, `closeEntry`, `fetchEntries(in:)`, `fetchDailyTotals(in:)`.
- **`SupabaseClientProvider`** — builds the `SupabaseClient` from config (§10), owns the
  auth session.
- **`NotificationManager`** — requests authorization, schedules/cancels the repeating
  "coffee break" notification (§6.3).
- **`LaunchAtLoginManager`** — thin wrapper over `SMAppService.mainApp` (§6.1).
- **`AppSettings`** — user preferences (`@AppStorage`/`UserDefaults`): launch-at-login
  toggle mirror, break interval, last-selected dashboard range.

### View models

- **`MenuBarViewModel`** — Start/Stop, live elapsed display, today's total.
- **`DashboardViewModel`** — selected date range, fetched daily totals, period summary.

### Scenes

`TempoApp` declares two SwiftUI scenes:
- `MenuBarExtra` — the popover (Start/Stop + quick stats + buttons to open Dashboard/Settings).
- `Window("Dashboard", id: "dashboard")` — opened via `@Environment(\.openWindow)`.

---

## 5. Project Structure

```
Tempo/
├── CLAUDE.md
├── README.md
├── LICENSE                         # MIT
├── .gitignore                      # ignores Config/Secrets.xcconfig, build/, *.xcodeproj
├── project.yml                     # XcodeGen spec (source of truth for the project)
├── Config/
│   ├── Secrets.example.xcconfig    # committed template
│   └── Secrets.xcconfig            # GITIGNORED — real URL + anon key
├── supabase/
│   └── schema.sql                  # table + RLS + view (§7)
└── Tempo/
    ├── App/
    │   ├── TempoApp.swift          # @main, scenes
    │   └── Info.plist              # LSUIElement = YES
    ├── Models/
    │   ├── TimeEntry.swift
    │   └── AppSettings.swift
    ├── Services/
    │   ├── TimerEngine.swift
    │   ├── SupabaseRepository.swift
    │   ├── SupabaseClientProvider.swift
    │   ├── NotificationManager.swift
    │   └── LaunchAtLoginManager.swift
    ├── ViewModels/
    │   ├── MenuBarViewModel.swift
    │   └── DashboardViewModel.swift
    ├── Views/
    │   ├── MenuBarView.swift
    │   ├── DashboardView.swift
    │   ├── DailyChartView.swift
    │   └── SettingsView.swift
    └── Resources/
        └── Assets.xcassets
```

---

## 6. Feature Specifications

### 6.1 Launch at login (toggleable)

- Use `SMAppService.mainApp.register()` / `.unregister()` (macOS 13+).
- The Settings toggle reflects the live status from `SMAppService.mainApp.status`
  (`.enabled`, `.notRegistered`, `.requiresApproval`, `.notFound`) — do **not** trust a
  cached boolean, the user can change this in System Settings.
- `register()` throws; surface failures to the user instead of silently swallowing.

### 6.2 Start/Stop button — period ends at 00:00

- One button toggles tracking. Starting inserts an **open entry** (`ended_at = NULL`);
  stopping sets `ended_at = now()`.
- **Midnight rule:** an entry must never span two calendar days. While tracking, schedule
  a check for the next **local** midnight. At 00:00 the open entry is closed at the day
  boundary.
  - **Decision (confirm with the maintainer):** at midnight we **auto-close and do NOT
    auto-restart**. Rationale: a forgotten timer should not silently log overnight/sleep
    hours as work. The user starts again the next day.
  - **Sleep/wake gotcha:** timers do not fire reliably while the Mac is asleep, so the
    midnight timer alone is not enough. On `NSWorkspace.didWakeNotification` *and* on app
    foreground, if an open entry's `started_at` is on an earlier local day, close it at
    that day's boundary immediately.
- Elapsed time is derived from `startedAt` (don't accumulate a counter). Use `TimelineView`
  for the live label so there's no always-on 1 Hz timer.

### 6.3 Break notification (configurable interval)

- Default interval **60 minutes**, configurable in Settings (minimum 60 seconds — the OS
  floor for repeating triggers).
- Title/body: e.g. "Take a coffee break ☕️" (keep copy in one place for localization).
- Schedule a repeating `UNTimeIntervalNotificationTrigger` **only while tracking**; cancel
  it on stop. Request authorization on first launch and handle denial gracefully (the app
  must still work without notification permission).

### 6.4 Dashboard

- Opens in its own window. Because the app is an agent (no Dock icon), call
  `NSApp.activate(ignoringOtherApps: true)` when opening so the window comes to front.
- **One chart per period:** a bar per day (Swift Charts `BarMark`, x = date, y = hours)
  plus a **period summary** (total + daily average). A table is an acceptable alternative
  to the chart — keep it to a single primary visualization.
- **Period:** defaults to **start of the current month → today**.
- **Date picker:** the user can change the range via a calendar. **Clamp the lower bound to
  6 months before today** — earlier dates are not selectable.
- All day-grouping uses the user's **local timezone**; timestamps are stored as UTC
  (`timestamptz`) and converted for display.

---

## 7. Supabase

### Schema (`supabase/schema.sql`)

```sql
create table if not exists public.time_entries (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users(id) on delete cascade,
  started_at  timestamptz not null,
  ended_at    timestamptz,                 -- NULL while a session is open
  entry_date  date not null,               -- local calendar day, set by the client
  created_at  timestamptz not null default now()
);

create index if not exists time_entries_user_date_idx
  on public.time_entries (user_id, entry_date);

-- Row Level Security: each user sees and writes only their own rows.
alter table public.time_entries enable row level security;

create policy "Users manage own entries"
  on public.time_entries
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Daily totals. security_invoker makes the view respect the caller's RLS.
create or replace view public.daily_totals
  with (security_invoker = true) as
select
  user_id,
  entry_date,
  sum(extract(epoch from (coalesce(ended_at, now()) - started_at)))::bigint
    as total_seconds
from public.time_entries
group by user_id, entry_date;
```

Notes:
- `entry_date` is computed **client-side from the local timezone** at insert time so
  grouping matches what the user sees. Don't derive it from `started_at` in SQL (that would
  use UTC).
- Daily aggregation can also be done client-side (row counts are tiny for a personal app).
  The view is provided for convenience; prefer it for the dashboard query.

### Auth

- Use Supabase Auth with **email/password** (simplest cross-platform flow for a desktop
  app). Persist the session in the **Keychain**, not `UserDefaults`.
- A maintainer who wants a strictly single-user local build can skip auth and use a fixed
  user id, but the default committed code path should use real auth so RLS is meaningful.

---

## 8. Coding Conventions

- Swift 6 language mode, **strict concurrency**. UI state types are `@MainActor`.
- SwiftUI-first. Use AppKit only for: `NSWorkspace` sleep/wake notifications and
  `NSApp.activate(...)`. Isolate those in the relevant service, not in views.
- `async`/`await` for all I/O; no completion-handler APIs in new code.
- No force-unwrap (`!`) or `try!` outside tests. Handle and surface errors.
- Keep user-facing strings centralized for future localization.
- One type per file; file name matches the primary type.

---

## 9. Key Implementation Notes / Gotchas

- **Agent app:** set `LSUIElement` (Info.plist key *"Application is agent (UIElement)"*) to
  `YES`. No Dock icon, menu bar only. This affects window activation (see §6.4).
- **`@Observable` requires macOS 14** — don't reintroduce `ObservableObject` unless lowering
  the target deliberately.
- **Don't keep a perpetual timer** for the elapsed display; derive from `startedAt` and use
  `TimelineView`. The only long-lived timer is the next-midnight check.
- **Sleep/wake correctness** is the trickiest part — see §6.2. Test by: start tracking,
  sleep the Mac across midnight, wake it, and verify the entry was split/closed at the
  boundary.
- **Notifications need a signed build.** Running from Xcode with a free dev signature is
  fine locally; just make sure signing is configured before testing this feature.
- **Two scenes, one app:** `MenuBarExtra` + `Window`. Open the dashboard with
  `@Environment(\.openWindow)`; activate the app so the window surfaces.

---

## 10. Configuration & Secrets

Supabase URL and anon key are injected via an **xcconfig** that is **not committed**:

```
// Config/Secrets.example.xcconfig   (committed)
SUPABASE_URL = https://YOUR-PROJECT.supabase.co
SUPABASE_ANON_KEY = YOUR-ANON-KEY
```

- Real values live in `Config/Secrets.xcconfig` (gitignored). Copy the example file and fill
  it in.
- Surface the values into Info.plist build settings, read them at runtime via
  `Bundle.main.object(forInfoDictionaryKey:)`, and build the client in
  `SupabaseClientProvider`.
- The **anon key is safe to ship** in a client *only because RLS is enforced* (§7). Never
  put the **service_role** key in the app.
- `.gitignore` must cover: `Config/Secrets.xcconfig`, `*.xcodeproj/`, `build/`, `.DS_Store`,
  `DerivedData/`.

---

## 11. Open Source Hygiene

- License: **MIT** (`LICENSE`).
- `README.md` should cover: what it is, screenshots, prerequisites (Xcode, XcodeGen,
  a Supabase project), the `schema.sql` setup step, copying `Secrets.example.xcconfig`,
  and `xcodegen generate` → run.
- Keep all credentials out of git history. If a key is ever committed, rotate it in Supabase.

---

## 12. Open Questions — confirm before building

1. **Midnight behavior:** auto-close only (current assumption) vs. auto-close **and**
   auto-start a fresh entry for the new day. Default chosen: close only.
2. **Auth UX:** full email/password sign-in vs. single-user local build as the committed
   default. Default chosen: email/password.
3. **Dashboard primary visual:** bar chart (default) vs. table.
4. **Multiple sessions per day:** assumed yes (Start/Stop can run several times a day, all
   summed per `entry_date`). Confirm this matches the intended workflow.
