# Pursuit build playtest tuning plan

Status: **built 2026-11-22 with every recommendation below**, waiting for a hands-on playtest.
Build: `zurd-0.4-tinker-pursuit-tuned-2fa4774`.

Measured headless: 119 of 119 colliding pairs stuck; 18 Zurds at the start and 27 at Level 5; after
180 swats in random directions in `zurd_world01`, no Zurd was broken or below the ground. The head
collider is 6.5 m in radius, which also covers the model's bobbing.
Branch: `tinker/pursuit-zurds`, continuing from `af4d54d`.

## Goal

Act on the first playtest of the Pursuit build:

1. Fewer Zurds.
2. A swat that visibly throws Zurds back.
3. Objects that stick together reliably.
4. A ship camera that can't pass through a Zurd's head.

## What was found

| Issue | Cause | Evidence |
|---|---|---|
| Too many Zurds | 23 start in the world, and Threat adds up to 12 more | 35 Zurds at Level 5 |
| Weak swat | A swat pushes at only 8 m/s and eases to a stop | About 4 m of travel per hit |
| Unreliable sticking | An object must register 2 separate collisions, but many objects hit once and bounce away | 79 test pairs collided: 51 stuck, 28 (35%) bounced apart |
| Camera clipping | The head model is about 11.3 m wide, but its collider is a 6.5 m wide sphere | 98% of the model's vertices are outside the collider |

With objects fusing on the first collision, the same test stuck 79 of 79 pairs.

## Proposed changes

### 1. Fewer Zurds (about 25% fewer)

| | Now | Proposed |
|---|---:|---:|
| Grazers | 15 | 12 |
| Sentinels | 5 | 4 |
| Most Sentinels at once | 8 | 6 |
| Shadows | 3 | 2 |
| **Starting total** | **23** | **18** |

| Threat level | Pursuit cap now | Proposed | Seconds between waves now | Proposed | Wave size now | Proposed |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 2 | 1 | 20 | 25 | 1 | 1 |
| 2 | 4 | 3 | 15 | 20 | 2 | 1 |
| 3 | 6 | 4 | 12 | 16 | 2 | 2 |
| 4 | 9 | 6 | 10 | 13 | 3 | 2 |
| 5 | 12 | 9 | 8 | 10 | 3 | 3 |

The most Zurds at Level 5 falls from 35 to 27.

### 2. A dramatic swat

- Knockback rises from 8 m/s to about 70 m/s, throwing a Zurd roughly 35 m instead of 4 m.
- A swatted Zurd tumbles while it flies back, so the hit reads clearly.
- The final swat throws it the same way before it flees, and it flees faster (70 m/s, up from 40).
- Ramming uses the same reaction, because it already counts as a swat.
- Swats needed to drive off a Zurd stay the same.

### 3. Reliable sticking

- Objects fuse on their **first** collision with another object or sculpture (`hits_to_fuse` from 2
  to 1, set in `game_systems.tscn`).
- Sculptures will grow faster, and clouds will form sooner, because fewer objects get away.

### 4. Solid Zurd heads

- The Zurd's body collider grows to fit the head model and is centred on it (about 6.4 m radius, set
  from a measurement of the mesh so the camera stays outside it). It still scales as a Zurd grows.
- The mouth moves to the front of the head, and the area that catches thrown objects grows, so
  eating and catching keep working with the larger body.
- The personal-space setting is reduced so that Zurds keep about the same spacing relative to their
  now-accurate size, without spreading too far apart.
- Objects will also bounce off the visible head instead of passing partly through it.

## Files to touch

| File | Change |
|---|---|
| `scenes/world/game_systems.tscn` | Zurd counts, `hits_to_fuse` |
| `scenes/characters/enemy/zurd_threat.gd` | Pursuit caps, wave timing and sizes |
| `scenes/characters/enemy/zurd.gd` | Knockback, tumble, thrown drive-off |
| `scenes/characters/enemy/zurd.tscn` | Head collider, mouth, hit area, retreat speed, personal space |
| `tests/` | Tests that relied on two hits set that value themselves; new swat and head-collider checks |

## Steps

1. Reduce the Zurd counts and Threat response.
2. Build the stronger swat.
3. Make objects fuse on first contact and rerun the sticking measurement.
4. Fit the head collider, mouth and hit area, then check feeding still works.
5. Run the full test suite and export a new build.

## Risks

- **Bigger head collider.** This is the riskiest change, because it touches eating, catching,
  spacing and terrain clearance. The existing Zurd tests cover these.
- **First-touch fusing.** Grazing contacts will fuse too, so sculptures may look more haphazard.
- **Knockback into scenery.** A thrown Zurd stops at solid scenery instead of passing through it.
- **Ship shoved by Zurds.** A Zurd can't push the ship through the ground, but contact will feel
  firmer now that the collider matches the model.

## Verification

- Sticking measurement: every colliding pair fuses.
- Automated checks: a swat moves a Zurd at least 25 m, the ship's camera can't get inside the head
  model when flown straight into it, and feeding and catching still work.
- The full test suite passes.
- Hands-on playtest of the exported build.

## Open questions

1. Are the proposed Zurd counts right? **Recommended: yes**, about 25% fewer.
2. Should objects fuse on first contact? **Recommended: yes.** It was the only setting tested that
   stuck every colliding pair.
3. Is about 35 m of swat knockback the right starting point? **Recommended: yes**, then tune by feel.
4. Should the larger head collider also block objects, not just the camera? **Recommended: yes**, so
   objects and the ship both react to the head you can see.
