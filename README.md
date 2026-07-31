# Attunedd

Adaptive strength training backend built with Rails. Attunedd turns workout history, readiness signals, fatigue, and training goals into practical next-session recommendations.

The interesting part is the recommendation engine: it replaces a fixed calendar split with deficit-driven session selection, rest authority, exercise swaps, and fatigue-aware volume changes.

## What It Does

- Generates training plans from onboarding and goal inputs
- Logs workouts, sets, RPE, reps, and exercise history
- Computes weekly muscle-group deficits from actual completed work
- Recommends the next session using compliance, recovery, fatigue, and recent training context
- Swaps exercises by movement pattern and available equipment
- Ingests mobile events and health signals for sync/reconciliation flows
- Supports AI-assisted parsing/coaching flows with deterministic fallback behavior

## Recommendation Engine

Key components:

- `ExerciseCatalog` - 65-exercise metadata catalog with muscles, movement patterns, equipment, and neural load
- `WeeklyTargets` - per-muscle weekly set targets across training type and goal combinations
- `ComplianceTracker` - 7-day actual-vs-target set tracking by muscle group
- `RecommendationEngine` - deficit computation, exercise selection, and coaching mode selection
- `ExerciseSwapService` - same-pattern alternatives filtered by available equipment

Decision flow:

1. Compare completed sets against weekly targets.
2. Prioritize under-trained muscle groups.
3. Exclude recently trained groups for recovery windows.
4. Choose push, maintain, or fatigue-management mode from readiness/capacity.
5. Recommend rest when recovery or compliance signals say training would be counterproductive.

## API Areas

- Auth and user profile
- Onboarding
- Plan generation/import
- Workout logs and set history
- Coaching and input interpretation
- Exercise swaps
- Mobile event ingestion
- WHOOP OAuth and sync jobs

## Tech Stack

- Ruby on Rails 8.1
- PostgreSQL
- Devise authentication
- Sidekiq jobs
- Faraday HTTP clients
- ruby-openai integration
- RSpec, FactoryBot, WebMock
- Brakeman and bundler-audit security checks
- Docker/Kamal deployment setup

## Run Locally

```bash
bundle install
bin/rails db:setup
bin/rails server
```

Run the test suite:

```bash
bundle exec rspec
```

Run security/static checks:

```bash
bundle exec brakeman
bundle exec bundler-audit check --update
```

## Why This Project Matters

Most workout apps follow the plan even when the user misses sessions, sleeps badly, or gets stuck with unavailable equipment. Attunedd models the current state first, then chooses the next useful training action.
