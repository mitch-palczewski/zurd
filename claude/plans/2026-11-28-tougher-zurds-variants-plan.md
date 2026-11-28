# Tougher Zurds: three variant builds

Experimental EK test work, not merged into `main`.

Status: approved 2026-11-28. Step 0: the 0.8 s change is committed (`e8c096a`); pushed to `origin` 2026-11-28; `e8c096a` is the base for all three blends. Blend 1 (Thieves) is built on `tinker/pursuit-zurds` (2026-11-28): A1 `42e998e`, A2 `417388c`, B5 `e3bd075`, B7 `040bdf3`. All 267 tests pass. Not pushed. Blends 2 and 3 not started.

## Context

Playtests say the Zurds aren't challenging enough. Today a Hostile Zurd only hunts and eats objects and
sculptures. It never troubles the ship, and swatting it away is easy.

The user wants to try **three blends** of harder attacks, each in its own build, to compare in
playtests:
- **Blend 1** goes on the current branch.
- **Blends 2 and 3** each get their own branch.

All three **scale with the Threat Level**: gentle at Threat 0 and full at Threat 5.

**First:** push the existing build to the repo, before any variant work.

## Current numbers (as built on `0d618ba`, for strategy)

- **Speeds** (m/s; the ship tops out at 70):
  - wander 10, feeding 10, **hunting 30**
  - Pursuit hunting 70
  - travel home: Grazer 20, Shadow 45
  - swoop 90, cloud chase 50, retreat 90, pack drift 8
  - pace scales each Zurd 0.9–1.1×, and growth slows it to 0.64× at the 4.5× size cap
- **Interest:**

  | Role | Sight | Other ranges |
  |---|---|---|
  | Grazer | 150 m | hunts within 250 m of its pack's middle; smells loose objects 600 m away; packs roam a 1500 m disc |
  | Sentinel | 200 m | circles its landmark or sculpture at 40 m |
  | Shadow | 350 m | keeps 150–300 m from the ship |
  | Pursuit | 350 m | keeps 60–100 m from the ship |

- **Attack side:**
  - a bite takes 3 s
  - Hostile at anger 0.55
  - driven off by 1 swat (timid) or 2–4 (bold)
  - each swat stuns for 2 s
  - a driven-off Zurd stays away 20 s

## Step 0: push the existing build

1. Run `git status`: the 0.8 s lock-hold change is still uncommitted. Commit it as
   `fix(player): Shortened the pedestal lock hold to 0.8 s`, after a test run, which already passed.
2. Push `tinker/pursuit-zurds` to `origin`. That includes `4b02f8d`, `5104ac5`, `4c62fc0`, `0d618ba`
   and the 0.8 s commit.
3. The collaborator docs (`claude/ek_test_branch.md`, `claude/ek_test_controls.md`) are already
   current.
4. The pushed commit is **the base** for all three blends.

## Shared piece: Threat scaling (in every blend)

- A helper gives each harder value as `lerp(gentle, full, threat / 5)`, reading the current Threat
  Level from the existing `ZurdThreat` (`scenes/characters/enemy/zurd_threat.gd`) through the
  `ZurdDirector`.
- "Gentle" is today's value. "Full" is the blend's value.
- On/off behaviours (stealing, raids, dodging and so on) use the same 0–1 factor as their *chance* or
  *strength*, so at Threat 0 they hardly happen.
- Each blend builds this helper on its own branch.

## Blend 1, "Thieves": on `tinker/pursuit-zurds`, build `ek-test`

The recommended blend. Hostile Zurds become a direct problem for the players.

- **A1, faster hunters:**
  - hunting 30 → **45 m/s**
  - Pursuit 70 → **80 m/s**
  - `ZurdMovementComponent.hunting_speed`, `pursuit.tres`
