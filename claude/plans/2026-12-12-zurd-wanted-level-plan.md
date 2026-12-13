# One wanted level for every Zurd

Branch `EK_Test_Rogue`. Status: **built 2026-12-12** (answers at the end). This replaces the unapproved draft
`2026-12-12-threat-decides-calming`.

## Goal

The Zurds are hard to read in play:
- There's a world Threat Level (a "wanted level").
- On top of it, every Zurd has its own anger, temper and patience.
- So at one moment some Zurds are red and some aren't, some ignore a sculpture while others eat it, and some calm down while others are still latched onto the ship.
- What a red Zurd does (steal, charge, latch) is a dice roll weighted by the Threat.

**The simpler rule:** the wanted level is the Zurds' one mood, and the player can learn it like a star rating.
- **Wanted level 0:** every Zurd is calm.
- **Wanted level 1 or more:** every Zurd is Hostile.
- **Each level unlocks a clear, fixed set of behaviours.**
- **When the level drains back to 0, they all calm together.**

What stays the same:
- The cast (Grazers, Shadows, Pursuit Zurds), their homes and how they move.
- Eating, growth, the 5-swat dispatch and respawning.
- Latching (slots, dodges, centre swat), charging, the cloud blast.

## The rules after this change

### 1. One mood, set by the wanted level

- **Level 0, calm:** Zurds graze objects that have been loose for 20 s, keep to their homes and leave the ship alone. Same as calm Zurds today.
- **Level 1–5, Hostile:** every Zurd is Hostile (red) and hunts. Pursuit Zurds are always Hostile, as today.
- **Back to 0:** all Zurds calm together, and latched Zurds let go (question 4).
- **Per-Zurd anger is removed.**
  - Gone: `ZurdAnger` (its class and unit test), the temper and patience traits, the hostile and calm thresholds, `hostile_cooldown` and `fed_calm`.
  - The orange "warming up" colours go too: a Zurd is either uncoloured (calm) or red (Hostile).
  - Pace, body and boldness stay: speed, size, and where a Shadow sits.

### 2. What raises and lowers the wanted level

The things that used to anger single Zurds now feed the one score directly. Starting numbers:

| Event | Now | Proposed |
|---|---|---|
| A launch a Zurd sees | +1.5, and restarts the 10 s quiet wait | **+1.5**; restarts the wait too (question 3) |
| Swatting or ramming a Zurd (a stun) | +8, plus anger on that Zurd | **+5** |
| A dispatch (its last swat) | +12 | **+3** (answer 2: raise it slightly) |
| A Zurd turning Hostile | +5 | removed: hostility now follows the level |
| Mess a Zurd sees past its tolerance | anger on that Zurd | **removed** (question 5) |

- **Level thresholds are unchanged:** 15, 35, 60, 90, 125.
- **Draining is unchanged:** after 10 quiet seconds, the score drains 2 per second.
- **A cloud's blast** still resets the level to 0 and keeps it there for 10 s.

### 3. Each level unlocks fixed behaviours

This replaces today's rolls weighted by the Threat. A behaviour unlocked at a level is always available at that level and above.

| Level | Hostile Zurds… |
|---|---|
| 1 | hunt objects: loose ones and sculptures alike (see 4) |
| 2 | + steal fresh launches (the nearest Hostile Zurd within 150 m always steals) |
| 3 | + charge the ship, and Pursuit Zurds start coming |
| 4 | + latch onto the ship |
| 5 | + everything faster: hunting, bites, shorter stuns (full strength) |

Notes:
- Hunting speed, bite speed and stun time still scale with the level, as today. Level 5 is where they reach full strength.
- **Ship attacks:** a Hostile Zurd that can see the ship and has nothing to eat tries every 2 s, as today.
  - The chance stops scaling with the level: it's a fixed `ship_attack_chance` (50%).
  - At level 3 a successful try is a charge. From level 4 it's a coin flip between latching on and charging.
- **How many attack the ship at once** grows with the level: at level 3, up to 2; at level 4, up to 5; at level 5, up to 9.
- **Pursuit Zurds** per level change from 0, 1, 1, 2, 3, 4 to 0, 0, 0, 1, 2, 3 (question 6).

