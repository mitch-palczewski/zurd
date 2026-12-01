# Swat stamina: plan

Branch: `tinker/pursuit-zurds`, the experimental EK test build (not merged into `main`; see
[the branch overview](../ek_test_branch.md)).

Status: built 2026-11-25, with the decisions below (swat 6; slowed to one volley per 0.75 s during a
lockout, for free; ramming free; softer cockpit red: `lockout_strength` 0.55, `lockout_glow` 0.3).

## Goal

Swatting costs a little launch stamina, less than a launch, so swatting and launching share one budget.

## Today

- **Launching:** each launch adds 13 to the stamina meter (0–100). The meter falls 15 per second. A launch
  that fills it locks launching for 5 s, and the ship's bottom pulses red.
- **Swatting:** free and has no cooldown. Every press fires a volley (the mouse button or the swat
  button).
- **Ramming a Zurd:** counts as a swat. It's free.

## Proposal

- **Cost:** each swat volley adds **6**, a bit under half a launch.
  - From empty, 17 swats in a row fill the meter.
  - Swatting up to 2.5 times a second never fills it, because it falls faster than that.
  - Mixed use: 5 launches (65) plus 6 swats (36) fill it.
- **Lockout:** a swat that fills the meter locks out the ship like a launch does: no launching **and no
  swatting** for 5 s, with the same red pulse.
- **Ramming stays free.** It's flying, not firing.

## Files

- `scenes/characters/player/launch_stamina.gd`: `swat_cost` (6) and `spend_swat()`, which works like
  `spend()` with the swat's cost.
- `scenes/input/swat/swat_emitter.gd`: fires only if the ship's stamina allows it, and spends the cost.
  It finds `LaunchStamina` on its ship. With none (sandbox scenes), swats stay free.
- `tests/`:
  - Unit: a swat adds its cost, a swat can fill the meter and lock out, and nothing fires during a
    lockout.
  - Scene: a swat press spends stamina, and a press during a lockout fires no volley.
  - Update the existing "swatting spends no stamina" test.

## Risks

- Fending off a pack while launching could lock you out sooner, which is the point but may feel harsh.
  The cost is one number to tune.
- The meter's name stays "stamina" in the corner list even though it now covers swats.

## Verification

The tests, then the full suite, then a build to play.

## Decisions (2026-11-25)

1. A swat costs 6.
2. A lockout doesn't block swatting. It limits swatting while it lasts (how: question 4).
3. Ramming stays free.

Also: the cockpit's red pulse is softened. At its peak the ship's bottom goes about 55% of the way to red
(today 100%), with half the glow.

4. (a): at most one volley every 0.75 s while locked out.

## Follow-up question (answered)

4. How should a lockout limit swatting? Options:
   - (a) **Slower:** at most one volley every 0.75 s while locked out.
   - (b) **Weaker:** each volley fires about half its projectiles (6 of 11), so it's harder to hit.
   - (c) **Both.**

   I'd pick (a): you can still fend off a Zurd, but you can't mash your way out, and it's easy to feel.
   Swats during a lockout cost nothing more, since the meter is already full.

## Original questions

1. Is a swat cost of 6 right? Launching is 13. I'd start at 6.
2. Should a lockout also block swatting? I'd say yes, so the lockout means one thing. The other way, you
   can still defend yourself while locked out, and only a swat that fills the meter would cause a
   lockout.
3. Should ramming a Zurd stay free? I'd say yes.
