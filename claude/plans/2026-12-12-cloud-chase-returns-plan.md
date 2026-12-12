# Cloud chase returns (plan, 2026-12-12)

## Goal

When a cloud forms, the Zurds no longer get blasted away from the ship. Instead, as in iteration
2.1 (Zurd Core Design Doc §12.5), every Zurd near the new cloud drops what it's doing and
races after it, snaps at it, bounces off spinning, comes back for another go, and after a while
gives up and goes home. The players get a comic moment, and the Zurds are busy for a bit, which
gives them some breathing room.

## What we're bringing back

The chase was removed in `d10aea2` (2026-12-01) because the blast had replaced it. The removed code
is small and self-contained, so it can mostly be restored as it was:

- `Zurd.start_cloud_chase(cloud, body_radius)`: drop the target, turn calm, anger down to the calm
  threshold, chase for `chase_time`.
- `_process_cloud_chase`: fly at the cloud's middle (`process_fly_to`, `chase_speed` × size factor);
  on reaching it, `_bounce_off`: knocked away and up at `bounce_speed`, spinning at `bounce_spin`
  for `bounce_time`; then back in for another go. It can't eat the cloud. `cloud_bounces` counts
  the bounces (tests).
- `is_chasing_cloud()`, and the places that respect it: no catching thrown objects, no stealing,
  no hostility updates and no rallying packmates while chasing; drive-off, `start_leaving` end it.
- `ZurdDirector._on_cloud_formed`: every Zurd that isn't driven off and is within `chase_radius`
  (300 m) of the cloud body chases it, seen or not (decision 5; 2.1 went by sight).
- Tunables (the old values): `chase_time` 15 s, `chase_speed` 50 m/s, `bounce_time` 0.8 s,
  `bounce_speed` 25 m/s, `bounce_spin` 12 rad/s.

## What's new compared with 2.1

- **A visible snap** (the old chase only bounced). The Zurd has no jaw, so the placeholder snap is a
  quick squash-and-stretch of its body mesh (`snap_time`, about 0.2 s: squashed flat then stretched
  long) at the moment it reaches the cloud, just before the bounce. A short lunge (a burst of speed
  over the last few metres, `snap_lunge_distance`) sells the bite. The real modelled Zurd can
  replace this with a jaw animation later.
- **Spinning on a random axis**: the old spin turned only around the Zurd's own up axis. The bounce
  reuses the stun's tumble (`_knock_back`, a random tilted axis), so it cartwheels off the cloud.
  It turns upright again as it flies back in, the way it does after a stun.
- **Latched and charging Zurds** let go of the ship and stop their attack when they start chasing
  (ship attacks didn't exist in 2.1).
- **Colour while chasing**: none (calm look).

## What happens to the blast's other parts (the main decisions, see questions 1-4)

The blast does more than knock Zurds away. My recommendation, so that only the knocking changes and
the difficulty curve tuned on 2026-12-06 stays as it is:

| Part of the blast | Recommendation |
|---|---|
| Knocking Zurds away (`expel`, `knock_away`, the drift and shrink) | **Removed**, with its tunables and `is_expelled` |
| Threat score cut to half (`blast_threat_keep`) | **Kept**, on every new cloud |
| The calm that grows with the cloud's size (`blast_calm_time`, `blast_calm_sizes`; no new threats) | **Kept** |
| Grazer return during the calm, cast top-up when it ends, a level waiting for the calm | **Kept** (with nobody expelled they rarely do anything, but driven-off Pursuit Zurds and lost Grazers still need them) |
| The white shell from the ship (`SculptureFx`, `EventBus.cloud_blast`) | **Removed** (no blast to show); the world's super-saturated pulse stays |
| `blast_radius` | **Becomes `chase_radius`**, measured from the cloud, not the ship |

Renames that follow: `cloud_blast()` → `cloud_calm()` (cuts the Threat and starts the calm; tests
and the F9 cheat path still call it), `is_post_blast_calm` → `is_post_cloud_calm`,
`get_blast_calm_time` → `get_cloud_calm_time`, the `blast_*` exports → `cloud_*`, the export group
"Cloud Blast" → "After a Cloud", and the testing HUD's "calm after cloud blast" → "calm after
cloud".

## Files to touch

- `scenes/characters/enemy/zurd.gd`: restore the chase (plus snap, tumble, attack ending); remove
  `expel`, `knock_away`, `_process_expelled` and the blast drift tunables.
- `scenes/characters/enemy/zurd_director.gd`: `_on_cloud_formed` starts chases and the calm; renames;
  drop `blast_radius` and the expel check in claims.
- `scenes/characters/enemy/zurd_movement_component.gd`: comment only (fly-to used by the chase again).
- `scenes/sculpture/sculpture_fx.gd`, `scripts/autoload/event_bus.gd`: remove the shell and the
  `cloud_blast` signal.
- `scenes/ui/hud/zurd_testing_hud.gd`: the calm line; a "chasing the cloud" count.
- Any `.tscn` that overrides a renamed or removed export (I'll grep `game_systems.tscn`, the worlds
  and `sandbox/`).
- Tests (below), `tests/README.md`.
- `claude/design/Zurd Core Design Doc.md` §12.5 and §12.9 (the chase is back, the blast's knock is
  gone), `CLAUDE.md` (Enemy: "Cloud blast" paragraph becomes "Cloud chase"; the `EventBus` list;
  Progression/RoundKeeper mentions of the blast calm).

## Steps

1. Restore the chase in `Zurd` and `ZurdDirector` from `d10aea2`, adjusted to today's code (latching,
   charging, the size factor, colour).
