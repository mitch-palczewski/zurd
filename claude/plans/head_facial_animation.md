# Floating Head Facial Animation: Blender 4.5 to Godot 4.7

Oct 31, 2026 · @Aude · updated Nov 29, 2026

A lean workflow for a multi-person team: one floating Zurd head with mocap facial animation
(shape keys) and mocap head motion (one bone), authored in Blender, exported as `.glb`, and
driven from code in Godot.

**What to animate** (the clip list, lengths, and when each plays) is in
[`claude/design/Zurd Head Expressions Design Doc.md`](../design/Zurd%20Head%20Expressions%20Design%20Doc.md).
This doc covers **how** to get it into the game.

> **zurd repo notes**
> - The controller is implemented in **GDScript** (`scenes/characters/head/head.gd`), not C#,
>   to match the project convention (gameplay = GDScript; C# is lidar-only). The
>   `AnimationTree` / `StateMachine` / `OneShot` / `Blend2` API is identical in GDScript. The
>   original C# listing from this spec is kept at the bottom for reference only.
> - **Put `head.glb` in `assets/models/characters/`** (see `assets/models/README.md`). The GLB
>   post-importer (`scripts/import/glb_post_importer.gd`) is the project's default for every
>   scene import, and the folder decides what it does. In `characters/` it only saves copies of
>   the mesh and vertex-colour material (`assets/meshes/head.res`,
>   `assets/materials/objects/head_mat*.res`) and returns the imported scene unchanged, so the
>   armature, animations and blend shapes are kept. Never put it in `objects/` or `scenery/`:
>   those generate a rigid or static scene with a convex collider, rebuilt from the bare meshes
>   with no skeleton or animations. Don't change the import script in the Import dock; leave the
>   project default.
> - The wrapper scene and scripts live next to each other in `scenes/characters/head/` (a script
>   attached to a scene lives next to that scene).
> - **The scaffold on `feat/floating-head` predates this update.** `head.gd`, `head_clips.gd` and
>   `head.tscn` still use the first draft's Expression → Talk → Blink tree and its clip names.
>   They are rebuilt to §6 in their own build plan, after `tinker/pursuit-zurds` is merged into
>   `main` and this branch is rebased (design doc §9).

## 1. The setup at a glance

- **Pinned versions (everyone):** Blender 4.5.3 LTS, Godot 4.7.2 stable (.NET), and the same
  .NET SDK. Noted in the repo README; mismatched versions are the usual cause of import
  differences between machines.
- **One file:** `head.glb` holds the face mesh and its shape keys, the `head` bone, the two eyes,
  the materials and every action. A single non-humanoid character needs no separate animation
  library and no retargeting.
- **Commit the `.glb`, not just the `.blend`,** so everyone gets identical imports whether or
  not they have Blender open. Export it to `assets/models/characters/head.glb`.
- **In Godot:** a wrapper scene whose `AnimationTree` layers the expression, anger, head tics,
  chewing, reactions, blinks and head motion (§6), plus code that aims the eyes.

## 2. Blender: build the head

### Orientation and scale
- The same size as `Zurd_01` (about 1.13 m on each side), so the Zurd's colliders, mouth and
  labels still fit (design doc §2). 1 unit = 1 m.
- The face points toward −Y in Blender (toward the Front view). After export it faces +Z in
  Godot, which is Godot's model-front convention; the Zurd scene turns it to face forward.
- Mesh, armature and origin at the centre of the head. Apply All Transforms (Ctrl+A) before
  skinning.

### Rig
- **Face:** one mesh, retopologised to quads, carrying the ~52 ARKit-style **shape keys** from the
  face mocap (`jawOpen`, `browDownLeft`, `eyeBlinkLeft`, ...). Keep the mocap's names exactly:
  Godot's layer filters find the channels by name (§6.2).
- **Armature:** a single bone named exactly `head`, at the head's pivot, carrying the mocap head
  rotation. Weight the whole face mesh 100% to it.
- **Eyes:** two objects, `eye.L` and `eye.R`, each with its pivot at the eyeball centre and its
  rest pose looking straight out of the face. Parent them to the `head` bone (Bone parent, not
  weighted) so they follow the head. Code aims them; no clip keys them.
- Teeth and tongue, if they're separate objects: weight them to `head` too and let the shape keys
  move them, or make them part of the face mesh.

*(Superseded: the first draft's jaw, lip, brow and eyelid bones. The face is shape keys now, and
`head` is the only bone.)*

## 3. Blender: the animations

**The animation contract** is the clip list in the design doc (§4): names, loop or one-shot, and
the frame range of every clip. Agree on the names as a team; renaming a clip breaks the
`AnimationTree`. The names will live in `scenes/characters/head/head_clips.gd`.

The first build needs **tier 1**, 11 clips, 661 frames in all:

| Clip | Type | Range (30 fps) |
|---|---|---|
| `idle` | loop | 1–151 |
| `hungry` | loop | 1–91 |
| `annoyed` | held pose | 1–2 |
| `hostile` | loop | 1–121 |
| `latched` | loop | 1–46 |
| `stunned` | loop | 1–37 |
| `scared` | loop | 1–61 |
| `dazed` | loop | 1–121 |
| `chew_loop` | loop | 1–16 |
| `gulp` | one-shot | 1–9 |
| `blink` | one-shot | 1–6 |

Tier 2 adds reactions, the `head`-only tics (`tic_shake`, `tic_tilt`, ...), `sulking` and
`watching`; tier 3 adds the rest (design doc §4.2–§4.6).

*(Superseded: the first draft's `talk_loop`, `happy`, `angry`, `sad` and `surprised`. See the mapping
in design doc §4.7.)*

### Rules
- One action per clip, named as in the contract. Give each a Fake User (shield icon) so it
  exports.
- Same frame rate for every clip (30 fps).
- Set a Manual Frame Range on each action. On a loop, the last frame is an exact copy of the first,
  and Cyclic Animation is ticked (design doc §4.1).
- Pose the whole face in each clip: every clip is a whole-face take. Godot's filters choose which
  channels each layer drives, so a chew can play over `hostile` without the two fighting.
- Remove the performer's own blinks from the expression takes (auto-blink adds them). Keep
  deliberate lid poses.
- Keep the `eyeLook*` channels at 0, and don't key the eye objects: code aims the eyes.
- The `head` bone: rotation only, within about ±15°, and every loop ends at the angle it starts
  with.
- Don't animate the float/bob in Blender. The Zurd's movement code bobs and sways the whole Zurd,
  so it never clashes with the clips.
- Blender 4.4+ stores actions in "slots". Each clip's action has two: the armature's (the `head`
  bone) and the face mesh's shape keys. Keep both slots in the one action. Any old export or bake
  add-on that hasn't been updated for slotted actions may misbehave.

## 4. Blender: export (glTF 2.0)

Save these settings as a Collection Exporter on the head's collection (Collection Properties >
Exporters > glTF) and commit the `.blend`. Whoever exports then gets identical settings with
one click.

