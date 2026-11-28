# Game layer

The game layer rewards following the plan, never doing more. XP comes from sessions Athevia prescribed, reported effort, recovery check-ins and kept rest days. Extra training the athlete adds still counts for milestones and stats, but earns no XP.

## Change the colours

All game colours live in one file: `AtheviaTheme/GameColors.swift`.

- **Classic:** edit the hex values in `GameColors.classicHex(_:)`. Values that must change in dark mode are in `classicDarkHex(_:)`.
- **Gaming:** `GameColors.gamingRole(_:)` maps each game colour onto a `GamingPalette` role. Every Gaming preset (Neon Arcade, Ocean Quest and the others) recolours the game layer automatically. To try a whole new palette, edit or add a preset in `GamingPalette.hex(_:)` in `AtheviaTheme/AtheviaTheme.swift`.

Views never use literal colours for game elements. They call `theme.game(.star)`, `theme.game(.xp)` and so on.

## Change the rules

Every number (XP per 5 minutes, key-session multiplier, bonuses, the 75% week-cleared share, shields, level curve) is in `GameRules` in `Athevia/Domain/Game/GameEngine.swift`.

## How it works

- `GameEngine` is a pure function from training history to XP, level, rank, weekly streak, shields, week stars and the day strip. It stores nothing, so the score survives backup and restore and needs no schema change.
- `GameInputs.swift` maps `WeeklyPlan` and `PlannedWorkout` onto the engine's value types and finds the next distance milestone.
- `AtheviaTests/GameEngineTests.swift` covers the rules.
- Settings → Appearance → **Game layer** offers Full, Subtle (no XP figures) and Off (no game elements). The key is `athevia.gameLayerMode.v1`, and the default is Full.

## Where it appears

| Screen | Addition |
| --- | --- |
| Onboarding, starting point | "Your athlete" stats card |
| Onboarding, first week | Session 0 card |
| Home | Day strip, level and streak in the week card; XP on the check-in prompt; XP line under today's workout |
| Workout complete | XP breakdown and level progress |
| Race Plan | Weeks cleared and stars collected |
| Week analysis | Three stars, streak and shields |
| Progress | Level card and next milestone |

## Not built yet

- The steady streak during a workout, the Watch and Live Activity mirrors, and game analytics events. The analytics events wait for the consent fix.
- Note that the Gaming theme is enabled only in Debug builds (`AtheviaTheme.init`). Release and TestFlight builds show the Classic treatment of the game layer.