2. Add the snap (squash-and-stretch plus lunge) and the tumbling bounce.
3. Remove the knock-away and shell; rename the calm.
4. Tests and docs.
5. Run the full suite; you playtest the look (the snap and spin need eyes, not tests).

## Tests

- **Restored** (in a renamed `tests/scene/test_cloud_chase.gd`, from the old
  `test_zurds_that_see_a_new_cloud_chase_it_then_go_home`): a Zurd near a new cloud chases it, seen or not,
  drops hostility and target, anger at the calm threshold; one beyond `chase_radius` carries on; it
  reaches the cloud and bounces off; it can't eat the cloud; it gives up after `chase_time` and
  heads home.
- **New:** a latched Zurd lets go of the ship when it starts chasing; a driven-off Zurd ignores the
  cloud; a chasing Zurd doesn't catch a thrown object or steal a launch; every role chases
  (Pursuit included).
- **Kept from `test_cloud_blast.gd`** (moved into the same file, renamed): the calm grows with the
  cloud; a direct call gets the whole calm; the Threat keeps half and nothing else is cleared; no
  provocations count during the calm; Grazers return and the cast is topped up after it; a second
  cloud restarts the calm.
- **Removed:** the expel and knock-away tests (`test_cloud_blast.gd`, two checks in
  `test_zurd_colour.gd`); `test_round.gd` and `test_neighbour_pack.gd` updated for the renames.

## Risks

- The cloud starts rising after 0.8 s and climbs for 40 s toward 1000+ m; a 15 s chase at 50 m/s
  pulls the chasers well above their usual heights, and they'll fly home from up there (as in 2.1,
  where this read as "they scatter back home"). If it looks wrong, `chase_time` is the knob.
- With no knock-away, a Hostile Zurd that *can't* see the cloud keeps hunting right through the
  calm (the calm only stops new threats). That is how 2.1 behaved, but the blast hid it.
- Squash-and-stretch on the mesh must not fight `set_size`'s scaling: it will scale on top of the
  size, and restore exactly when done.

## Decisions (answered 2026-12-12)

1. The Threat cut to half on every new cloud stays.
2. The calm after a cloud stays.
3. The white shell is removed.
4. The knock-away code is removed completely (no toggle).
5. **Every Zurd nearby chases, seen or not**: every Zurd within `chase_radius` (300 m, the old
   `blast_radius`) of the new cloud that isn't driven off. This replaces the sight rule of 2.1 above.
6. Calm look while chasing (no colour of its own).
7. Pursuit Zurds chase too, then go back to hunting.
8. The snap is a squash-and-stretch of the body plus a short lunge.
9. The bounce tumbles on a random axis.
10. `chase_time` 15 s, with the old speeds.

## Amendment after the first playtest (2026-12-12)

The Zurds fell behind: the cloud climbs to 1000-1550 m and out to a 1.2-3.5 km ring in 40 s, about
130 m/s at its fastest, against a 50 m/s chase (less for big Zurds). Asked to make them keep up, the
chase now moves each Zurd along with the cloud (its speed measured each physics frame) and closes in
at `chase_speed` on top of that (`process_fly_to`'s carry), so it keeps up at any size. A bounce
eases back to the cloud's motion rather than to a stop (`process_stunned` takes a carry). Test
added: even a Zurd at its biggest is still bouncing off the cloud late in the chase, when the cloud
out-flies it.

## Amendment: passing clouds pick up chasers (2026-12-12)

Zurds the cloud flew past didn't join. Asked for this, with answers: only while the cloud rises
(`CloudSky.get_rise` below 1); within `chase_radius` (300 m, in 3D) and in the Zurd's sight; and a
Zurd may chase the same cloud again after a rest (`Zurd.chase_rest`, 10 s; `Zurd.may_chase`). The
director checks every 0.25 s (`_pick_up_chasers`, also during the calm) and finds the sky by the new
group `CloudSky.GROUP`. Tests added: a passed Zurd in sight joins, one out of sight or far below
doesn't; a Zurd that gave up rejoins only after its rest; a cloud in its orbit picks up no one.

## Amendment: a chase lasts 14-18 s (2026-12-12)

Asked for: `Zurd.chase_time` is now a range (`Vector2(14, 18)`), rolled each time a Zurd starts a
chase (`get_chase_length`), so the chasers don't all give up at once. Test added: each chase's length
falls in the range and they differ between Zurds.

## Amendment: biting into the cloud itself (2026-12-12)

Zurds snapped at the air near the cloud: the bite was a sphere of half the cloud's longest side
around its middle, mostly empty for a long or L-shaped cloud. Asked for them to lunge into the cloud
itself, the Zurd now goes for the nearest of the cloud's objects (its mouth, not its middle, at that
object's centre) and snaps once its mouth is `bite_depth` (1.5 m) into one of the object meshes' boxes
as the cloud has grown and turned them (past the middle of a thin one). The mouth's path since the
last frame counts, so a fast Zurd can't skip over a small object. The old sphere stays only for a
cloud with no meshes. Test added: the bite point is inside one of the cloud's objects.