- **A2, faster bites when Hostile:** 3 s → **1.75 s** (the mouth's `eat_duration`).
- **B5, steal launches:**
  - a Hostile Zurd within its sight of the ship flies into the path of a freshly launched object
  - it catches it with the existing `catch_object` path: the object stops in the air, gets claimed and
    eaten
  - the trigger is `EventBus.object_launched`
- **B7, ship attack** (drain and bump):
  - a Hostile Zurd within **15 m** of the ship latches on and fills the launch stamina meter, using the
    existing `LaunchStamina`
  - it also bumps the ship (a push and a camera shake)
  - a swat or a ram knocks it off as usual
  - the ship is never destroyed

## Blend 2, "Raiders": new branch `tinker/zurds-raiders`, build `ek-raiders`

Pressure on the sculptures.

- **A3, harder to drive off:**
  - bold Zurds take 3–5 swats
  - stuns last 2 → 1.2 s
  - away time 20 → 12 s
- **A4, wider interest:**
  - Grazer sight 150 → 220 m
  - pack hunt radius 250 → 350 m
- **B6, pack raids:** when one Grazer in a pack turns Hostile, the whole pack goes after the same
  sculpture, each Zurd claiming a different piece through the director's existing claims.
- **B9, flanking:** Hostile Zurds head for sculptures by a path outside the camera's view, using the
  pursuit spawn's out-of-view test, and only show themselves close up.

## Blend 3, "Duelists": new branch `tinker/zurds-duelists`, build `ek-duelists`

A test of swatting skill.

- **A3, harder to drive off:** as in Blend 2.
- **B7, bumping only:** a Hostile Zurd near the ship knocks it, with no stamina drain.
- **B8, dodging:** a bold Zurd sometimes sidesteps a swat projectile coming at it. The chance rises
  with its boldness and with Threat.
- **B10, grudges:** a driven-off Zurd comes back angry instead of calm, and brings one more Zurd from
  its pack.

## Files (in every blend)

- `scenes/characters/enemy/zurd.gd`
- `zurd_movement_component.gd`
- `zurd_director.gd`
- `zurd_mouth_component.gd`
- the role `.tres` files in `data/zurd_roles/`
- B7 also touches `player_ship.gd` and `launch_stamina.gd`
- docs: `claude/ek_test_branch.md` on each branch, saying which blend it is

## Plans and commits

- **On approval:** save this as `claude/plans/2026-11-28-tougher-zurds-variants-plan.md`, plus the
  private plan-log copy and its index row.
- **Detailed questions per blend:** before each blend is built, add its detailed behaviour questions
  (exact distances, chances, the bump's strength) to that plan and get them answered.
- **Commits:**
  - each option is its own commit, so any one can be reverted
  - the blends 2 and 3 branches start from the pushed base, not from Blend 1
- **Pushing:** don't push the variant branches until asked.

## Verification

- **Tests:** each behaviour gets checks in `tests/scene/`, testing rules, not tuning:
  - a Hostile Zurd catches a launch
  - a latched Zurd fills stamina
  - a pack goes after one sculpture together
  - a dodge moves out of the path
  - a returning Zurd is angry
  - at Threat 0 the factor makes each behaviour gentle
- **Suite:** the full suite passes on each branch. The flaky cloud-chase test passes on a rerun.
- **Builds:** `build.ps1` builds each branch to its own folder, then launch it for playtest when asked.

## Blend 1: detailed questions (answered 2026-11-28: all proposals accepted)

**Threat scaling**
1. Should the factor follow the Threat **Level** in steps (0, 0.2 … 1.0), or the smooth Threat
   **score** (0–125)? *Proposed: the level, so playtesters can tell which stage they're in.*

**A1 and A2: speed and bites**
2. At Threat 0, should hunting stay at today's 30 m/s and Hostile bites at 3 s? *Proposed: yes. Pursuit
   Zurds only appear from Threat 1 anyway.*
3. Should only Hostile bites get faster, with Passive feeding staying at 3 s? *Proposed: yes.*

**B5: stealing launches**
4. **Who steals:** any Hostile Zurd that can see the launch? *Proposed: the nearest one within
   150 m, and at most one thief per launched object.*
5. **Chance:** should a launch be stolen with a chance equal to the factor (0% at Threat 0, 100% at
   Threat 5)? Or always when a thief is near, with only the reach scaling? *Proposed: the chance.*
6. **Flight:** objects brake to a stop about 60 m ahead. *Proposed: the thief flies to where the object
   will stop at swoop speed (90 m/s), so it wins only when it's already close.*
7. **Feeding:** a stolen object calms the thief by the usual `fed_calm`, as a caught object does today.
   Keep that, or make thieves stay angry? *Proposed: keep it.*

**B7: latching and bumping**
8. **Latching on:** a latched Zurd clings to the hull and moves with the ship. *Proposed: yes, it holds
   its spot on the hull.*
9. **Drain rate:** each latched Zurd adds stamina per second at full Threat. *Proposed: 8/s each.* The
   meter recovers 15/s, so it takes two Zurds to win, and three lock you out fast.
10. **How long it holds on:** until it's swatted or rammed, or does it let go by itself after a time?
    *Proposed: it lets go after 8 s and comes back later.*
11. **How many at once:** *Proposed: at most 3 latched Zurds.*
12. **Bump:**
    - *Proposed:* every 1.5 s, a sideways shove of 6 m/s plus a 0.3 s camera shake, scaled by the
      factor.
    - The projected view must never pitch or roll, so the shake would be a small sideways and
      up-down jitter only. Is that OK?
13. **Look:** what colour should a latched Zurd show? The current colours: red is Hostile, purple is
    eating. *Proposed: Hostile red with a quick pulse, so it's clear it's draining you.*
- **Built note (Blend 1):** a Hostile Zurd only goes for the ship when it has nothing to eat; objects come first. Ramming can't knock a latched Zurd off (it rides at a fixed spot, so the ship never hits it); a swat can.

## Blend 1: playtest (2026-11-28)

- The user played `ek-test-0d3d85a`: "feels great". On to Blend 2.

## Blend 2: detailed questions (answered 2026-11-28: all proposals accepted)

**Branch**
14. Blend 2 goes on a new branch `tinker/zurds-raiders`, from the pushed `e8c096a`, without Thieves.
    Its build is `ek-raiders`. *Proposed: yes, as the plan says.*

**A3: harder to drive off** (all scaled by Threat, today's values at Threat 0)
15. *Proposed:*
    - bold Zurds take 2–4 swats at Threat 0, rising to 3–5 at Threat 5
    - stuns go from 2 s to 1.2 s
    - away time goes from 20 s to 12 s
    - timid Zurds still flee at one swat

**A4: wider interest**
16. *Proposed:* Grazer sight goes from 150 m to 220 m, and pack hunt radius from 250 m to 350 m. Only
    Grazers change.

**B6: pack raids**
17. **Trigger:** when one Grazer in a pack turns Hostile, should its packmates turn Hostile too, or
    join the raid while staying Passive? *Proposed: they turn Hostile. The chance is the Threat factor,
    rolled once per raid.*
18. **Target:** *Proposed:* the raid goes for the largest sculpture within the pack's hunt radius.
    If there's none, it goes for loose objects as usual.
19. **Pieces:** each raider claims a different piece of that sculpture, using the existing claims.
    Should raiders ignore loose objects until the sculpture is gone? *Proposed: yes.*
20. **Ending:** the raid ends when the sculpture is gone or every raider has been driven off or has
    calmed. *Proposed: yes.*
21. **Look:** should raiders show anything beyond Hostile red? *Proposed: no, red is enough.*

**B9: flanking**
22. **Who:** *Proposed:* any Hostile Zurd heading for a sculpture that's on screen.
23. **Path:** *Proposed:* it first flies to a point just outside the camera's view, beside the
    sculpture. Then it dives straight in once it's within 40 m.
24. **Chance:** *Proposed:* a chance of the Threat factor per approach, so at Threat 0 they fly
    straight in as today.

## Blend 2: built (2026-11-28)

- On `tinker/zurds-raiders` (from `e8c096a`): A3 `fde62e3`, A4 `41f1262`, B6 `ce2e93d`, B9 `b42d0ca`. All 264 tests pass. Not pushed.
- Built notes: when every piece of the raided sculpture is claimed, the extra raiders go for a claimed piece too, so the whole pack swarms it. Flanking uses the base hunting speed, and a Zurd dives once it's within 40 m of its target, reaches the flank point, or the sculpture leaves the screen.

## Blend 3: detailed questions (answered 2026-11-28: all proposals accepted)

**Branch**
25. Blend 3 goes on `tinker/zurds-duelists`, from `e8c096a`, without Thieves or Raiders. Its build
    is `ek-duelists`. *Proposed: yes.*

**A3: harder to drive off**
26. The same as Raiders: 3–5 swats, 1.2 s stuns and 12 s away at Threat 5, rising from today's values.
    *Proposed: yes.*

**B7: bumping only** (no stamina drain, no latching)
27. **How it happens:** a Hostile Zurd with nothing to eat that sees the ship may charge it.
    *Proposed:*
    - the chance is the Threat factor, rolled every 2 s
    - it charges at its hunting speed and bumps the ship once on reaching it (within 15 m)
    - it bounces back about 60 m and may charge again after 8 s
    - at most 3 charge at once
28. **Strength:** *Proposed:* a 6 m/s shove away from the Zurd plus a 0.3 s shake, both scaled by the
    Threat factor. A swat or a ram during the charge stuns it as usual.

**B8: dodging**
29. **Who:** *Proposed:* any Zurd that isn't timid. Per volley, the chance of a dodge is its boldness
    times the Threat factor, so the boldest dodge every volley at Threat 5.
30. **The move:** *Proposed:*
    - when a swat volley comes within 25 m and is heading at it, it darts about 12 m sideways, across
      the volley's path, in 0.3 s
    - one dodge per volley
    - 2 s before it can dodge again, so a quick second volley can catch it
31. **Look:** *Proposed:* no extra colour. The sidestep itself shows it.

**B10: grudges**
32. **Coming back angry:** *Proposed:* with a chance of the Threat factor, a driven-off Zurd comes back
    Hostile, with its anger at the hostile threshold, instead of calm.
33. **Bringing one more:** *Proposed:*
    - a Grazer with a grudge turns one packmate Hostile as it returns
    - Shadows and Sentinels come back alone, with nothing new spawned
    - Pursuit Zurds never come back, as today
34. **After it's back:** *Proposed:* it behaves like any Hostile Zurd, which includes charging the
    ship.

## Blend 3: built (2026-11-28)

- On `tinker/zurds-duelists` (from `e8c096a`): A3 `3980507` (same change as on Raiders), B7 bump-only `17f53e4`, B8 `2584b81`, B10 `f780ef5` (test fix `c4b8cc0`), build `ek-duelists-c4b8cc0`. All 267 tests pass (the flaky cloud-chase test passed on a rerun). Not pushed.
- Changed while building: the dodge starts when a projectile is within 60 m (planned 25 m) and darts 12 m plus the Zurd's body radius in 0.2 s (planned 0.3 s). A Zurd's body radius is about 6 m and a volley reaches a Zurd 50 m away in about a quarter of a second, so the planned dodge was always hit.
- Built notes: a charge uses the base hunting speed. A grudge turns the returning Zurd's nearest calm packmate Hostile.

## Outcome (2026-11-28)

- **Kept:** Thieves and Duelists, combined on `tinker/pursuit-zurds` (plan 2026-11-28-final-thieves-duelists).
- **Dropped:** Raiders: wider Grazer interest, pack raids and flanking. Its harder-to-drive-off option stays, because Duelists has it too.
- **Deleted:** the branches `tinker/zurds-raiders` and `tinker/zurds-duelists`, and their builds.