| Setting | Value |
|---|---|
| Format | glTF Binary (.glb) |
| Include | The head collection only (armature, face mesh, eyes) |
| Transform > +Y Up | On |
| Mesh > Apply Modifiers | On (only the Armature modifier should be left on the face mesh; see below) |
| Shape Keys | On |
| Animation > Shape Keys Animations | On |
| Armature > Export Deformation Bones Only | On |
| Skinning > Include All Bone Influences | Off (only `head` is used) |
| Compression (Draco) | Off; Godot can't import it |
| Animation > Mode | Actions |
| Animation > Reset pose bones between actions | On |
| Animation > Sampling | On, rate 1 |
| Animation > Optimize Animation Size | On |

**Check with a test export of two clips** before preparing the rest:
- **Modifiers and shape keys.** The Armature modifier is fine: it exports as skinning. Blender can't
  apply most other modifiers to a mesh with shape keys, so apply any others (subdivision, mirror)
  before the shape keys are built.
- **One animation per clip.** In Godot, each clip must import as one animation holding both the
  `head` rotation track and the blend-shape tracks. If the exporter splits them into separate
  animations, fix the export settings or the action's slots first.

## 5. Godot: import

```
res://assets/models/characters/
    head.glb      # source, committed (the importer keeps its rig; mesh/material copies only)
res://scenes/characters/head/
    head.tscn     # wrapper scene: what the game uses
    head.gd       # the controller
    head_clips.gd # clip-name constants
```

### Import dock (`head.glb`)
- Animation > Import on, FPS 30 (match Blender).
- Import Rest as RESET on. The `HeadMotion` layer blends toward this rest pose (§6.4).
- Remove Immutable Tracks on. It only drops channels left at their rest value.
- Trimming off; it can collapse held-pose clips.
- **Leave the import script at the project default** (`glb_post_importer.gd`). In
  `assets/models/characters/` it leaves the rig alone. Don't clear it or swap it per file.

### Advanced Import Settings (double-click the file)
- Set Loop Mode per clip: **Linear** for every loop and held pose (`idle`, `hungry`, `annoyed`,
  `hostile`, `latched`, `stunned`, `scared`, `dazed`, `chew_loop`, and later `sulking`, `watching`,
  `charging`); **None** for `blink`, `gulp`, `react_*` and `tic_*`.
- Only if you add Godot-side tracks (a sound on a reaction, say): turn on Save to File and Keep
  Custom Tracks so they survive re-exports.

### Wrapper scene
Never edit the imported scene itself; it is regenerated on every reimport.

```
Head (Node3D)  <- head.gd
|-- Model (instance of head.glb)
|   |-- Skeleton3D (bone: head)
|   |   |-- face mesh (MeshInstance3D, skinned to head, with the blend shapes)
|   |   |-- BoneAttachment3D (head)
|   |       |-- eye.L, eye.R
|   |-- AnimationPlayer
|-- AnimationTree  (Anim Player = Model/AnimationPlayer)
```

