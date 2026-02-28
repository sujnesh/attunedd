# Attunedd

API-only Rails 8.1 backend — AI-powered workout coach driven by WHOOP recovery data.
Mobile client: React Native app at `~/attunedd-mobile`.

## Stack
- Ruby 3.3.6 (rbenv), Rails 8.1.2, PostgreSQL 17, Redis
- Devise (password hashing), Sidekiq (jobs), ruby-openai (LLM), Lockbox (encryption)
- No web layer — no views, JS, CSS, or asset pipeline

## Commands
```bash
# Setup
bin/setup
bin/rails db:create db:migrate

# Dev server
bin/rails server
# Or with Sidekiq:
bin/dev

# Tests
bundle exec rspec
bundle exec rspec spec/models/
bundle exec rspec spec/requests/api/mobile_events_spec.rb

# Console
bin/rails console
```

## API Authentication
- Users have `api_token` (via `has_secure_token`)
- All API controllers inherit `Api::BaseController` (ActionController::API)
- Bearer token auth: `Authorization: Bearer <token>`
- Auth endpoints skip token check: `POST /api/auth/register`, `POST /api/auth/login`

## Architecture
- **Controllers** in `app/controllers/api/` — all JSON, no views
- **Services** in `app/services/` — business logic (PlanGenerator, SessionResolver, Whoop::*, LLM::Client)
- **Models** — User, WorkoutPreference, Plan, PlannedSession, WorkoutLog, ExerciseSetLog, MobileEvent, WhoopConnection, WhoopCycle, WhoopSleep, WhoopWorkout, CustomExercise
- **Mobile Sync** — Event-driven via `Api::Mobile::EventsController` with idempotency (Idempotency-Key header), row-level locking, and sync versioning (X-Sync-Version header)
- **WHOOP Integration** — OAuth via `Whoop::OAuthService`, API via `Whoop::ApiClient`, background sync via `WhoopSyncJob`
- **Encryption** — Lockbox encrypts access_token/refresh_token on WhoopConnection
- **LLM** — `LLM::Client` wraps OpenAI (gpt-4o-mini) with structured output

## Key Routes
```
POST /api/auth/register
POST /api/auth/login
POST /api/mobile/events
POST /api/interpret_input
POST /api/custom_exercises
GET  /api/exercise_swaps
GET  /api/whoop/authorize
GET  /api/whoop/callback
DELETE /api/whoop
POST /api/whoop/sync
```

## Conventions
- Services are plain Ruby classes, not ActiveRecord concerns
- Keep controllers thin — delegate to services
- WHOOP API v2 only (UUIDs, not integers)
- `LLM` namespace uses acronym inflection (see `config/initializers/inflections.rb`)

## Environment Variables
See `.env` for required variables.
Key ones: `WHOOP_CLIENT_ID`, `WHOOP_CLIENT_SECRET`, `OPENAI_API_KEY`, `LOCKBOX_MASTER_KEY`
