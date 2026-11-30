# Zurd Head Expressions Design Doc

Zurd game · Godot (GDScript) · Blender 4.5.3 LTS · Functional design for the face-animated Zurd head

## 1. Overview

The Zurd gets a new head: the same model as `Zurd_01`, retopologised to quads, with a face that
moves. Its expressions are recorded with face mocap. This doc lists the expressions the head needs
and when each one plays, so the Blender clips can be prepared once and in the right lengths.

The expressions follow the Zurd behaviours on `tinker/pursuit-zurds` (the EK test branch, see
`claude/ek_test_branch.md`). That branch is about to be merged into `main`, and the head goes into
the Zurd after that merge (§9). The face **works alongside** the colour overlay the branch already
uses to show behaviour: colour reads from far away, the face up close.

The Blender-to-Godot workflow (export and import settings, the wrapper scene) is in
`claude/plans/head_facial_animation.md`. This doc says *what* to animate; that one says *how* to get
it into the game.

Items marked **tier 2** or **tier 3** are part of the design but not the first build (§9).

## 2. The Model

| Part | Description |
| --- | --- |
| Face mesh | `Zurd_01`'s shape and size, retopologised to quads. About 52 **ARKit-style shape keys** from face mocap (`jawOpen`, `mouthSmileLeft`, `browDownLeft`, `eyeBlinkLeft`, ...). Weighted 100% to the `head` bone. |
| Armature | A single bone, `head`, carrying the mocap **head rotation** (shakes, tilts, tics). Rotation only. |
| Eyes | Two separate objects, `eye.L` and `eye.R`, each with its pivot at the eyeball centre, parented to the `head` bone (Bone parent, not weighted). Turned by code (§7), never by a clip. |
| Clips | One Blender action per clip. Each keys the shape keys and the `head` bone. 30 fps. |

**Size and placement.** `Zurd_01` is about 1.13 m on each side, centred on its origin, with its
face toward −Y in Blender. In the game the Zurd scene shows it at 10× and turned 180° around Y,
so its front faces the Zurd's direction of travel (`zurd.tscn`). Keep the same size, origin and
facing, and the Zurd's body collider, hit area, health label and mouth still fit. The Zurd's mouth
(the sphere that holds food while it eats) sits at about Blender (0, −0.59, 0): the front of the
face at mid-height. The jaw opens there.

**File.** Export to `assets/models/characters/head.glb`. The project's GLB importer keeps a
`characters/` model's rig and animations and only saves copies of its mesh and material.

## 3. What the Face Shows

The Zurd does one main thing at a time. The face shows the same thing the colour overlay shows,
picked in the same order (`zurd.gd`: `_physics_process`, `get_look_color`). The first row that
applies wins.

| Order | Behaviour | How long it lasts | Colour today | Face (§4) |
| --- | --- | --- | --- | --- |
| 1 | Stunned: hit by a swat or rammed, thrown by the last swat, knocked by a cloud blast | 1.2–2 s stun (shorter as Threat rises); 0.7 s throw; 2 s knock | white flashes | `stunned` |
| 2 | Dazed: drifting away after a cloud blast, then shrinking out | 8–12 s, then 1.5 s | grey | `dazed` |
| 2 | Fleeing: driven off and flying 300 m from the ship; a Pursuit Zurd leaving | a few seconds | grey | `scared` |
| 2 | Away: waiting near its retreat spot before coming back | 12–20 s | grey | `sulking` (tier 2; else `scared`) |
| 3 | Latched onto the ship, bumping it every 1.5 s | 8 s | pulsing red | `latched` |
| 4 | Hostile: hunting, stealing a launch, charging the ship, bouncing back after a charge | at least 10 s | red | `hostile` (`charging` in tier 3) |
| 5 | Calming: Hostile, but finishing its target before it turns Passive | until the target is gone | half orange, half red | `hostile` |
| 6 | Feeding: Passive and going after food | until it reaches the food | purple | `hungry` |
| 7 | Anger building: Passive with some anger | continuous | orange, deepening | `idle` or `hungry` with `annoyed` blended in by anger |
| 8 | Calm at home: wandering, a Sentinel watching, a Shadow swooping back into view | continuous | none | `idle` (`watching` in tier 2) |

**Eating** happens on top of any of these. The Zurd holds its mouth on the food, and every bite takes
one part. A bite takes 5 s while the world is calm, 3 s normally, 1.75 s when a Hostile Zurd eats at
Threat 5, and 0.75 s for an object it caught or stole. The mouth layer plays over the expression
while it eats (§4.3, §6).

