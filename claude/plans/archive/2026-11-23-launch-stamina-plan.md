# Launch stamina prototype plan

Status: approved and built. Branch: `tinker/pursuit-zurds` (the current EK build).

## Goal

Replace the launch cooldown with a stamina bar the players must manage. They can fire as fast as they
can press, but each launch spends stamina, so choosing when to burst and when to wait becomes part of
building clouds. Swatting costs nothing.

## How launching works today

- Each launch button (`PilotLaunch`, `StationLaunch`) has its own 0.5 s cooldown.
- One press fires one object. Holding the button does not repeat.
- A sculpture becomes a cloud at 20 parts (`cloud_threshold_count` in `game_systems.tscn`).

## Proposed behavior

- **One shared bar:** the ship has 100 stamina, shared by both launch buttons.
- **Cost:** every launch costs 10, whatever the object, so a full bar is 10 launches.
- **No cooldown:** both launch cooldowns are removed. One press still fires one object.
- **Recharge:** after 1 s without a launch, stamina refills at 10 per second, so empty to full takes
  about 11 s. Launching steadily, the bar sustains about one object every 2 s.
- **Running out:** at empty the launcher is exhausted and won't fire until stamina is back to 30, about
  4 s. Pressing launch while exhausted, or without enough stamina, fires nothing and does not delay the
  recharge.
- **Pace:** the fastest route to the 20 parts of a cloud becomes two full bursts with one refill, about
  15 s if nothing is eaten and every object lands on the sculpture.
- **Swat:** unaffected.
- **Display:** a new line under `threat` in the existing testing readout, in the same style:
  `stamina  ███████░░░ 70/100`, adding `EXHAUSTED` while locked out.

## Files to touch

- New `scenes/characters/player/launch_stamina.gd`: the pool, spending, recharge and exhaustion, with
  its tunables in the Inspector.
- `scenes/characters/player/player_ship.tscn`: add the stamina node and connect both launch stations.
- `scenes/characters/player/launch_station.gd`: remove the cooldown and spend stamina to fire.
- `scenes/ui/hud/zurd_testing_hud.gd`: the stamina line.
- `tests/scene/test_launch_station.gd`: replace the cooldown test.
- New `tests/unit/test_launch_stamina.gd`.

## Steps

1. Confirm the tree is clean apart from this plan.
2. Add the stamina node and connect it to the stations.
3. Add the readout line.
4. Update and add tests, then run the full suite in the build checkout.
5. Measure a full-bar burst, then commit to the tinker branch and export a new build.

## Tests to add

- A launch spends its cost, and a press without enough stamina fires nothing.
- Presses in quick succession each fire, with no cooldown.
- Both launch buttons draw from one bar.
- Recharge waits for its delay, then refills to the maximum and no further.
- Exhaustion blocks launches until the recovery level.
- A blocked press does not delay the recharge.
- Swatting spends no stamina.

## Risks

- **Objects fusing at the muzzle:** sticking now takes one hit, and rapid launches start from the same
  point, so a fast burst may fuse before it leaves the ship. The build step measures this. If it happens,
  the fix needs a separate decision and is not part of this plan.
- **Threat and anger rise faster:** each launch a Zurd sees raises both, and bursts concentrate them.
  This may be good pressure, or may need retuning after playtesting.
- **Two players compete for one bar.** That may be good teamwork or frustrating.

## Verification

Run the full test suite, then fire a scripted full-bar burst in the game world and confirm the launch
count, the recharge timing, and whether any objects fuse at the muzzle. The strategy and feel still need
a playtest.

## Decisions (approved 2026-11-23)

1. A full bar is 10 launches.
2. Recharge is a 1 s pause, then about 10 s to refill.
3. Running out locks launching until the bar is back to 30.
4. Every object costs the same.
5. Each launch stays one press.
6. Both launch buttons share one bar.
7. This goes on the current EK build.

## Measured result (2026-11-23)

Twelve 10-object bursts at each press rate, in empty space. Counts are fuse and combine events, so they
are approximate per object.

| Press rate | Launched | Joined | Joined within 25 m of the ship |
|---|---|---|---|
| 30 per second | 120 | 121 | 116 |
| 10 per second | 120 | 108 | 54 |
| 6 per second | 120 | 106 | 20 |

The muzzle-fusing risk is real at fast press rates.

## Follow-up (approved 2026-11-23)

A launched object can't stick to anything for its first 0.5 s (`MassManager.launch_no_stick_time`). It
still bounces. When the time ends, anything it is still touching counts as a hit, because contacts are
only reported when they begin.

## Follow-up 2 (approved 2026-11-23)

After the first playtest, stamina drained too quickly and the bar should visibly tick down.

- A launch now costs 5, so a full bar is 20 launches, enough for one 20-part cloud if all of them land.
- The shown bar and number tick down to the real value at 40 per second instead of jumping. Launching
  always goes by the real value. The refill is unchanged.

## Follow-up 3 (requested 2026-11-23)

Stamina should refill faster and gradually, with no cooldown of any kind.

- The refill starts immediately, with no pause after a launch (`recharge_delay` 0).
- It refills at 15 per second, so empty to full takes about 7 s and steady launching is free up to 3 per
  second.
- Running out no longer locks launching (`recover_at` 0). The ship can fire again as soon as the bar
  holds one launch's cost, about 0.33 s after empty.
- The launch cost stays at 5.

## Follow-up 4 (requested 2026-11-23)

Running out is now punished. When a launch leaves less than one launch's cost, the ship can't launch for
5 s (`exhaust_time`, replacing `recover_at`). The bar keeps refilling during those 5 s, so it comes back
at about 75. Launching without running out has no lockout.

## Follow-up 5 (requested 2026-11-23)

The bar is reversed: it is a meter that builds up, replacing the earlier sections' full bar.

- It starts at 0/100 and each launch adds 10, so 10 launches in a row fill it.
- It falls steadily at 15 per second with no pause, so launching up to 1.5 objects per second never
  fills it.
- A launch that reaches 100 locks launching for 5 s (`exhaust_time`). The meter keeps falling meanwhile,
  so it comes back at about 25.