Godot puts the eyes under a `BoneAttachment3D` because they're parented to the `head` bone. Check
the exact node names after the first import; code finds the eyes by their names.

## 6. Godot: AnimationTree and the controller

### 6.1 How the layers split the face
Every shape key imports as its own blend-shape track, and the `head` bone as a rotation track.
Every clip keys all of them. Each layer above the Expression layer has a **filter**, the tracks it
controls. Tracks on its filter come from that layer's clip, and the rest pass through from the
layer below. Nothing is separated in Blender.

### 6.2 Filters, set in code
`head.gd` builds the filters when it starts, matching shape-key names by their prefix
(`AnimationNode.set_filter_path()`), so they stay right after every re-export. Nobody ticks tracks
by hand.

| Filter | Tracks |
|---|---|
| Mouth | `jaw*`, `mouth*`, `cheek*`, `tongueOut`, and the `head` bone |
| Anger | `brow*`, `eyeSquint*`, `noseSneer*` |
| Blink | `eyeBlinkLeft`, `eyeBlinkRight` |
| Head | the `head` bone |

### 6.3 Tree layout
Root = `AnimationNodeBlendTree`, chained bottom to top. The node names must be exactly as below,
because the controller addresses them by their parameter paths.

| Node | Type | Filter | Driven by |
|---|---|---|---|
| `Expression` | StateMachine: `idle`, `hungry`, `hostile`, `latched`, `stunned`, `scared`, `dazed` (and tier 2–3 states), cross-fades of about 0.2 s | — | the Zurd's behaviour (design doc §3) |
| `Anger` | Blend2 with `annoyed` | Anger | anger ÷ the Hostile point, in `idle` and `hungry` only |
| `Tic` | OneShot, `tic_*` | Head | random, more often with anger (tier 2) |
| `Chew` | Blend2 with `chew_loop` | Mouth | eases in while eating; its speed is set per bite |
| `Gulp` | OneShot, `gulp` | Mouth | every bite |
| `React` | OneShot, `react_*` | — | the moments in design doc §3 (tier 2) |
| `Blink` | OneShot, `blink`, fades of about 0.05 s | Blink | auto-blink every 2–5 s |
| `HeadMotion` | Blend2 toward the rest pose | Head | the head-motion amount (§6.4) |

### 6.4 Head-motion amount
How much of the mocap head motion shows, from 0 (the head held at rest) to 1 (the full capture),
tunable in the Inspector without re-exporting. Code can lower it while the body is already moving a
lot (stun tumbles, the blast drift).

### 6.5 Eye aim
Each frame, code turns `eye.L` and `eye.R` toward what the Zurd is after, at most about 35° from the
head's current forward, easing rather than snapping (design doc §7). No `LookAtModifier3D` is
needed, because the eyes are objects, not bones.

### 6.6 The controller
The controller exposes a small API. Gameplay code (a Zurd face controller that reads the Zurd's
state) calls only that and never touches tree parameter paths, so renaming something in the tree
only touches `head.gd`. Clip names live in `HeadClips` (`head_clips.gd`) so a rename is centralised.
To react when a clip ends, connect `AnimationTree.animation_finished`. The exact API is set in the
build plan.

### Original C# listing (superseded; reference only)

The first draft's controller, for the Expression → Talk → Blink tree. The repo uses GDScript, and
the tree is now §6.3.

```csharp
using Godot;

public partial class Head : Node3D
{
    [Export] public float BobHeight = 0.05f;
    [Export] public float BobSpeed = 1.5f;

    private AnimationTree _tree;
    private AnimationNodeStateMachinePlayback _expression;
    private Node3D _model;
    private float _talk, _talkTarget, _time;

    public override void _Ready()
    {
        _tree = GetNode<AnimationTree>("AnimationTree");
        _model = GetNode<Node3D>("Model");
        _expression = (AnimationNodeStateMachinePlayback)_tree.Get("parameters/Expression/playback");
        AutoBlink();
    }

    public override void _Process(double delta)
    {
        float dt = (float)delta;
        _time += dt;

        // Floating bob in code, so it never fights the facial clips
        _model.Position = new Vector3(0, Mathf.Sin(_time * BobSpeed) * BobHeight, 0);

        // Ease talking in and out instead of snapping
        _talk = Mathf.MoveToward(_talk, _talkTarget, dt * 8f);
        _tree.Set("parameters/Talk/blend_amount", _talk);
    }

    public void SetExpression(StringName name) => _expression.Travel(name); // "happy", "angry", ...
    public void SetTalking(bool on) => _talkTarget = on ? 1f : 0f;
    public void Blink() =>
        _tree.Set("parameters/Blink/request", (int)AnimationNodeOneShot.OneShotRequest.Fire);

    private async void AutoBlink()
    {
        while (IsInstanceValid(this) && IsInsideTree())
        {
            await ToSignal(GetTree().CreateTimer(GD.RandRange(2.0, 5.0)), SceneTreeTimer.SignalName.Timeout);
            Blink();
        }
    }
}
```
