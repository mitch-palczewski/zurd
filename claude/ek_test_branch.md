# EK test branch (`tinker/pursuit-zurds`)

An experimental branch of zurd, built up over playtests from 2026-11-22 to 2026-11-28. It is shared so
collaborators can pull it and try it. **It is not merged into `main`**, and nothing here is agreed for
the main game yet. Treat it as a proposal to play, not a decision.

The team docs (`README.md`, `CLAUDE.md`, `claude/ONBOARDING.md`, the design docs) still describe `main`.
The plans in `claude/plans/` dated 2026-11-22 to 2026-11-26 describe each change on this branch, with
the reasoning and the values chosen. A change tried on 2026-11-27 (tighter sculptures, a sculpture glow,
tougher combined objects and a new button layout) was fully reverted, so the game is as those plans
describe.

## How to try it

1. `git fetch` then `git checkout tinker/pursuit-zurds`.
2. Open the project in the Godot 4.7.2 .NET editor and press **Build** (the C# lidar code is unchanged,
   but the editor may want a build after switching branches).
3. Press **F5**. On the main menu, pick the **EK Test** world.
4. Run the tests as usual (How to run in `CLAUDE.md`). Two tests are flaky and pass on a rerun:
   - `test_zurds_that_see_a_new_cloud_chase_it_then_go_home` fails on about half of runs. A Zurd that
     ends its chase close to home wanders instead of flying back, so the test's "heads home" check fails.
     The game itself is fine.
   - `test_pursuit_zurds_spawn_near_the_ship_out_of_view` fails now and then.
   - `test_missing_grazers_return_during_the_calm_out_of_view` failed once in a build on 2026-11-28 and
     passed five reruns.

## What's different from `main`

**Threat and Zurds**
- A world **Threat Level** (0–5) rises when the players provoke Zurds and sends **Pursuit Zurds**,
  hostile reinforcements that spawn near the ship out of view (at most 1, 1, 2, 3, 4 by level).
- Zurds keep their own altitude instead of copying the ship's.
- Rounds are harder: 12 Grazers in 4 packs, clouds need 25 objects, Zurds turn Hostile at anger 0.55.
- **Never alone:** one Grazer pack follows the ship, and Grazers return quickly after a cloud blast, so
  the world never feels empty.
- **Calm patrols (2026-11-28):** while the world is calm (Threat 0, no Zurd Hostile), Grazer packs roam
  the whole grazing area at 12 m/s and smell loose objects 1200 m away, and Sentinels with no sculpture to
  watch move to another landmark every 40 s. Calm Zurds eat slowly: a bite takes 5 s instead of 3.
- **Colour shows behaviour**, with no bars over Zurds:

  | Colour | Meaning |
  |---|---|
  | none | calm |
  | faint orange deepening to red | anger building |
  | purple | eating |
  | red | Hostile |
  | pulsing red | latched onto the ship |
  | white flashes | stunned |
  | grey | driven off, or drifting after a blast |

  Role tints are off. The swat squares and the corner testing list stay.
- A swat throws a Zurd about 76 m and stuns it for 2 s.
- **Tougher Zurds (2026-11-28):** the Thieves and Duelists behaviours together (plan
  `claude/plans/2026-11-28-final-thieves-duelists-plan.md`). They all rise with the Threat Level: no
  change at Threat 0, the full effect at Threat 5.
  - **Faster:** Hostile Zurds hunt at 45 m/s instead of 30 (Pursuit Zurds 80 instead of 70), and their
    bites take 1.75 s instead of 3.
  - **Launch stealing:** the nearest Hostile Zurd within 150 m of the ship may fly at a fresh launch and
    eat it. The chance is the Threat Level divided by 5.
  - **Ship attacks:** a Hostile Zurd with nothing to eat that can see the ship may attack it. Each
    attack is a coin flip:
    - **latch on:** it pulses red, fills the launch stamina meter (8 a second at Threat 5), bumps the
      ship every 1.5 s, and lets go after 8 s
    - **charge:** it bumps the ship once with a shove and a small shake, then bounces back 60 m
    - at most 3 attack at once, of either kind, and a swat knocks a Zurd off or stops its charge
  - **Harder to drive off:** bold Zurds take 3–5 swats (2–4 at Threat 0), stuns last 1.2 s instead of
    2 s, and driven-off Zurds come back after 12 s instead of 20 s. Timid ones still flee at one swat.
  - **Dodging:** a Zurd that isn't timid may dart sideways out of a swat volley's path. The chance is
    its boldness times the Threat Level divided by 5. It can't dodge again for 2 s, so a quick second
    volley catches it.
  - **Grudges:** a driven-off Zurd may come back Hostile instead of calm, and a Grazer brings one
    packmate with it.

