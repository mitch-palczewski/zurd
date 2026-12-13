# Growing sculptures lure the nearest pack

Branch `EK_Test_Rogue_1.2` (local only). Status: **built 2026-12-13** (answers at the end).

## Goal

Building clouds away from the Zurds is too safe: in playtesting, 6 clouds came in a row with no
harassment.
- **Why:** packs roam a 3 km disc at 8–12 m/s with 150 m sight, so 300–500 m away nobody sees the
  launches and the wanted level never rises.
- **Fix:** a sculpture well on its way to a cloud draws the nearest Grazer pack to it. That's one pack
  (5 Zurds with today's `grazer_count` 15 in `pack_count` 3), so it's pressure, not a flurry.
- **How it escalates:** the pack arrives calm, but close enough to see the ship's launches, so the
  wanted level climbs the usual way. The players see them coming and can defend.

Option B from the discussion (each cloud raising the wanted level's floor) waits until this has been
played.

## Design

### When a sculpture lures

- **Start:** a sculpture whose cloud progress (`SculptureMass.cloud_progress`) reaches `lure_start`
  (50%).
- **While:** it lures until it becomes a cloud, drops back below `lure_start` (detaching), or is
  gone.
- **One pack each:** each luring sculpture draws one pack, the nearest free one (Q2: however far)

  - The neighbour pack, which already follows the ship, isn't used.
  - Neither is a pack already lured elsewhere.
  - With no free pack in range, nothing comes.

### What the lured pack does

- **Moving:** its middle heads for the sculpture at `lure_speed` (30 m/s, about 3× its usual pace, so
  500 m takes about 17 s), and stops `lure_standoff` (60 m) short of it.
- **Off the disc:** it may leave the grazing disc to get there, as the neighbour pack does.
- **Food:** while lured it ignores loose food elsewhere.
- **Spacing:** the usual spacing push from other packs is off for it.
- **On arrival:** it hangs there, its Grazers wandering around it as usual.
  - **Calm**, they leave the sculpture alone, but they now see launches from that close and raise the
    wanted level.
  - **Hostile**, they go for the sculpture's pieces like any Hostile Zurd.
- **Afterwards:** when the lure ends, the pack goes back to roaming. If it's off the disc, it heads
  back onto it.
- **The cloud blast:** a lured pack still within `blast_radius` of the ship when the cloud forms is
  knocked away as today.

### Where

- **`ZurdDirector`:**
  - new exports in the *Grazers* group: `lure_start`, `lure_range`, `lure_speed`, `lure_standoff`;
  - `GrazerPack` gets a `lure` (the sculpture, or null);
  - `_update_packs` / `_sniff` assign lures and move lured packs;
  - `get_lured_packs()` for the HUD and tests.
- **Sculptures to check:** the masses under the world's `Masses` container, read each sniff (every
  `PACK_SNIFF_INTERVAL`). No new signals.
- **Testing HUD:** a line "lure  pack 2 → sculpture 64%  320 m" for each lured pack.

## Files to touch

| File | Change |
|---|---|
| `scenes/characters/enemy/zurd_director.gd` | the lure |
| `scenes/ui/hud/zurd_testing_hud.gd` | lure line |
| `CLAUDE.md`, `tests/README.md` | describe it |

## Tests (scene, `test_calm_patrol.gd` or a new `test_sculpture_lure.gd`)

- **Lure starts:** a sculpture past `lure_start` draws the nearest non-neighbour pack within
  `lure_range`.
  - Its middle moves toward the sculpture and stops about `lure_standoff` away.
  - The other packs aren't lured.
- **Too early:** a sculpture below `lure_start` lures nobody.
- **Out of range:** a pack farther than `lure_range` isn't lured.
- **Ends:** the lure ends when the sculpture is freed or becomes a cloud, and the pack roams again.
- **Two sculptures:** two luring sculptures draw two different packs.
- **Off the disc:** a lured pack may go off the disc, and comes back once released.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit locally, build `ek-test-rogue-1-2` and launch it.
4. In the build:
   - build a sculpture 300–500 m from the nearest pack;
   - past half-way, the testing HUD shows the lure and Grazers arrive;
   - launches near them raise the wanted level.

## Risks

- **Too much:** if every sculpture past 50% brings a pack, a player building several at once could
  draw every pack. Q3 caps that.
- **Too little:** a calm pack might hang around without seeing a launch, if the players stop
  launching. That's fair: they're then not building either.

## Changes from the answers

- **Range (Q2):** no `lure_range`: the nearest free pack comes, however far.
- **Speed (Q4):** they should arrive before the cloud finishes, so a lured pack travels at
  `lure_speed` (30 m/s), or faster when it's far: fast enough to arrive within `lure_arrive_time` (12 s).
- **On arrival (Q5):** a lured pack's arrival (its middle within `lure_standoff` + 20 m of its spot)
  raises the wanted level to at least 1 (my reading of "on arrival"), so its Zurds turn Hostile and go
  for the sculpture. It goes through the usual provoke, so the post-blast calm and Peaceful still
  hold it at 0.
- **Testing HUD (Q8):** "zurds alerted  pack 2 → sculpture 64%  320 m" while it comes, "... arrived"
  once there.
- **Off the disc (Q6):** no, and more than that: see Part 2.

## Part 2: everything stays inside the grazing area (Q6)

The players found they could fly off the terrain's edge and clip under the map. The grazing disc
(`ZurdDirector.grazing_center` / `grazing_radius`, 1500 m) becomes the play area. EK Test's terrain is
5 km across, so the disc stays over ground.

- **Node:** a new `PlayAreaBounds` (in `game_systems.tscn`, reading the director's disc) runs after
  everything else moves each physics frame (`process_priority`). It keeps these inside the disc:
  - the ship;
  - every Zurd;
  - every loose object;
  - every sculpture.
- **How it holds them:** anything past the edge is put back on it, and its outward speed is taken
  away, so it slides along the edge rather than bouncing.
  - Bodies: their velocity.
  - The ship: its flight velocity.
- **Not held:** clouds (in the sky, on their gyre beyond the disc), and Zurds drifting off after a
  dispatch or blast as they shrink away (they vanish anyway).
- **The neighbour pack:** it stays on the disc now too, like every pack.
- **Tests:**
  - the ship flown at the edge stops on it;
  - a Zurd, a loose object and a sculpture pushed past it are brought back;
  - a cloud rising past it is left alone.

## Answers (2026-12-13)

1. 50%.
2. The nearest pack, however far.
3. Each half-built sculpture draws its own pack.
4. Fast enough to arrive before the cloud finishes.
5. "On arrival": their arrival raises the wanted level (to at least 1).
6. No, and lock the Zurds, the sculptures and the player to the grazing area (Part 2).
7. Leave the neighbour pack out for now.
8. Just the testing HUD: a "zurds alerted" line.