**Moments** that play once, over whatever the Zurd is doing:
- a swat hit
- the last swat
- turning Hostile, or coming back with a grudge
- catching a thrown object
- a latch or charge bump
- a dodge
- a cloud bounce (only when the cloud blast is off)

## 4. Clips

### 4.1 Frame lengths

All clips are 30 fps.

- **Loops:** a loop of N frames uses the Manual Frame Range **1 → N+1**. **Frame N+1 is an exact
  copy of frame 1**, and Cyclic Animation is ticked. Godot's clip is then N/30 s long. Its first and
  last keys fall on the same moment when it wraps, so no frame plays twice and the loop has no
  hitch. The *Range* columns below already include that extra frame.
- **Held poses:** 2 identical frames (range 1 → 2). Godot's import *Trimming* stays off so it
  doesn't collapse them. *Remove Immutable Tracks* only drops channels left at their rest value
  (0), and the blend fills those from rest anyway.
- **One-shots:** no extra frame. They start and end close to the rest face, so the short fades in
  and out don't show.
- **Each loop is as long as the Zurd usually stays in that state.** A short state plays the whole
  cycle at least once. A long state gets a longer loop so the repeat isn't noticeable, and random
  head tics (§4.6) add variety on top.

### 4.2 Expression poses

Whole-face mocap takes. They're the states of the Expression layer, which cross-fades between them
in about 0.2 s.

| Clip | Type | Loop (frames) | Range | Seconds | Plays during, and why this length | Tier |
| --- | --- | --- | --- | --- | --- | --- |
| `idle` | loop | 150 | 1–151 | 5.0 | Calm at home. The face seen most often, for as long as nothing happens, so it gets the longest loop. | 1 |
| `hungry` | loop | 90 | 1–91 | 3.0 | Passive and going after food: a few seconds until it arrives. | 1 |
| `annoyed` | held | 2 | 1–2 | — | Anger building. Not a state: it's blended over `idle` and `hungry` on the brow, squint and sneer channels, by how angry the Zurd is (§6.3), so those clips supply the motion. Use the angriest frame of the take. | 1 |
| `hostile` | loop | 120 | 1–121 | 4.0 | Hunting, stealing, charging, bouncing back. Hostile lasts at least 10 s, often longer. | 1 |
| `latched` | loop | 45 | 1–46 | 1.5 | Gripping the ship for 8 s. One squeeze per loop, matching the bump every 1.5 s. | 1 |
| `stunned` | loop | 36 | 1–37 | 1.2 | Stun, the drive-off throw, the blast knock. The shortest stun (1.2 s) plays exactly one cycle; the longest (2 s) about 1.7. | 1 |
| `scared` | loop | 60 | 1–61 | 2.0 | Fleeing to 300 m, a Pursuit Zurd leaving: a few seconds at 90 m/s. | 1 |
| `dazed` | loop | 120 | 1–121 | 4.0 | Drifting after a blast for 8–12 s, then shrinking out. A slow, lazy cycle that plays 2–3 times. | 1 |
| `sulking` | loop | 150 | 1–151 | 5.0 | Away for 12–20 s. Until it exists, `scared` plays. | 2 |
| `watching` | loop | 90 | 1–91 | 3.0 | A Sentinel's watch pause (1.8–4.8 s). Attentive, small movements so it doesn't look frozen. Until it exists, `idle` plays. | 2 |
| `charging` | loop | 30 | 1–31 | 1.0 | The 1–3 s run at the ship. Until it exists, `hostile` plays. | 3 |

### 4.3 Mouth

A chewing take recorded with the same mocap.

| Clip | Type | Frames | Range | Seconds | Notes | Tier |
| --- | --- | --- | --- | --- | --- | --- |
| `chew_loop` | loop | 15 | 1–16 | 0.5 | One chomp: open, closed, open. Plays while the Zurd eats. Code sets its speed for each bite, so one short clip fits bites from 0.75 s to 5 s. | 1 |
| `gulp` | one-shot | 9 | 1–9 | 0.3 | Plays at the end of every bite, once per part eaten. Swallow at about frame 4. | 1 |

### 4.4 Lids

| Clip | Type | Frames | Range | Seconds | Notes | Tier |
| --- | --- | --- | --- | --- | --- | --- |
| `blink` | one-shot | 6 | 1–6 | 0.2 | Open at frame 1, closed at 3–4, open at 6. Keys only `eyeBlinkLeft` and `eyeBlinkRight`. Code fires it every 2–5 s, but not while `stunned` or `dazed`. | 1 |

### 4.5 Reactions

Whole-face one-shots, head jerks included. Each is as long as the moment it plays over.

