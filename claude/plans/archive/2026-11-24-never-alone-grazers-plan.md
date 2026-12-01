# Never-alone Grazers plan

Status: approved 2026-11-24 with every recommendation; built as `a4d580f`. Branch: `tinker/pursuit-zurds` (the experimental EK test build, not merged into `main`).
Builds on `2026-11-24-gentle-cloud-blast-plan.md`.

## Goal

The world should never feel empty, and something should always be grazing near the player:

1. After a cloud, the world refills with calm, roaming Zurds quickly and out of view, not after 30 s.
2. At all times, not only after a cloud, there are Grazers within sight range of the ship.

## How it works today

- A cloud's blast knocks every Zurd within 300 m away; they drift off and despawn. For 30 s nothing
  spawns, then the cast is topped up to its starting counts out of view.
- Grazers live in 4 packs of 3 that roam a 1,500 m disc around the world's centre at 8 m/s. The ship
  flies at up to 70 m/s and can leave the disc, so it can easily be far from every pack.
- The Zurds near the ship are usually the ones the blast takes, so the area around the player empties.

## Proposed changes

### 1. Calm Grazers ride out the blast

Within 300 m, every Zurd is still knocked back and tumbles, as now. Afterwards:

- **Calm Grazers** recover where they land and go back to grazing. They don't despawn.
- **Hostile Zurds, Shadows, Sentinels and Pursuit Zurds** drift off and despawn, as now.

So the blast clears the threats, and the "natural habitants" stay.

### 2. Grazers return during the calm

- From 5 s after the blast, missing Grazers return one at a time, every 2 s, until the 12 are back.
- Each spawns just outside the camera's view, 200 to 350 m from the ship, and joins the nearest pack.
- Shadows, Sentinels and Pursuit waves still wait for the end of the 30 s calm, so the calm stays a
  break from threats.

### 3. A neighbour pack that follows the player

One of the 4 packs becomes the **neighbour pack**. It always grazes within reach of the ship:

- It picks its roam spots within 150 to 400 m of the ship, wherever the ship is, even off the disc.
- If the ship leaves it more than 600 m behind, and none of its members is in view, the pack moves to a
  spot just outside the camera's view, 200 to 350 m from the ship, and drifts in from there.
- It still smells and goes after loose objects, like any pack.

The other 3 packs roam the disc as now.

## Files to touch

| File | Change |
|---|---|
| `scenes/characters/enemy/zurd.gd` | A blasted calm Grazer recovers after the knock instead of drifting off |
| `scenes/characters/enemy/zurd_director.gd` | Which Zurds the blast removes; Grazer trickle during the calm; neighbour pack roaming and catch-up; new settings |
| `tests/scene/test_cloud_blast.gd` | Updated for Grazers that stay and the trickle |
| `tests/scene/test_zurds.gd` or a new `tests/scene/test_neighbour_pack.gd` | Neighbour pack checks |

## Steps

1. Confirm the tree is clean apart from this plan.
2. Calm Grazers recover after the blast.
3. The Grazer trickle during the calm.
4. The neighbour pack.
5. Tests, full suite, a scripted check in the full world, commit to the tinker branch, export.

## Tests

- A calm Grazer near the ship is knocked and tumbles, then is still there and grazing after the knock.
- A Hostile Grazer, a Shadow and a Sentinel near the ship still despawn.
- During the calm, missing Grazers return one at a time, each out of view, and no Shadow, Sentinel or
  Pursuit Zurd appears.
- The neighbour pack's roam spots are within its range of the ship, even with the ship off the disc.
- With the ship moved far away, the neighbour pack catches up, out of view.

## Risks

- **The neighbour pack in the way:** Grazers near the ship turn Hostile at mess near the ship, so the
  player will meet them more often. That is the point, but it also raises Threat more often.
- **Pops:** a catch-up move happens only when no member is in view, so it shouldn't be seen.
- **Pack spacing:** the neighbour pack ignores the other packs' spacing when it follows the ship, so
  it can pass through another pack.

## Verification

The full test suite passes, and a scripted run counts the Zurds near the ship before and after a
blast and while flying far. The feel needs your playtest.

## Open questions

1. Should calm Grazers ride out the blast (knocked and tumbling, then stay)? **Recommended: yes.**
   Alternative: every Zurd within 300 m leaves, as now.
2. Should Grazers return during the calm, from 5 s after the blast, one every 2 s? **Recommended:
   yes.**
3. Should Shadows, Sentinels and Pursuit waves still wait out the 30 s calm? **Recommended: yes.**
4. Should one of the 4 packs follow the player as a neighbour pack, grazing 150 to 400 m from the
   ship? **Recommended: yes.** Alternative: an extra fifth pack of 3, making 15 Grazers.
5. Should the neighbour pack catch up out of view when left more than 600 m behind? **Recommended:
   yes.**
