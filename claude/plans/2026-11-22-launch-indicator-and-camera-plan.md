# Launch indicator, object camera collision and second tuning pass plan

Status: **built 2026-11-22 with the Random slot change**, waiting for a hands-on playtest.
Build: `zurd-0.4-tinker-ek-test-6ff612a`.

Measured: the camera was inside an object on 0 of 160 launches (34% before); every catalog object
at its largest size starts clear; 13 Zurds at the start and 19 at most at Level 5. In a rendered
export the pedestal showed the "?" icon, then a chosen Archway, and Space launched that Archway.
Branch: `tinker/pursuit-zurds`, continuing from `51bf7f8`.

## Goal

Act on the second playtest:

1. Fewer Zurds again.
2. The camera no longer passes through launched objects.
3. The object indicator always shows what will really launch, and is always visible.
4. A stronger swat.

## What was found

| Issue | Cause | Evidence |
|---|---|---|
| Still too many Zurds | 18 at the start, up to 27 at Threat Level 5 | Playtest |
| Camera inside objects | Objects spawn 1.8 m ahead of the camera at up to 7× size, so large ones start around it | The camera was inside the object on 27 of 80 launches (34%), hovering or flying |
| Possible fly-through | The ship ignores a launched object until its middle is 21 m away, however large it is or however long that takes | From the code; this did not occur in the 160 measured launches |
| Indicator doesn't match | Space always launches a random object, even while the pedestal shows another. Only K fires the shown object | From the code and the Launch-Station Design Doc |
| Indicator disappears | The pedestal hides 5 s after the last press | From the code |
| Swat could be stronger | Currently throws a Zurd about 33 m | Playtest |

## Proposed changes

### 1. Fewer Zurds

| | Now | Proposed |
|---|---:|---:|
| Grazers | 12 | 8 |
| Sentinels | 4 | 3 |
| Most Sentinels at once | 6 | 4 |
| Shadows | 2 | 2 |
| **Starting total** | **18** | **13** |

| Threat level | Pursuit cap now | Proposed | Seconds between waves now | Proposed | Wave size now | Proposed |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 1 | 1 | 25 | 30 | 1 | 1 |
| 2 | 3 | 2 | 20 | 25 | 1 | 1 |
| 3 | 4 | 3 | 16 | 20 | 2 | 1 |
| 4 | 6 | 4 | 13 | 16 | 2 | 2 |
| 5 | 9 | 6 | 10 | 13 | 3 | 2 |

The most Zurds at Level 5 falls from 27 to 19.

### 2. Camera and launched objects

- Each object spawns far enough ahead that its own collider, at its launch size, starts clear of the
  camera and ship.
- The ship starts colliding with a launched object as soon as the two no longer overlap, instead of
  waiting for the 21 m distance.

### 3. An always-visible selector with a Random slot

- The pedestal stays up at all times and always shows **what the next launch will be**.
- **Both** launch buttons (Space and K) fire the current selection.
- The selector's list is **Random**, then every catalog object. J and L step through it and wrap.
- **Random** is the starting selection and shows a placeholder "?" icon, to be replaced graphically
  later. While it's selected, each launch fires a random object.
- A chosen object stays selected until someone changes it. There is no timeout.
- Launch size stays random, as the design doc specifies.

A guest who only presses the big button still gets a variety of objects, and the display is truthful.

### 4. Stronger swat

- Knockback rises from 70 to 120 m/s, throwing a Zurd about 57 m instead of 33 m.
- A driven-off Zurd flees at 90 m/s instead of 70.

## Files to touch

| File | Change |
|---|---|
| `scenes/world/game_systems.tscn` | Zurd counts |
| `scenes/characters/enemy/zurd_threat.gd` | Pursuit caps and waves |
| `scenes/characters/enemy/zurd.gd`, `zurd.tscn` | Knockback and flee speed |
| `scenes/characters/player/launch_object_component.gd` | Clear spawn distance, overlap-based collision |
| `scenes/characters/player/launch_station.gd` | Shared selection with a Random slot, no timeout |
| `scenes/characters/player/launch_preview.gd` | Placeholder Random icon |
| `scenes/characters/player/player_ship.tscn` | Connects both launch buttons to the shared selection |
| `tests/scene/test_launch_station.gd` | Updated for the new, intended indicator rules |
| `tests/scene/test_launch_clearance.gd` (new) | Camera and overlap checks |

## Steps

1. Reduce the Zurd counts and strengthen the swat.
2. Spawn objects clear of the camera and restore collision on separation.
3. Build the shared indicator and update its tests.
4. Rerun the camera measurement, run the full suite and export a new build.

## Risks

- **Launch position changes.** Large objects will start farther ahead, so they may appear to launch
  from a little farther out and can reach nearby scenery sooner.
- **Design doc.** This replaces the doc's "pilot always random, preview hides" rules on this branch.
  The team's doc should change only if you merge this.
- **Two people, one indicator.** Pilot and station share it, so either player's launch advances it.

## Verification

- Camera measurement: 0 of 160 launches put the camera inside an object.
- A ship flying into a just-launched object collides with it.
- Automated checks: the launched object is always the one shown, from either button, chosen or
  random, and the pedestal stays visible for the whole session.
- The full test suite passes, then a hands-on playtest of the exported build.

## Open questions

1. Are 13 starting Zurds and 19 at most right? **Recommended: yes.**
2. Should both launch buttons fire the one object shown on an always-visible "up next" pedestal?
   **Recommended: yes.**
3. After choosing with J or L, should the choice return to random? **Answered: no.** A permanent
   Random slot with a placeholder icon is part of the selector, and a choice stays until changed.
4. Is a swat of about 57 m right? **Recommended: yes**, then tune by feel.

Questions 1, 2 and 4 were answered yes on 2026-11-22.
