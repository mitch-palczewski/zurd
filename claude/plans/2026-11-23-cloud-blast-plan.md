# Cloud blast plan

Status: approved 2026-11-23 with the decisions at the end, which override the proposal where they
differ. Branch: `tinker/pursuit-zurds` (the experimental EK test build, not merged into `main`).

## Goal

Make forming a cloud the payoff of a round. The new cloud releases a blast that throws every Zurd far
from the ship, removes them once they leave the players' view, and resets the world for the next round.

## How it works today

- A new cloud fires `EventBus.cloud_formed`. Zurds that can see it chase it for a while, then go home.
- Pursuit Zurds can already fly away and despawn (`Zurd.start_leaving`). Other Zurds never despawn.
- The cast spawns once, when the world starts (`ZurdDirector._spawn_cast`).
- Threat rises with provocation and drains slowly (`ZurdThreat`).
- Nothing else in the world resets. `CLAUDE.md` and `ONBOARDING.md` record a team decision that the world
  never resets between groups, so this is an experiment on the tinker branch and would need the team's
  agreement before it reached `main`.

## Proposed behavior (each default is open below)

1. **Blast:** when any cloud forms, a placeholder white shockwave expands from the ship.
2. **Expel:** every Zurd in the world drops what it is doing, calms, and is thrown directly away from the
   ship, tumbling, at about 150 m/s.
3. **Despawn:** a thrown Zurd is removed as soon as it is out of the camera's view. One that stays in
   view is removed at 900 m, so none can linger. Zurds already out of view are removed at once.
4. **Reset:** Threat and stamina return to 0. Loose objects and unfinished sculptures shrink away over
   about 1 s. Clouds stay in the sky, and the ship stays where it is.
5. **Calm:** no Zurds for 30 s, including Pursuit waves.
6. **Return:** a fresh starting cast then spawns outside the camera's view.

A second cloud during the calm plays the blast again and restarts the 30 s.

## Files to touch

- `scenes/characters/enemy/zurd_director.gd`: runs the blast, the calm and the fresh cast; clears packs,
  claims and Sentinel assignments. A `cloud_blast_enabled` setting keeps the old chase available.
- `scenes/characters/enemy/zurd.gd`: the thrown state and its despawn rule, for every role.
- `scenes/characters/enemy/zurd_threat.gd`: a `reset`.
- `scenes/characters/player/launch_stamina.gd`: a `reset`.
- `scenes/sculpture/mass_manager.gd`: clears loose objects and unfinished sculptures, never clouds.
- `scenes/sculpture/sculpture_fx.gd`: the placeholder shockwave and shrink.
- New `tests/scene/test_cloud_blast.gd`; existing cloud-chase tests turn the blast off.

## Steps

1. Confirm the tree is clean apart from this plan.
2. Add the thrown state and despawn rule.
3. Add the reset to Threat, stamina and the world's objects.
4. Add the calm and the fresh cast.
5. Add the placeholder effect.
6. Add tests, run the full suite in the build checkout, commit to the tinker branch and export.

## Tests to add

- A cloud throws every Zurd, of every role, away from the ship.
- A thrown Zurd despawns out of view, and at the distance limit while in view.
- Threat and stamina return to 0.
- Loose objects and unfinished sculptures are removed; clouds stay.
- Objects launched after the blast are not removed.
- No Zurd or Pursuit wave appears during the calm, and a second cloud restarts it.
- The fresh cast arrives after the calm, outside the camera's view, with working packs.
- With the blast off, the old cloud chase still works.

## Risks

- **Removing objects mid-physics:** a cloud forms inside the mass manager's queue, so clearing must wait
  until that queue has finished, or it could touch freed objects.
- **A stall at the blast:** removing many objects at once may hitch, so removal is spread over frames.
- **Pacing:** with a 30 s calm after each cloud, Zurds may stop being a threat. This needs a playtest.

## Verification

Run the full test suite and a scripted cloud in the game world, counting Zurds, objects and Threat before
and after. The feel of the blast needs a playtest.

## Open questions

1. **What does the reset clear?** Recommended: loose objects, unfinished sculptures, Zurds, Threat and
   stamina. Alternative: only Zurds and Threat, leaving the player's objects in place.
2. **Do finished clouds stay in the sky?** Recommended: yes, so the sky records progress.
3. **Does the ship stay where it is?** Recommended: yes, with no teleport or loading screen.
4. **Does the blast reach every Zurd in the world?** Recommended: yes. Alternative: only those within a
   set range of the ship.
5. **How long is the calm before Zurds return?** Recommended: 30 s.
6. **Does a full fresh cast return after it?** Recommended: yes, spawned out of view.
7. **Does every cloud trigger the blast?** Recommended: yes.

## Decisions (approved 2026-11-23)

1. The reset clears only the Zurds and the Threat Level. Stamina, loose objects and unfinished
   sculptures stay, so `launch_stamina.gd` and `mass_manager.gd` are not touched, and the shrink effect
   is dropped.
2. Clouds stay in the sky.
3. The ship stays where it is.
4. The blast reaches every Zurd in the world.
5. The calm lasts 30 s.
6. A full fresh cast returns after it, out of view.
7. Every cloud triggers the blast; a blast during the calm restarts it.

As built: thrown Zurds pass through scenery. The testing readout shows the calm's countdown. A new
`EventBus.cloud_blast(origin)` signal drives the placeholder shockwave in `SculptureFx`.