**Ship and controls**
- Faster ship with snappier steering, and an idle float camera when nobody touches the controls.
- Layout for the 8BitDo arcade stick, with a swat button and a longer swat. Every binding, and how to
  remap your own hardware, is in [ek_test_controls.md](ek_test_controls.md).
- **The launch pedestal** always shows the next object.
  - Launches are random by default.
  - RB steps up through the objects and LB steps down, on release.
  - Hold either bumper 0.8 s to lock in the object shown, and again to unlock it. Launch only launches.
- **Strafing (2026-11-28):** the triggers slide the ship sideways, RT left and LT right (Z / C on the
  keyboard), at up to 50 m/s.
- The cockpit floor leans up to 10° into turns. The view stays level.
- A minimal HUD:
  - A compass N rides a faint arc along the top of the view.
  - Small yellow diamonds mark sculptures holding objects you launched. They float just above a
    sculpture on screen, and sit on the frame's edge pointing to one off screen. They're fainter up
    close.
- **Launch stamina** replaces the launch cooldown:
  - Each launch adds 13 to a meter, and each swat adds 6. The meter drains steadily.
  - Filling the meter locks launching for 5 s. The ship's bottom pulses red, and swats are limited to
    one every 0.75 s.
  - Launched objects can't stick for their first 0.5 s, so a burst spreads out.

**Sculptures and clouds**
- The sculpture flashes yellow for 0.1 s when an object you launched joins it.
- **Sculptures shed objects (2026-11-28):** every 20 s, a sculpture left unchanged for 30 s lets go of
  the object added last, so old sculptures (and their markers) slowly clear. Clouds keep everything.
- **Calm Zurds graze (2026-11-28):** a calm Zurd eats every loose object it sees once the object has been
  loose for 20 s, so the world slowly cleans up while fresh launches still have time to join a
  sculpture.
- **Cloud payoff:** when a cloud forms, the whole world pulses super-saturated three times (0.4 s on,
  0.4 s off).
- **Cloud blast:** Zurds within 300 m are knocked away. Calm Grazers stay. The rest drift away dazed for
  8–12 s, then shrink away. Threat resets, and a 30 s calm follows, after which the cast is topped up.

## Tried and dropped (2026-11-28)

The tougher Zurds came out of a playtest of three blends, each built on its own branch and then all in
one build behind main-menu buttons. The team kept **Thieves** and **Duelists** and combined them as
described above. The rest was deleted. These plans record what was tried and the values used:
- `claude/plans/2026-11-28-tougher-zurds-variants-plan.md`: the three blends, the questions asked and
  how each was built.
  - **Thieves:** faster hunting and bites, launch stealing, latching onto the ship.
  - **Raiders (dropped):** harder to drive off, Grazers seeing 220 m and hunting within 350 m, whole
    packs raiding the largest sculpture nearby, and Zurds flanking on-screen sculptures from outside the
    view. Only harder to drive off survives, because Duelists has it too.
  - **Duelists:** harder to drive off, charging the ship, dodging, grudges.
- `claude/plans/2026-11-28-blend-menu-buttons-plan.md` (dropped): one build with an EK Test button per
  blend, switched by a `Blends` autoload. It was removed once the team settled on one combination.
- `claude/plans/2026-11-28-final-thieves-duelists-plan.md`: how Thieves and Duelists were combined.
  Latching and charging became a coin flip under one cap.
## Dev cheat

- **F9** turns the sculpture nearest the ship into a cloud at once, or makes one ahead if there's none,
  so the whole payoff plays. It's for testing and is in exported builds too. It should be removed or
  hidden before anything like it reaches `main`.
