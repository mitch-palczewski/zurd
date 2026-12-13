# Latched Zurds drain the arsenal

Branch `EK_Test_Rogue_1.2` (local only). Status: **built 2026-12-13** (answers at the end). The game over screen starts on Yes.

## Goal

- A Zurd latched onto the ship for `drain_time` (3 s), without being swatted off or shaken off by
  dodges, eats the object shown on the pedestal: it leaves the players' arsenal for the rest of the
  run.
  - This applies to the ten starters as well as anything unlocked this run.
  - Each latched Zurd keeps its own count, so two latched Zurds drain two objects.
- **Under threat:** while a latched Zurd counts down, the object on the pedestal:
  - jiggles like a sculpture nearing a cloud;
  - pulses red like an object being bitten.
- **Eaten:** when the object goes, it floats up off the pedestal, weightless and tumbling like a
  dispatched Zurd, still flashing red, and shrinks away. The pedestal then shows the next object.

## Design

### The arsenal

`LaunchObjectComponent` (it already holds the unlocks from plan 2026-12-12-object-unlocks):
- **Removing:** a new `remove(scene)` takes an object out for the rest of the run, starter or not. A
  removed object counts as locked.
  - `get_unlocked_entries`, random launches and stepping skip it.
  - It goes back into the pool later clouds unlock from (Q4).
- **The last object:** it can be eaten too, which ends the run (Q3, Game over below).
- **Signal:** a new `EventBus.object_drained(scene, zurd)` fires as it goes.

### The countdown

- `Zurd` gets `get_latched_time()`: seconds since it latched on, back to 0 when it lets go.
- A new `ArsenalDrain` node on the ship, beside the launch station, does the counting:
  - each frame it reads every latched Zurd's time;
  - at `drain_time` (3 s) it drains the station's shown object;
  - after that, see Q1.
  - Swatting a Zurd off, shaking it off with dodges, a dash, a cloud's blast or the wanted level
    falling to 0 all end the latch, so its count simply stops.
- **Under threat:** the strongest threat now is the latched Zurd nearest its drain (its time ÷
  `drain_time`, 0 to 1). It drives the pedestal's look (below).
- **When it drains:**
  - the station tells the pedestal to play the eaten animation;
  - the object is removed;
  - the station rolls a new random object, or the next one after it if locked (Q5);
  - `object_drained` fires.

### On the pedestal (`LaunchPreview`)

- **`set_threat(amount)`**, 0 to 1:
  - **jiggle:** the shown copy swells and squashes like `SculptureJiggle`'s objects (the same `rate`,
    `squash` and growing amount, from `threat_jiggle_min` to `threat_jiggle_max`). It's one object,
    so it all jiggles; there's no share to spread;
  - **red pulse:** a red overlay on its meshes, pulsing like `SculptureFx`'s bite (`bite_color`,
    `bite_pulse_rate` 4/s, `bite_pulse_min`);
  - at 0 it goes back to rest, with no overlay.
- **`consume()`:**
  - the shown copy leaves the turntable (so it stops turning with it);
  - over `consume_time` (1.5 s) it drifts up `consume_rise`, tumbling slowly in a random direction
    like a dispatched Zurd, still pulsing red;
  - over the last part of that time it shrinks to nothing, then it's freed;
  - meanwhile the pedestal pops up the next object as usual.

### Not changed

- Launch blocking while latched, stamina strain and the bump all stay as they are.
- Objects already out in the world (loose, in sculptures, in clouds) are untouched.

## Files to touch

| File | Change |
|---|---|
| `scenes/characters/player/launch_object_component.gd` | `remove`, removed pool |
| `scenes/characters/player/arsenal_drain.gd` (new) + `player_ship.tscn` | the countdown |
| `scenes/characters/player/launch_station.gd` | drain the shown object, choose the next |
| `scenes/characters/player/launch_preview.gd` | `set_threat`, `consume` |
| `scenes/characters/enemy/zurd.gd` | `get_latched_time` |
| `scripts/autoload/event_bus.gd` | `object_drained` |
| `scenes/ui/hud/zurd_testing_hud.gd` | arsenal size line (Q11) |
| `CLAUDE.md`, `tests/README.md` | describe it |

## Tests (scene)

- A Zurd latched for `drain_time` removes the shown object:
  - it is no longer unlocked;
  - random picks and stepping never show it again;
  - `object_drained` fires.
- One swatted off or shaken off before `drain_time` drains nothing.
- Two latched Zurds drain two objects.
- A starter can be drained.
- The last object rule (Q3).
- While a Zurd is latched, the pedestal's copy jiggles (its mesh transform changes) and carries a red
  overlay. Both are gone once the latch ends.
- `consume` lifts the old copy and frees it after `consume_time`, while the pedestal shows the next
  object.
- A drained object can be unlocked again by a cloud (if Q4 is yes).

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit locally, build `ek-test-rogue-1-2` and launch it.
4. In the build:
   - raise the wanted level to 4 and let a Zurd latch on;
   - the pedestal's object should jiggle and pulse red, then float off after 3 s;
   - shaking the Zurd off before then should save the object.

## Risks

- **Too punishing:** several latched Zurds at level 5 could strip the arsenal fast. `drain_time`,
  Q1 and Q3 are the dials.
- **Dodging while launching:** the pedestal is small on screen, so the threat might go unnoticed. The
  red pulse is the main tell; Q10 asks about a stronger one.

## Game over (from Q3)

- When the last object is eaten, its eaten animation plays (`consume_time`), then the run ends.
- **Screen:** a new `GameOverScreen` (`scenes/ui/game_over/`, on `base_world.tscn`, listening to a new
  `EventBus.arsenal_emptied`) pauses the game and covers it in red at 50% opacity, reading
  "Try again?" with Yes / No below it. It works like the pause menu's question: left / right pick,
  X answers, the Y / N keys and the mouse work too.
- **Yes:** starts over, as the pause menu's Reset World does (the world reloads and the `CloudLog`
  clears).
- **No:** goes back to the main menu, clearing the `CloudLog` too. This is my reading of N.
- **No stacking:** the pause menu, progress overlay and unlock card don't open over it.
- **Test:** eating the last object opens it after `consume_time`; Yes asks for the same world and No for
  the main menu.

## Answers (2026-12-13)

1. Yes: a latched Zurd eats an object every 3 s while it stays on.
2. Yes: separate counts; the pedestal's warning follows the Zurd closest to eating.
3. All objects eaten ends the run: a red 50% screen reading "Try again? Y/N" (see Game over).
4. Yes: a later cloud can unlock an eaten object again.
5. Yes: a locked object is eaten too, the lock comes off and a random object is rolled.
6. The Zurd doesn't grow, and stays latched.
7. Yes: the jiggle builds over the 3 s.
8. The red pulse is 4 times a second throughout.
9. 1.5 s, the next object popping up meanwhile. Stacked eats stack their animations: each eaten object
   floats off on its own.
10. Just the pedestal for now; to revisit after testing.
11. Yes: a testing HUD line.
12. Yes: every latched Zurd, in the middle and on the edges.
