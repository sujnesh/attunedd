# Attunedd

Rails 8.1 app — AI-powered workout coach driven by WHOOP recovery data.

## Stack
- Ruby 3.3.6 (rbenv), Rails 8.1.2, PostgreSQL 17, Redis
- Hotwire (Turbo + Stimulus), Tailwind CSS v4, Bun
- Devise (auth), Sidekiq (jobs), ruby-openai (LLM)

## Commands
```bash
# Setup
bin/setup
bin/rails db:create db:migrate

# Dev server (runs Rails + Tailwind + JS watchers)
bin/dev

# Tests
bundle exec rspec
bundle exec rspec spec/models/

# Single test
bundle exec rspec spec/models/user_spec.rb

# Console
bin/rails console

# Build assets manually
bun run build:css
bun run build
```

## Architecture
- **Services** in `app/services/` — business logic (PlanGenerator, SessionResolver, Whoop::*, LLM::Client)
- **Models** — User, WorkoutPreference, Plan, PlannedSession, WhoopConnection, WhoopCycle, WhoopSleep, WhoopWorkout
- **Enums** — training_type, experience_level, equipment, primary_goal on WorkoutPreference; training_mode on User
- **WHOOP Integration** — OAuth flow via `Whoop::OAuthService`, API via `Whoop::ApiClient`, background sync via `Whoop::SyncService` + `WhoopSyncJob`
- **Encryption** — Lockbox encrypts access_token/refresh_token on WhoopConnection
- **LLM** — `LLM::Client` wraps OpenAI (gpt-4o-mini) with structured output for WorkoutImportService and PlanImportService
- Plan templates stored as JSONB in `plans.plan_json` (7-element array, Mon–Sun)
- Sessions resolved lazily via `SessionResolver#resolve(date)`

## Onboarding Modes
- **clean_slate** — fresh plan from preferences
- **import_recent_workouts** — LLM parses free-text workouts into WorkoutLog records
- **import_existing_plan** — LLM extracts frequency/bias, applies custom_weekly_targets to plan
- **guidance_mode** — no plan generated, free-form workout logging with deficit-based suggestions

## Milestones
- **M1**: Foundation — auth, onboarding, plan generation, mobile UI
- **M2**: WHOOP OAuth + data sync (v2 API only, tokens encrypted via Lockbox)
- **M3**: AI adjustments (gpt-4o-mini, structured output, readiness rules)
- **M4 (current)**: Structured onboarding, guidance mode, rebrand to Attunedd

## Conventions
- Mobile-first design (375px target), dark theme (gray-950 bg, green-500 accent)
- Use Tailwind utility classes, no custom CSS except `safe-bottom`
- Services are plain Ruby classes, not ActiveRecord concerns
- Keep controllers thin — delegate to services
- WHOOP API v2 only (v1 removed Oct 2025) — UUIDs, not integers
- `LLM` namespace uses acronym inflection (see `config/initializers/inflections.rb`)

## Environment Variables
See `.env` for required variables. Copy to `.env` and fill in values.
Key ones: `WHOOP_CLIENT_ID`, `WHOOP_CLIENT_SECRET`, `OPENAI_API_KEY`, `LOCKBOX_MASTER_KEY`