### 4. One hunting rule for all roles

Today:
- Shadows and Pursuit Zurds take the loose object nearest the ship, and look at sculptures only when no loose object is left, and only sculptures over 10 pieces.
- Grazers clear their pack's area first.

After:
- **Every Hostile Zurd** goes for the nearest thing it can see, loose objects and sculpture pieces alike, measured from itself.
- The large-objects-first rule still applies: 80% of the time, a large object up to twice as far.
- Removed: `tolerated_sculpture_size`, `find_area_target` and `find_hostile_target`'s ship-centred search.
- Calm Zurds are unchanged: loose objects only, after 20 s.

### 5. The player can see the level (question 1)

A row of 5 small pips on the ship HUD, top left, lit up to the wanted level, briefly pulsing when it rises. It's a placeholder look, like the rest of the HUD.

### 6. Difficulty

- `DifficultyLevel.anger_gain` and `zurds_turn_hostile` go.
- Peaceful keeps `max_threat_level` 0, so Zurds never turn Hostile.
- `threat_gain`, `max_threat_level`, `extra_pursuit_zurds`, `grazer_count_scale` and `hostile_speed_scale` stay.
- The four `data/difficulty/*.tres` files lose the removed fields.

### 7. Docs

- CLAUDE.md's Enemy and Difficulty sections are rewritten to the new rules. Fixed on the way:
  - this branch's 5-swat dispatch and respawning;
  - boldness only placing Shadows.
- `.claude/zurd-colour-profiles.md` (private) loses the anger colours.

## Files to touch

| File | Change |
|---|---|
| `scenes/characters/enemy/zurd.gd` | Hostility follows the director's level (`set_hostile` from the director only). Remove the anger, temper/patience use, `_notice_mess`, `on_launch_seen`, `_update_hostility`'s thresholds and `fed_calm`. Ship-attack rolls use the level unlocks and `ship_attack_chance`. One hunting call. Colours: calm / red only. |
| `scenes/characters/enemy/zurd_anger.gd` | Deleted (with its `.uid`). |
| `scenes/characters/enemy/zurd_temperament.gd`, `zurd_role.gd` | Drop temper, patience, `tolerated_in_view`, `sculptures_count_as_mess`, `mess_anger`, `launch_anger`, `attack_anger`. |
| `data/zurd_roles/*.tres` | Lose those fields. |
| `scenes/characters/enemy/zurd_threat.gd` | New scores; `unlocks(level)` helpers (`can_steal_at`, `can_charge_at`, `can_latch_at`, `max_attackers_at`); new `pursuit_caps`. |
| `scenes/characters/enemy/zurd_director.gd` | Sets every Zurd Hostile or calm on each level change, and new Zurds to the current mood when they spawn. Stun and launch scoring as above. Stealing always happens from level 2. Attack cap by level. Removes `tolerated_sculpture_size`, the hostile-score hook and the remaining anger plumbing. |
| `scenes/characters/enemy/zurd_sight_component.gd` | One `find_target` for Hostile Zurds (loose objects and pieces, nearest to the Zurd, large first); `find_loose_target` for calm Zurds stays. Mess counting removed. |
| `scenes/ui/hud/ship_hud.gd` / `.tscn` | The wanted-level pips (if question 1 is yes). |
| `scenes/ui/hud/zurd_testing_hud.gd` | Drop the "nearby anger" line; show the level's unlocks instead. |
| `scripts/difficulty/difficulty_level.gd`, `data/difficulty/*.tres` | As in rule 6. |
| `CLAUDE.md` | As in rule 7. |

## Tests

These are rules, not numbers. Many existing tests set anger by hand; they are rewritten to set the level instead.

**Removed:**
- `unit/test_zurd_anger.gd`.
- The anger and calm tests in `test_zurds.gd` and `test_zurd_attacks.gd` (`…calm_down_after_the_cooldown`, `…calms_as_its_anger_falls`, `…stays_hostile_until_the_threat_drains_to_0` in its current form).
- The "warming" colour test in `test_zurd_colour.gd`.

