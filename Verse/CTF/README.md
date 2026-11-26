# Capture The Flag — Verse Implementation

The working Verse implementation of the Capture The Flag mode described in
[docs/CaptureTheFlag.md](../../docs/CaptureTheFlag.md).

---

## Files

| File | Responsibility |
| --- | --- |
| [`CTFGameMode.verse`](CTFGameMode.verse) | The only `creative_device`. Owns the match lifecycle: team assignment, capture resolution, scoring, win/draw handling and the round timer. |
| [`CTFTypes.verse`](CTFTypes.verse) | Shared contracts: the `flag_state` enum, the `ctf_log_channel` used by every service and the `StringToMessage` helper. |
| [`FlagSystem.verse`](FlagSystem.verse) | `FlagController` — the state machine of a single flag (`Available`, `PickedUp`, `Dropped`, `Captured`) plus the latch that makes a capture score exactly once. |
| [`ScoreSystem.verse`](ScoreSystem.verse) | Authoritative per-team score and the win condition (`TargetScore`). |
| [`TeamManager.verse`](TeamManager.verse) | Team roster: keeps the two teams balanced and resolves the team slot of an agent. |
| [`RespawnSystem.verse`](RespawnSystem.verse) | Puts an eliminated player back on their team spawn point after the respawn delay. |

---

## Architecture

```
ctf_game_mode  (creative_device — the only one)
├── TeamManager    (plain class)  — rosters and team slots
├── ScoreSystem    (plain class)  — score and win condition
├── RespawnSystem  (plain class)  — respawn timing and placement
├── FlagController (plain class)  — Red flag state machine
└── FlagController (plain class)  — Blue flag state machine
```

Three rules shape the code:

1. **Only the game mode touches the playspace.** A plain Verse class cannot call
   `GetPlayspace()`, and there is no safe default value for a
   `fort_team_collection`. The game mode therefore resolves the team collection
   once and passes it into the services as a method parameter.
2. **Devices are injected, not looked up.** Every service receives the devices it
   needs (`capture_item_spawner_device`, `player_spawner_device`) from the game
   mode, so the services hold no hidden global state.
3. **Events drive everything.** No polling: the flag state comes from the spawner
   events, the score from the capture events, the respawn from the elimination
   event and the round from the timer event.

---

## Required UEFN wiring

Copy the files into the `Verse` folder of a UEFN project, then place one
`ctf_game_mode` device in the level and fill in its editable slots.

| Slot | Device | Notes |
| --- | --- | --- |
| `RedFlagSpawner` | `capture_item_spawner_device` | The Red flag, on the Red base. |
| `BlueFlagSpawner` | `capture_item_spawner_device` | The Blue flag, on the Blue base. |
| `RedBase` | `capture_area_device` | In the Red base. Must accept the **Blue** flag item. |
| `BlueBase` | `capture_area_device` | In the Blue base. Must accept the **Red** flag item. |
| `RedSpawner` | `player_spawner_device` | Red spawn point. |
| `BlueSpawner` | `player_spawner_device` | Blue spawn point. |
| `ScoreManager` | `score_manager_device` | Mirrors the points to the HUD. |
| `RoundTimer` | `timer_device` | The match clock. |
| `EndGame` | `end_game_device` | Ends the round on a win. |
| `Eliminations` | `elimination_manager_device` | Reports eliminations. |
| `Announcer` | `hud_message_device` | Announces captures and results. |

### Capture area configuration

The capture areas are the only part of the setup that is not expressed in code:

- The capture area in the **Red** base must accept the **Blue** flag item.
- The capture area in the **Blue** base must accept the **Red** flag item.

A team scores by carrying the enemy flag into its own base. The game mode scores
the capturing agent, so the point always goes to the team that carried the flag.
When a capture is reported by a member of the team that owns the flag, the log
channel `ctf_log_channel` prints a warning — that means the capture area is
accepting the wrong item.

### Flag spawner configuration

Each `capture_item_spawner_device` must be set so that only the *opposing* team
can pick its flag up, and its **Respawn Time** should be long enough for the
announcement to be read before the flag returns to its stand. Fortnite Creative
respawns the item on its own; Verse only tracks the state.

---

## Runtime flow

```
OnBegin
  ├── discover the teams          → TeamManager, ScoreSystem
  ├── bind the flags              → FlagController.Bind(team, spawner)
  ├── subscribe to the events     → spawner, capture area, elimination, timer
  ├── balance the players already in the match
  └── start the match timer

capture
  ├── flag spawner  → ItemCapturedEvent ─┐
  └── capture area  → ItemIsDeliveredEvent ─┴→ FlagController.MarkCaptured()
                                               └→ score the capturing team
                                                   ├→ mirror to the score manager
                                                   ├→ announce the capture
                                                   └→ end the round at TargetScore
```

---

## Notes and limitations

- The score is tracked in Verse because the win condition needs a reliable read
  of both teams at any moment, and `score_manager_device` does not expose
  per-team totals. The score manager is still used to display the points.
- Verse never moves the flags. Fortnite Creative animates the flag item and
  handles pickup, drop, return and respawn on its own; the controller only reads
  those events.
- `agent.Respawn(Position, Rotation)` is used to place an eliminated player on
  their team spawn point.
- The experience needs at least two teams; the game mode refuses to start
  otherwise and logs the reason.
