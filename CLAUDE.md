# WHOOP Coach

Rails 8.1 app — AI-powered workout coach driven by WHOOP recovery data.

## Stack
- Ruby 3.3.6 (rbenv), Rails 8.1.2, PostgreSQL 17, Redis
- Hotwire (Turbo + Stimulus), Tailwind CSS v4, Bun
- Devise (auth), Sidekiq (jobs)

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
- **Services** in `app/services/` — business logic (PlanGenerator, SessionResolver, etc.)
- **Models** — User, WorkoutPreference, Plan, PlannedSession
- **Enums** — training_type, experience_level, equipment, primary_goal on WorkoutPreference
- Plan templates stored as JSONB in `plans.plan_json` (7-element array, Mon–Sun)
- Sessions resolved lazily via `SessionResolver#resolve(date)`

## Milestones
- **M1 (current)**: Foundation — auth, onboarding, plan generation, mobile UI
- **M2**: WHOOP OAuth + data sync (v2 API only, tokens encrypted via Lockbox)
- **M3**: AI adjustments (gpt-4o-mini, structured output, readiness rules)
- **M4**: PWA, polish, error states

## Conventions
- Mobile-first design (375px target), dark theme (gray-950 bg, green-500 accent)
- Use Tailwind utility classes, no custom CSS except `safe-bottom`
- Services are plain Ruby classes, not ActiveRecord concerns
- Keep controllers thin — delegate to services
- WHOOP API v2 only (v1 removed Oct 2025) — UUIDs, not integers

## Environment Variables
See `.env` for required variables. Copy to `.env` and fill in values.
Key ones: `WHOOP_CLIENT_ID`, `WHOOP_CLIENT_SECRET`, `OPENAI_API_KEY`, `LOCKBOX_MASTER_KEY`
