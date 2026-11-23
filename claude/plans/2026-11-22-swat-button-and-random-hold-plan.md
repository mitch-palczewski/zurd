# Swat range, swat button and hold-for-Random plan

Status: **built 2026-11-22 with every recommendation below**, waiting for a hands-on playtest.
Build: `zurd-0.4-tinker-ek-test-3536f19`.

Checked: the full test suite passed; in an export of this code, E fired one swat from the middle of
the view. The gamepad's A binding is covered by the tests but has not been tried on a real controller.
Branch: `tinker/pursuit-zurds`, continuing from `26326dd`.

## Goal

Act on the third playtest:

1. Give the swatter more range.
2. Holding an object-select button for 2.5 s returns the selector to Random.
3. Add a button for the swatter, so one player can repel Zurds without a mouse, lidar or second
   player.

## What exists today

- A swat is a volley of projectiles that travels 70 m at 120 m/s.
- `ship_swat` is bound only to left click, and it aims at the mouse cursor.
- J and L select objects. Each press steps once, and holding does nothing more.
- On keyboard, E is free.
- On the standard gamepad, every face and shoulder button is in use: Y rise, A sink, B launch,
  X station launch, LB and RB select. The triggers also rise and sink, so **A is the one face button
  that can change without losing a control**.
- The arcade kit's buttons are learned on the Controller Setup screen.

## Proposed changes

### 1. Swat range

- Range doubles from 70 m to **140 m**.
- Projectile speed rises from 120 to **180 m/s**, so a long shot lands in under a second.

### 2. Hold to return to Random

- Holding **J or L** for **2.5 s** jumps the selector to Random and shows the "?" icon.
- A press still steps once straight away, so a normal tap works as it does now.
- One hold resets once. The button must be released before it can happen again.
- Controller shoulder buttons get this too, because they drive the same actions.

### 3. Swat button

- A new action, `ship_swat_ahead`, swats **straight ahead** from the center of the view, because a
  button has no cursor to aim with.
- Keyboard: **E**.
- Standard gamepad: **A**. Sink stays on the left trigger.
- Arcade kit: a new step on the Controller Setup screen. An already learned layout keeps working, and
  needs this one button learned to use it.
- Left click keeps working and still aims at the cursor.
- The main menu's controls list shows the new button automatically.

## Files to touch

| File | Change |
|---|---|
| `scenes/input/swat/swat_emitter.tscn` | Range and speed |
| `scenes/input/swat/button_swat_input.gd` (new) | Swats straight ahead on the new action |
| `scenes/input/input.tscn` | Adds that input source |
| `scenes/characters/player/launch_station.gd` | Hold-to-Random timer |
| `scenes/characters/player/player_ship.tscn` | Swat button counts as pilot activity |
| `scripts/input/controller_profile.gd` | New action; A moves from sink to swat |
| `scenes/ui/menus/main_menu.gd` | Controls list entry |
| `project.godot` | `ship_swat_ahead` on E |
| `tests/` | Swat range, swat button, hold-to-Random, updated controller bindings |

## Steps

1. Increase swat range and speed.
2. Add the hold-to-Random rule and its tests.
3. Add the new action, bindings and input source, with tests.
4. Run the full test suite and export a new build.

## Risks

- **Sink on the gamepad.** Players used to A for sink must use the left trigger. D-pad and stick
  movement don't change.
- **Learned arcade layout.** It has no swat button until that step is learned.
- **Longer range hits more.** Swats stop at the first object or scenery they hit, as they do now, but
  will now reach Zurds much farther away and raise Threat from farther away too.

## Verification

- A swat reaches and hits a Zurd at 130 m, and doesn't at 160 m.
- A tap steps once; a 2.5 s hold returns to Random; a shorter hold doesn't; a hold resets only once.
- E and the gamepad's A each fire one swat straight ahead, and left click still aims at the cursor.
- The left trigger still sinks the ship.
- The full test suite passes, then a hands-on playtest of the exported build.

## Open questions

1. Is **140 m** the right swat range? **Recommended: yes**, double the current range.
2. Which **controller** button should swat? **Recommended: A**, with sink staying on the left trigger.
   The alternative is clicking the right stick, which changes no existing control but is harder to
   press quickly.
3. Is **E** right for the keyboard? **Recommended: yes**, it's free and next to WASD.
4. Should the button swat **straight ahead**? **Recommended: yes.**
5. Should holding **either J or L** return to Random? **Recommended: yes.**
