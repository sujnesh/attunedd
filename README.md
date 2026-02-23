# README

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

## Adaptive Recommendation Engine

State-based session selection system that replaces the fixed Mon-Sun calendar split with deficit-driven training decisions.

### Key Components

- **ExerciseCatalog** - 65-exercise metadata catalog covering all PlanGenerator exercises + equipment swaps. Each exercise tagged with primary/secondary muscles, movement pattern, equipment type, and neural load.
- **WeeklyTargets** - Per-muscle weekly set targets for all 12 training_type x goal combinations.
- **ComplianceTracker** - 7-day rolling compliance ratio (actual_sets / target_sets) with per-muscle breakdown.
- **RecommendationEngine** - Core engine that extracts exercise pools from plan templates, computes per-muscle deficits, selects exercises targeting highest-deficit groups, and applies coaching mode adjustments.
- **ExerciseSwapService** - Provides same-movement-pattern exercise alternatives filtered by user equipment.

### How It Works

1. **Deficit computation**: Compares actual 7-day sets per muscle group against WeeklyTargets
2. **Exercise selection**: Prioritizes exercises from plan pool targeting highest-deficit muscles, with 48h exclusion for recently trained groups
3. **Coaching modes**: Push (capacity > 1.05), Maintain (0.85-1.05), Fatigue Management (< 0.85) — adjusts volume, exercise selection, and RPE caps
4. **Rest authority**: Triggers rest on low capacity + declining readiness, stress spikes, all targets met, or low compliance with abandoned sessions
5. **Override**: Users can override rest days with reduced volume (60%), no heavy neural lifts, RPE capped at 7
6. **Fatigue detection**: Flags when 2 consecutive sets show RPE >= planned+1 AND reps < planned midpoint
7. **Auto-tagging**: Every logged set auto-populates muscle_group and movement_pattern for deficit tracking
