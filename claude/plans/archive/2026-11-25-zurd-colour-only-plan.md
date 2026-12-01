# Zurd colour only: plan

Branch: `tinker/pursuit-zurds`, the experimental EK test build (not merged into `main`; see
[the branch overview](../ek_test_branch.md)).

Status: built 2026-11-25. As built:
- The role tints stay in `data/zurd_roles/*.tres` but are no longer drawn.
- A calming-down Zurd shows a fixed colour halfway between Hostile red and the warmest warming colour.
- The ship's bottom pulses 4 times over the 5 s lockout (`LaunchStamina` → *Lockout Glow*).

## Goal

A Zurd's **colour** tells the player what it's doing. The anger bars over the Zurds go. The ship shows by
colour when launching is locked out.

## Today

- **Over each Zurd:** an anger bar (`█░`, green to yellow to red, ▲▼ arrows) and swat squares (`■□`, hits
  left before it's driven off).
- **Corner of the screen:** the testing HUD list, with the 5 nearest Zurds, their anger, Threat, the launch
  stamina line (`EXHAUSTED` while locked out), role counts and settled sculptures.
- **Body colour:**
  - Calm, a faint role tint: Grazer green, Shadow blue, Sentinel yellow, Pursuit orange.
  - Hostile, a red overlay.
  - Nothing else changes the colour.
- **Launch lockout:** filling the stamina meter locks launching for 5 s. Only the corner list shows it.

## Proposal

1. **Anger bars removed.** A new director setting, `show_anger_bars`, is off. The swat squares and the
   corner list stay.
2. **Role tints removed.** Every calm Zurd looks the same, so colour means behaviour only.
3. **Colour by behaviour.** Each Zurd's overlay picks the first of these that applies:

   | Behaviour | Colour |
   |---|---|
   | Stunned / dazed (swat, ram, blast knock) | flashing white |
   | Driven off (retreating, away) or drifting after a blast | grey, faded |
   | Hostile | strong red |
   | Calming down (Hostile, finishing its target) | red fading back over the cooldown |
   | Eating (calm, a bite in its mouth or going for food) | its own colour (question 8) |
   | Calm, anger building | orange deepening to red as anger nears the hostile point |
   | Calm | no overlay |

4. **Hits:** each swat that doesn't drive a Zurd off makes it flash white (its stun), and the last one turns
   it grey. The swat squares still show the count.
5. **Launch lockout colour:** while launching is locked out, something on the ship turns a lockout colour
   and goes back when launching returns (question 9).

## Files

- `scenes/characters/enemy/zurd.gd`:
  - `_update_look()` picks the colour by behaviour.
  - The colours are exported under *Look*.
  - The anger bar follows `show_anger_bars`.
- `scenes/characters/enemy/zurd_director.gd`: the new `show_anger_bars` setting, off.
- `data/zurd_roles/*.tres`: role tints cleared (alpha 0).
- `scenes/characters/player/`: the lockout colour on the part chosen in question 9. It reads
  `LaunchStamina.is_exhausted`.
- `tests/`:
  - A scene test that each behaviour gets its colour (stunned, driven off, Hostile, eating, warming, calm)
    and that no anger bar shows.
  - A scene test that the lockout colour shows while exhausted and clears afterwards.

## Risks

- Hostile red and warming red must stay apart. Hostile is stronger and more opaque than the warming
  colour ever gets.
- Overlays are flat placeholders, as today. This is about the rule, not final art.

## How it's verified

- The new tests, then the full suite.
- A build, played: every Zurd's state reads from its colour, and the lockout is obvious without the
  corner list.

## Decisions (2026-11-25)

1. Role tints dropped.
2. Anger shows gradually, from orange to red.
3. The colours above are fine.
4. Eating gets its own colour.
5. The corner list stays. The swat squares stay.
6. Add a colour for the stamina lockout.
7. Orange fades in from the first bit of anger.
8. Eating is soft purple.
9. The lockout colour goes on the ship's bottom (`ShipBottom`): it pulses slowly between red and its
   normal colour, back and forth, for the whole lockout, then settles back to normal.
10. Anger wins over eating once it passes half the hostile point.

## Follow-up questions

7. At what anger should the orange start to show? I'd fade it in from the first bit of anger, faint
   at first, so a Zurd that's barely annoyed is barely tinted.
8. What colour for eating? It should be clear of red, orange, white and grey. I'd use a soft purple.
9. Where does the lockout colour go? Options:
   - (a) the launch pedestal in the cockpit (`StationPreview`) glows red,
   - (b) the ship's bottom (`ShipBottom`, the part of the ship in view) turns red,
   - (c) a red glow around the edge of the screen.

   I'd pick (a), since it's where you look when launching. The whole pedestal is hidden while no station
   is choosing an object, so during a lockout it would appear, empty and red, then hide again.
10. A calm Zurd that's eating and also getting angry: should eating or the anger colour win? I'd let
    anger win once it passes half the hostile point, so a warning is never hidden.