| Clip | Frames | Range | Seconds | Plays when, and why this length | Tier |
| --- | --- | --- | --- | --- | --- |
| `react_flinch` | 9 | 1–9 | 0.3 | A swat or ram stuns it. Over before `stunned` takes over. | 2 |
| `react_yelp` | 21 | 1–21 | 0.7 | The last swat drives it off. As long as the 0.7 s throw. | 2 |
| `react_snarl` | 15 | 1–15 | 0.5 | It turns Hostile, or comes back with a grudge. | 2 |
| `react_snap` | 8 | 1–8 | 0.27 | It catches or steals an object; the quick 0.75 s bite follows. | 2 |
| `react_bump` | 9 | 1–9 | 0.3 | A latch bump or a charge bump. | 3 |
| `react_dodge` | 6 | 1–6 | 0.2 | As long as the 0.2 s dodge; it may be too quick to read. | 3 |
| `react_bounce` | 24 | 1–24 | 0.8 | A cloud bounce (only when the cloud blast is off). | 3 |

### 4.6 Head tics

`tic_shake`, `tic_tilt`, `tic_twitch`, and any other head tics you capture. **Tier 2.**
- One-shots of **15–45 frames (0.5–1.5 s)** that key only the `head` bone. Each starts and ends at
  the rest angle.
- Code plays them at random, now and then when calm and more often as anger builds (an irritated
  shake). They're separate from the expression takes so they play over any expression.
- Head motion that belongs to an expression (a tremble in `scared`, a wobble in `dazed`) stays in
  that expression's take.

### 4.7 The first build's clips

**Tier 1 is 11 clips, 661 frames (about 22 s of mocap):**

| Clip | Frames |
| --- | --- |
| `idle` | 151 |
| `hungry` | 91 |
| `annoyed` | 2 |
| `hostile` | 121 |
| `latched` | 46 |
| `stunned` | 37 |
| `scared` | 61 |
| `dazed` | 121 |
| `chew_loop` | 16 |
| `gulp` | 9 |
| `blink` | 6 |

The head spec's generic list maps onto these:

| Generic clip | Zurd clip |
| --- | --- |
| `talk_loop` | `chew_loop` |
| `happy` | `hungry` |
| `angry` | `hostile` |
| `sad` | `sulking` |
| `surprised` | `scared` / `react_flinch` |

## 5. What Stays in Code

Don't animate these in a clip. The game already does them:

| Motion | Done by |
| --- | --- |
| Bob and sway of the whole Zurd | The movement component, which bobs the Zurd's visual root. The head's own bob is set to 0 inside the Zurd so it doesn't bob twice. |
| Turning to face targets, tumbles while stunned, spins, the shrink after a blast | The Zurd's movement and state code |
| Growing as it eats | `Zurd.set_size` |
| Colour (anger, Hostile, eating, stunned, driven off) | The colour overlay |
| Where the eyes look | Eye aim (§7) |
| Head-bone **location** | Nothing: the `head` bone only rotates. A head that moved would slide the mouth away from where the Zurd holds its food. |

Mocap head rotation is fine. It plays inside the model, one level below the code's bob and sway,
so the two add together.

## 6. Layers

### 6.1 One take, split in Godot

Nothing is separated in Blender. Every clip is a whole-face take. The split happens in Godot:

- On import, every shape key becomes its own **blend-shape track** (`jawOpen`, `browDownLeft`, ...),
  and the `head` bone becomes a rotation track. Every clip keys every shape key, so each clip poses
  the whole face.
- In the AnimationTree, each layer above the Expression layer has a **filter**: the tracks it
  controls. Tracks on its filter come from that layer's clip. All other tracks pass through
  unchanged from the layer below. So when a Hostile Zurd chews, the mouth channels come from
  `chew_loop` and the brows and eyes keep `hostile`'s snarl.

### 6.2 Filters

Code builds the filters when the head starts, matching shape-key names by their prefix, so they stay
right after every re-export. Nobody ticks tracks by hand in the editor.

| Filter | Tracks |
| --- | --- |
| Mouth | `jaw*`, `mouth*`, `cheek*`, `tongueOut`, and the `head` bone. With the `head` bone included, `chew_loop`'s small chomping nod replaces a big shake while eating, so the mouth stays on its food. |
| Anger | `brow*`, `eyeSquint*`, `noseSneer*` |
| Blink | `eyeBlinkLeft`, `eyeBlinkRight` |
| Head | the `head` bone |

### 6.3 Tree

The AnimationTree's root is a blend tree with these layers, from bottom to top:

