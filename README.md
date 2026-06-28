# Tempo

A macOS menu bar app for tracking working hours. Lives in the status bar, no Dock icon.

## Prerequisites

- macOS 14.0+
- Xcode 15+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- A [Supabase](https://supabase.com) project (free tier works)

## Setup

**1. Supabase schema**

Run `supabase/schema.sql` in your Supabase project's SQL editor.

**2. Configure credentials**

```bash
cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
```

Edit `Config/Secrets.xcconfig` and fill in:
```
SUPABASE_URL = https://your-project.supabase.co
SUPABASE_ANON_KEY = your-anon-key
```

**3. Generate the Xcode project and run**

```bash
xcodegen generate
open Tempo.xcodeproj
```

Build and run in Xcode. A free Apple ID is sufficient — no paid developer account needed.

## Features

- Start / Stop time tracking from the menu bar
- Entries automatically close at local midnight (no overnight logging)
- Break reminder notifications (configurable interval, default 60 min)
- Dashboard with bar chart and period summary
- Launch at login toggle
- Supabase backend with email/password auth and per-user RLS

## License

MIT
