# EK test branch: controls

The control scheme on `tinker/pursuit-zurds`, for setting up your own hardware. See
[ek_test_branch.md](ek_test_branch.md) for what the branch is.

The game reads **actions**, never keys or buttons directly. Each controller is bound through a
**profile**, per device, so two different controllers can be plugged in at once.

## Actions

**Pilot station**

| Action | What it does | Keyboard / mouse | Standard gamepad (8BitDo) |
|---|---|---|---|
| `ship_forward` | Fly forward | W | Left stick up, or D-pad up |
| `ship_reverse` | Fly backward | S | Left stick down, or D-pad down |
| `ship_turn_left` | Turn left | A | Left stick left, or D-pad left |
| `ship_turn_right` | Turn right | D | Left stick right, or D-pad right |
| `ship_rise` | Rise | Shift | Top face button (Y, Godot button 3) |
| `ship_sink` | Sink | Ctrl | Right face button (B, button 1) |
| `ship_launch` | Pilot launch: fires the launch station's current selection | Space | Left face button (X, button 2) |
| `ship_swat_ahead` | Swat straight ahead | E | Bottom face button (A, button 0) |
| `ship_swat` | Swat at the mouse cursor | Left mouse button | (mouse only) |

**Launch station**

| Action | What it does | Keyboard / mouse | Standard gamepad (8BitDo) |
|---|---|---|---|
| `launch_station_next` | Step up to the next object | L | Right or left bumper (RB button 10, LB button 9) |
| `launch_station_prev` | Step down to the previous object | J | Right or left trigger (RT axis 5, LT axis 4) |
| `launch_station_fire` | Station launch | K | not bound (see below) |

**Utility** (keyboard only)

| Action | What it does | Key |
|---|---|---|
| `toggle_fps` | Frame-rate counter | F3 |
| `dev_form_cloud` | Dev cheat: the sculpture nearest the ship becomes a cloud at once | F9 |

Button and axis numbers are Godot's, as the Controller Setup screen shows them ("Button 3", "Axis 5 +").
Face buttons are named by position, because 8BitDo and Nintendo-style pads print different letters on
them.

## How the controls behave

- **The two launch buttons:** the pilot launch and the station launch fire the same selected object. On
  the standard gamepad only the pilot launch is bound, so one press fires exactly one object.
- **The pedestal** in the cockpit always shows the object the next launch will fire.
- **Random (the default):** each launch fires the object shown, then a new random object appears.
- **Stepping:** the bumpers step up and the triggers step down through every object, from the one
  shown, wrapping around. A step happens when you **release** the button.
  - In Random, the object you step to fires once, then Random carries on.
  - While locked, it becomes the locked object.
- **Locking an object:** **hold any bumper or trigger (or J / L) for 0.8 s.** The object on the pedestal
  is locked in, and that hold doesn't step. A thin gold ring appears around the pedestal, and every
  launch fires that object. **Hold a bumper or trigger for 0.8 s again** to unlock and go back to Random.
- **Launch only launches.** Holding it does nothing more. (From 2026-11-27 to 2026-11-28, holding launch
  locked the object.)
- **Layout changed on 2026-11-27:** before that date RB and RT both stepped back, LB and LT both stepped
  forward, and holding a step button for 1.5 s returned to Random. A standard gamepad layout learned on
  your computer before then still overrides the new one. To get the new one, pick the Standard gamepad
  on the Controller Setup screen and press **Reset to default**.
- **Launch stamina:** each launch fills a shared meter by 13, and each swat by 6. A full meter locks
  launching for 5 s, and the ship's bottom pulses red. During that time swats still work, but only one
  every 0.75 s.
- **Ramming** a Zurd with the ship counts as a swat and costs nothing.
- **Stick drives:** forward on the stick flies forward. The ship only turns around the vertical axis. It
  never pitches or rolls.

## Remapping your hardware

1. Start the game. On the main menu, press **Controller setup…**.
2. Pick a profile. **Arcade kit** is empty and meant for custom hardware. Use **Standard gamepad** only
   if your pad matches the table above.
3. Press **Learn**, press any button on the controller to set it up, then press each control as it's
   asked for:
   1. joystick forward, back, left, right
   2. up, down
   3. pilot launch, swat
   4. station previous, station launch, station next

   A control you skip keeps its old binding.
4. Press **Save**. That controller now uses the profile. Outside Learn, pressed controls light up on
   this screen, so you can test the layout.
5. Back on the main menu, the **Controllers** section sets each connected controller's profile, or Off.

Your choices and learned layouts are saved **per computer**, in `user://controller_config.json` (on
Windows, under `%APPDATA%\Godot\app_userdata\zurd\`). They aren't in the repo and don't affect anyone
else.

Keyboard keys are set in **Project Settings → Input Map** in the editor. Don't add controller events
there: the game drops them at startup with a warning, because controllers go through profiles.