| Layer | Node | Filter | Driven by |
| --- | --- | --- | --- |
| Expression | state machine | — (whole face and head) | the behaviour in §3 |
| Anger | Blend2 with `annoyed` | Anger | anger ÷ the Hostile point, only in `idle` and `hungry` |
| Tic | OneShot | Head | random, more often with anger (tier 2) |
| Chew | Blend2 with `chew_loop` | Mouth | eases in while eating; speed set per bite |
| Gulp | OneShot | Mouth | every bite |
| React | OneShot | — (whole face) | the moments in §3 (tier 2) |
| Blink | OneShot | Blink | auto-blink |
| HeadMotion | Blend2 toward the rest pose | Head | the head-motion amount (§6.4) |

### 6.4 Head-motion amount

How much of the mocap head motion shows, from 0 (the head held at rest) to 1 (the full capture). It
can be tuned in the Inspector during playtests without re-exporting. Code can also lower it while
the Zurd's body is already moving a lot, such as in stun tumbles and the blast drift.

## 7. Eye Aim

The eyes turn to look at what the Zurd is after, so players can see where its attention is. No clips
are involved, and it works with any expression. **It's in the first build.**

| The Zurd is | It looks at |
| --- | --- |
| eating or going after food | the food (the sculpture piece it's biting, for a sculpture) |
| latched, charging, or bouncing back | the ship |
| a calm Shadow | the ship |
| doing anything else | straight ahead, easing back there |
| stunned or dazed | no aim (a drift or wobble can come later) |

- Each eye turns toward its point, at most about 35° from the **head's current forward**. So the
  limit follows the mocap head shakes, and the eyes never turn back into the skull. The eyes ease
  toward their point rather than snapping.
- The eyes arrive in Godot under a `BoneAttachment3D` on the `head` bone. So they move with the head,
  and code aims them in world space. No `LookAtModifier3D` is needed, because the eyes are objects,
  not bones.

## 8. Blender Rules

### 8.1 Takes

1. **Use the mocap's shape-key names exactly** on the retopologised mesh. The filters and tracks
   rely on them.
2. **Remove the performer's own blinks** from the expression takes. Auto-blink adds blinks, so
   leftover mocap blinks would double up. Keep deliberate lid poses, such as `dazed`'s half-closed
   lids: between blinks the Blink layer passes the expression's lids through.
3. **Keep the `eyeLook*` channels at 0.** The eyeballs are aimed by code, and mocap gaze would pull
   the lids one way while the eyes look another.
4. **Don't key the eye objects** in any clip.
5. **The `head` bone:** rotation only, resting straight ahead. Keep shakes within about ±15° so the
   Zurd still faces where it's flying. Every loop ends at the head angle it starts with.
6. **Loops are seamless**, and lengths follow §4.1: trim the take, make the last frame a copy of the
   first, and tick Cyclic Animation.
7. **One action per clip**, named exactly as in §4, with a Fake User so it exports.

### 8.2 Export checks

Do a test export with two clips early, before preparing the rest:
- **Modifiers and shape keys.** The Armature modifier is fine: it exports as skinning. Blender can't
  apply most other modifiers to a mesh with shape keys, so the retopologised face mesh must have no
  other modifiers left (apply them before building the shape keys).
- **Both slots per clip.** Each action animates the `head` bone (the armature's slot) and the shape
  keys (the mesh's shape-key slot). In Godot, check that each clip imports as **one** animation
  holding the `head` rotation track and the blend-shape tracks. If the exporter splits them into
  separate animations, fix the export settings or the action's slots before preparing more clips.

## 9. First Build

- Tier 1 clips (§4.7), the layers and filters (§6), auto-blink and eye aim (§7).
- The head goes into the Zurd **after `tinker/pursuit-zurds` is merged into `main`**. Then
  `feat/floating-head` is rebased onto `main`, and the Godot side (clip names, filters, layers, eye
  aim, and the face controller that reads the Zurd's state) gets its own build plan.
- Until then, the work is authoring the Blender clips to this doc.

## 10. Out of Scope

- Tier 2 and 3 clips (reactions, tics, `sulking`, `watching`, `charging`): after a playtest of tier 1.
- Lip sync or sounds.
- Replacing the colour overlay: the face works alongside it.
- Eye drift or wobble while stunned or dazed.

## 11. Open Items

Answer by number.

1. **Tinting the eyes.** The colour overlay tints one mesh today. Should it tint the eyes too, or
   leave them untinted so they stand out?
2. **Syncing the latch squeeze.** Should the `latched` loop restart on each bump, so its squeeze
   lands with the bump? (Recommended: yes. It's a code detail for the build plan.)
3. **Tic frequency.** How often should tics play when calm, and how much more often when angry?
   (A starting point: every 6–12 s calm, every 2–4 s at the Hostile point.)
