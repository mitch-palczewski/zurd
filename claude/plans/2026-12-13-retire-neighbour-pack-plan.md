# Retire the neighbour pack

Status: **built** 2026-12-13 on `EK_Test_Rogue_1.2` (asked for directly: "retire the neighbour pack and
rebuild").

## Goal

The neighbour pack (plan `2026-11-24-never-alone-grazers`) followed the ship so the players were never
alone. Since plan `2026-12-13-sculpture-lure`, half-built sculptures draw the nearest pack in, however
far, which fixes the same problem in answer to what the players build. The neighbour pack was left out
of lures and stayed glued to the ship, so it worked against them. Retire it; keep the two Shadows as
the Zurds that stay with the ship (they witness launches, so the wanted level still rises from them).

## Changes

- `scenes/characters/enemy/zurd_director.gd`: `neighbour_pack_enabled` defaults to `false`. The code
  stays, so it can be turned back on.
- With it off, the cast has no neighbour pack: every pack roams the disc and can be lured. Respawned
  and returning Grazers still appear near the ship out of view and join the pack with the fewest
  members (nearest of equals), flying off to it.
- `tests/scene/test_neighbour_pack.gd`: a new check that the cast has no neighbour pack by default;
  the old cast check turns it on first. The other tests there make a pack the neighbour by hand.
- `CLAUDE.md`: the director's paragraph and the Known gaps line.

## Risks

- Early game near the ship is quieter until a sculpture lures a pack: that's the intent. If it feels
  empty, turn it back on or bring respawns in near the ship's nearest pack.

## Verification

Full test suite, build `ek-test-rogue-1-2`, playtest.