**New or rewritten:**
- **Mood follows the level:**
  - At level 0 no Zurd is Hostile.
  - Raising the level to 1 turns every Zurd Hostile (Pursuit excepted, always Hostile). A Zurd spawned while the level is up arrives Hostile.
  - Draining to 0 calms them all and frees latched Zurds.
- **Unlocks:**
  - Level 1: no stealing, no ship attacks.
  - Level 2: the nearest Hostile Zurd steals every launch.
  - Level 3: charges, but no latching, and at most 2 attackers.
  - Level 4: latching.
  - Pursuit Zurds come only from level 3.
- **One hunting rule:** a Hostile Shadow and a Hostile Grazer both go for the nearest thing they see, sculpture piece or loose object. A small sculpture is no longer ignored.
- **Scoring:** a stun raises the score, a dispatch doesn't, a launch seen does, and mess doesn't.
- **Difficulty:** Peaceful never turns Hostile; Normal still changes nothing.

The full suite must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit, build and launch.
4. Playtest:
   - Fly and launch until the pips light. Every Zurd should be red.
   - Climb the levels: stealing, charging and latching should appear at their levels, not before.
   - Stop: within about 10 s + (score ÷ 2) s everything calms at once.

## Risks

- **It's a big change.** It touches most of the Zurd code and roughly 30 tests, and removes systems built over several plans.
  - Option to make it smaller: rules 1 and 3 first, rule 4 as a second step.
- **All Zurds Hostile at once may feel harsher** at level 1 than today's handful of red Zurds.
  - Level 1 only hunts objects, so the ship is safe until level 3.
  - An alternative is only Zurds within a radius of the ship turning Hostile (question 7).
- **Less individuality:** Zurds no longer differ in temper. They still differ in size, speed and growth.
- **Readability depends on the pips.** Without a visible level the player still has to guess (question 1).

## Open questions

1. Add the wanted-level pips to the ship HUD (5 pips, top left)? Or keep the level on the testing HUD only for now?
2. What should a dispatch do to the score: 0 (proposed), lower it (e.g. −10, so fighting back cools things), or raise it (+4)?
3. Should launches keep restarting the 10 s quiet wait (proposed, as today)? Or not, so steady launching can't hold the level up alone?
4. When the level drains to 0, should latched Zurds let go (proposed)? Or hold on until dodged off, as today?
5. Mess no longer raises the level (proposed): only launches and swats do. Or should lots of loose mess in view add a little too?
6. Is this the unlock ladder you want: 1 hunt, 2 steal, 3 charge + Pursuit, 4 latch, 5 full speed? Or a different order?
7. Should every Zurd in the world turn Hostile (proposed), or only those within a radius of the ship (e.g. 400 m), leaving far-off packs calm?
8. Do it all in one go, or in two steps: first the mood and the ladder (rules 1–3, 5, 6), then the single hunting rule (rule 4)?

## Answers (2026-12-12)

1. Yes, the pips, as a placeholder.
2. A dispatch raises the level slightly: +3.
3. Yes, launches keep restarting the quiet wait.
4. Yes, latched Zurds let go at level 0.
5. Only launches, swats and ramming Zurds with the ship raise the level (ramming already counts as a swat).
6. Yes, the ladder as written.
7. Every Zurd in the world.
8. One go. Local branch only (`EK_Test_Rogue`, not pushed).

## As built (2026-12-12)

- Everything above, in one go. Two small additions found while building:
  - `wave_sizes` became 0, 0, 0, 1, 1, 1 to match the new `pursuit_caps` (a wave is never bigger than
    its cap; a unit test checks it).
  - Calming drops a Hostile target at once (food thrown to it is still finished), so calm Zurds never
    keep eating sculptures or fresh launches.
- The testing HUD moved down below the pips; its "nearby anger" line became "unlocked" (what the level
  allows now).
- Tests: `test_zurd_anger.gd` removed; the hostility tests now set the level instead of anger. Full
  suite: 356 tests, 2392 checks, all passing.
