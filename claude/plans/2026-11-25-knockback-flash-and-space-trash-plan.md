# Longer swat knock-back, cloud flash, dazed Zurds as space trash: plan

Branch: `tinker/pursuit-zurds`, the experimental EK test build (not merged into `main`; see
[the branch overview](../ek_test_branch.md)).

Status: built 2026-11-25 as planned, with the decisions below. The white screen pulse (section 2) was
later replaced by the saturated world pulses of `2026-11-25-cloud-payoff-plan.md`.

## 1. Longer swat knock-back

**Today:** a swat (or ram) throws the Zurd back at 120 m/s, easing to a stop (`stun_slowdown` 2 in
`ZurdMovementComponent`). It's stunned and tumbling for 1.5 s (`stun_time` in `zurd.gd`) and travels
about 57 m.

**Proposal:** slightly longer in both distance and time:
- The throw eases off more slowly (`stun_slowdown` 2 → 1.5), so it travels about 76 m instead of 57.
- The stun lasts 2 s instead of 1.5 (`stun_time`), so it tumbles and flashes white a little longer.

Both also apply to the cloud blast's knock (calm Grazers that stay, and the start of the dazed drift),
since it reuses the swat's knock.

## 2. White screen pulse when a cloud forms

**Proposal:** when a cloud forms (`EventBus.cloud_formed`), the whole screen pulses white once:
- fades in over 300 ms
- holds for 200 ms
- fades out over 300 ms

That's 0.8 s in all. It's a full-screen white layer over the game view, drawn by `SculptureFx`, the node
for the sculpture effects. If a second cloud forms during a pulse, the pulse starts over and doesn't
stack.

## 3. Dazed Zurds drift as space trash, then shrink away

**Today:** after a cloud blast, a thrown Zurd is knocked (tumbling), then drifts off dazed at 12 m/s,
spinning. It despawns 0.5–3 s after it leaves the camera's view. One still in view after 20 s shrinks
away over 1 s.

**Proposal:** each one drifts for a fixed time whether it's in view or not, then shrinks away and
despawns:
- Each Zurd's drift lasts a random 8–12 s after the blast, so they don't all vanish at once.
- Then it shrinks to nothing over 1.5 s and despawns.
- Leaving the view no longer despawns it. It keeps drifting, spinning and bouncing off scenery.
- It stays grey and can't be swatted or eat anything, as today.

## Files

- `scenes/characters/enemy/zurd.gd`:
  - `stun_time` set to 2.
  - The blast drift changes. `blast_despawn_delay` and `blast_in_view_time` give way to `blast_drift_time`
    (8–12 s) and `blast_shrink_time` (1.5 s).
- `scenes/characters/enemy/zurd_movement_component.gd`: `stun_slowdown` set to 1.5.
- `scenes/sculpture/sculpture_fx.gd`: the white pulse, with its timings exported.
- `tests/`:
  - `test_cloud_blast.gd`: replace the "out of view despawns" and "shrinks in view" tests with "drifts for
    its time in or out of view, then shrinks away".
  - A new check that a forming cloud makes one white pulse that peaks and clears in about 0.8 s.
  - Swat tests that depend on the stun time keep reading it from the Zurd, so they need no change.

## Risks

- A longer stun means a stunned Zurd is out of play a bit longer, which makes swatting slightly
  stronger.
- A bright full-screen flash on a projector is intense (question 2).
- More dazed Zurds stay around after a blast. It's only for about 10 s, but a big blast could mean
  several in view at once.

## Verification

The tests, then the full suite, then a build to play.

## Decisions (2026-11-25)

1. Both farther and longer.
2. The pulse peaks at 80% white.
3. Every cloud pulses the screen.
4. Drift 8–12 s, then a 1.5 s shrink.

## Questions

1. Knock-back: both farther (about 76 m) and longer (2 s), as proposed? Or only one of them?
2. How bright is the pulse at its peak: fully white, or partly see-through? I'd go with 80%, so the
   world still shows faintly through it, which is easier on the eyes on a projector.
3. Should every cloud pulse the screen, even one forming far off or out of view? I'd say yes, since it
   marks the objective being achieved.
4. Is a drift time of 8–12 s, then a 1.5 s shrink, right for the dazed Zurds?
