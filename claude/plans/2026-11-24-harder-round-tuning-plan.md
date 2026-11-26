# Harder round tuning plan

Status: approved 2026-11-24 with every recommendation except question 2: clouds need **25** objects
(not 30). Branch: `tinker/pursuit-zurds` (the experimental EK test build, not merged into `main`).

## Goal

Act on the playtest of build `517a526`:

1. More wandering Zurds (Grazers) again.
2. Clouds are too easy to make.
3. Zurds should interfere a little more.
4. Launching should cost more stamina.

Tuning only: no new behavior, no new code paths.

## Proposed changes

### 1. More wandering Zurds

Grazers were cut from 12 to 8 on 2026-11-22 (launch indicator plan). This puts them back.

| | Now | Proposed |
|---|---:|---:|
| Grazers | 8 | 12 |
| Packs | 3 | 4 |
| **Starting total** | **13** | **17** |

The fresh cast after a cloud blast uses the same counts.

### 2. Harder clouds

| | Now | Proposed |
|---|---:|---:|
| Objects a sculpture needs to become a cloud | 20 | 30 |

### 3. More aggressive Zurds (about 25-35% stronger)

| | Now | Proposed | Effect |
|---|---:|---:|---|
| Anger to turn Hostile | 0.6 | 0.5 | Zurds turn Hostile sooner |
| Grazer anger per extra object in view | 0.12 | 0.16 | Packs react to mess faster |
| Shadow anger per launch it sees | 0.08 | 0.11 | Shadows react to launching faster |
| Sentinel anger as its sculpture grows | 0.10 | 0.13 | Sentinels defend sculptures harder |
| Seconds a calm Zurd takes per bite | 4.0 | 3.0 | Zurds eat loose objects and sculptures faster |
| Threat added per launch a Zurd sees | 1.0 | 1.5 | Pursuit waves come sooner |

### 4. Heavier stamina tax

| | Now | Proposed |
|---|---:|---:|
| Stamina per launch | 10% | 13% |
| Quick launches before the 5 s lockout | 10 | 8 |
| Refill rate per second | 15% | 15% (unchanged) |

## Files to touch

| File | Change |
|---|---|
| `scenes/world/game_systems.tscn` | Grazer and pack counts, cloud threshold |
| `data/zurd_roles/grazer.tres`, `shadow.tres`, `sentinel.tres` | Anger amounts |
| `scenes/characters/enemy/zurd.gd` | Hostile threshold, bite time defaults |
| `scenes/characters/enemy/zurd_threat.gd` | Threat per launch |
| `scenes/characters/player/launch_stamina.gd` | Stamina per launch |

## Steps

1. Confirm the tree is clean apart from this plan.
2. Change the values above.
3. Run the full test suite in the build checkout; fix any test that hard-coded one of these numbers.
4. Commit to the tinker branch and export a new EK build.

## Risks

- **Too much at once.** Four harder settings together may overshoot. Each is a single number, so it is
  easy to pull back after the playtest.
- **Performance.** Four more Zurds cost a little frame time; 17 is below the 18 that ran before.

## Verification

The full test suite passes. The feel needs your playtest.

## Open questions

1. Grazers from 8 to 12 in 4 packs? **Recommended: yes.**
2. Cloud threshold from 20 to 30 objects? **Recommended: yes.** Alternative: 25 for a smaller step.
3. All five aggression changes together? **Recommended: yes.** Alternative: only Hostile sooner and
   faster eating.
4. Threat per seen launch from 1.0 to 1.5, so Pursuit Zurds arrive sooner? **Recommended: yes.**
5. Stamina per launch from 10% to 13% (8 launches to lockout), refill unchanged? **Recommended: yes.**
   Alternative: 12.5% and a slower refill (12% per second).
