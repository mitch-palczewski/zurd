# Floating Head Facial Animation: Blender 4.5 to Godot 4.7

Oct 31, 2026 · @Aude

A lean workflow for a multi-person team: one rigged floating head with bone-driven facial
animation, authored in Blender, exported as `.glb`, and triggered from code in Godot.

> **zurd repo notes**
> - The controller is implemented in **GDScript** (`scenes/characters/head/head.gd`), not C#,
>   to match the project convention (gameplay = GDScript; C# is lidar-only). The
>   `AnimationTree` / `StateMachine` / `OneShot` / `Blend2` API is identical in GDScript. The
>   original C# listing from this spec is preserved at the bottom for reference.
> - **Put `head.glb` in `assets/models/characters/`** (see `assets/models/README.md`). The GLB
>   post-importer (`scripts/import/glb_post_importer.gd`) is the project's default for every
>   scene import, and the folder decides what it does. In `characters/` it only saves copies of
>   the mesh and vertex-colour material (`assets/meshes/head.res`,
>   `assets/materials/objects/head_mat*.res`) and returns the imported scene unchanged, so the
>   armature, bone animations and blend shapes are kept. Never put it in `objects/` or
>   `scenery/`: those generate a rigid or static scene with a convex collider, rebuilt from the
>   bare meshes with no skeleton or animations. Don't change the import script in the Import
>   dock; leave the project default.
> - The wrapper scene and scripts live next to each other in `scenes/characters/head/` (a script
>   attached to a scene lives next to that scene).

## 1. The setup at a glance

- **Pinned versions (everyone):** Blender 4.5.3 LTS, Godot 4.7.2 stable (.NET), and the same
  .NET SDK. Noted in the repo README; mismatched versions are the usual cause of import
  differences between machines.
- **One file:** `head.glb` holds the mesh, facial skeleton, materials and every action. A
  single non-humanoid character needs no separate animation library and no retargeting.
- **Commit the `.glb`, not just the `.blend`,** so everyone gets identical imports whether or
  not they have Blender open. Export it to `assets/models/characters/head.glb`.
- **In Godot:** a wrapper scene whose `AnimationTree` layers expression, talking and blinking,
  driven by a small API: `set_expression()`, `set_talking()`, `blink()`.

## 2. Blender: build the head

### Orientation and scale
- Pick a scale once (1 unit = 1 m) and keep it.
- The face points toward -Y in Blender (toward the Front view). After export it faces +Z in
  Godot, which is Godot's model-front convention.
- Mesh and armature at the origin. Apply All Transforms (Ctrl+A) before skinning.

### Facial rig
- A root bone (`head`) at the pivot, then deform bones for the jaw, lips, brows (L/R), upper
  and lower eyelids (L/R) and eyes (L/R).
- Weight teeth and tongue to the jaw. Weight eyeballs 100% to their eye bones so they stay
  rigid and can be aimed later.
- Control and helper bones (IK targets, sliders, driver bones) stay non-deform; export strips
  them.
- Max 4 influences per vertex: Weights > Limit Total (4), then Normalize All.
- Use short, stable names with L/R suffixes (`brow.L`, `lid_upper.R`). You will tick bones by
  name in Godot's blend filters.
- Optional: lips often read better with shape keys. These export as blend shapes and import as
  blend-shape tracks next to the bone tracks, so you can mix the two.

## 3. Blender: the animations

**The animation contract.** Agree on these names as a team; renaming a clip breaks the
`AnimationTree`. (These names live in `scenes/characters/head/head_clips.gd`.)

| Clip | Type | Notes |
|---|---|---|
| `idle` | loop | Subtle breathing and brow drift; the base layer |
| `blink` | one-shot | About 0.15 to 0.25 s; only the eyelid bones are used |
| `talk_loop` | loop | Generic jaw and lip flap; only the mouth bones are used |
| `happy`, `angry`, `sad`, `surprised` | held pose | Short loop or a pose held for 2+ frames |
| `react_*` | one-shot | Optional big moments (laugh, shock); return to idle |

### Rules
- One action per clip. Give each a Fake User (shield icon) so it exports.
- Same frame rate for every clip (30 fps).
- Set a Manual Frame Range on each action, and tick Cyclic Animation on loops.
- Pose the whole face in each clip. Godot's filters choose which bones each layer drives, so a
  blink can play over `angry` without the two fighting.
- Don't animate the float/bob in Blender. Do it in code (section 6) so it never clashes with
  the facial clips and can be tuned live.
- Blender 4.4+ stores actions in "slots". Keep one slot per action for the armature. Any old
  export or bake add-on that hasn't been updated for slotted actions may misbehave.

## 4. Blender: export (glTF 2.0)

Save these settings as a Collection Exporter on the head's collection (Collection Properties >
Exporters > glTF) and commit the `.blend`. Whoever exports then gets identical settings with
one click.

| Setting | Value |
|---|---|
| Format | glTF Binary (.glb) |
| Include | The head collection only (armature + meshes) |
| Transform > +Y Up | On |
| Mesh > Apply Modifiers | On |
| Shape Keys | On if you use them |
| Armature > Export Deformation Bones Only | On |
| Skinning > Include All Bone Influences | Off (keeps 4) |
| Compression (Draco) | Off; Godot can't import it |
| Animation > Mode | Actions |
| Animation > Reset pose bones between actions | On |
| Animation > Sampling | On, rate 1 |
| Animation > Optimize Animation Size | On |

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
- Import Rest as RESET on.
- Remove Immutable Tracks on.
- Trimming off; it can collapse held-pose clips.
- **Leave the import script at the project default** (`glb_post_importer.gd`). In
  `assets/models/characters/` it leaves the rig alone. Don't clear it or swap it per file.

### Advanced Import Settings (double-click the file)
- Set Loop Mode per clip: Linear for `idle`, `talk_loop` and the expression poses; None for
  `blink` and `react_*`.
- Only if you add Godot-side tracks (a sound on `react_laugh`, say): turn on Save to File and
  Keep Custom Tracks so they survive re-exports.

### Wrapper scene
Never edit the imported scene itself; it is regenerated on every reimport.

```
Head (Node3D)  <- head.gd
|-- Model (instance of head.glb)
|   |-- Skeleton3D, meshes
|   |-- AnimationPlayer
|-- AnimationTree  (Anim Player = Model/AnimationPlayer)
```

Optional: for eyes that follow a target, turn on Editable Children on `Model` and add a
`LookAtModifier3D` per eye bone as a child of the `Skeleton3D`.

## 6. Godot: AnimationTree and the controller

**Tree layout.** Root = `AnimationNodeBlendTree`, chained left to right. The node names must be
exactly `Expression`, `Talk`, `Blink` — the controller addresses them by those parameter paths.

1. **Expression:** a StateMachine with states `idle`, `happy`, `angry`, `sad`, `surprised` and
   any `react_*` clips. Use cross-fade transitions (about 0.2 s). Each `react_*` returns to
   `idle` with an At End transition.
2. **Talk:** a Blend2. Input = Expression, blend input = `talk_loop`. Enable Filter and tick
   only the jaw and lip bones.
3. **Blink:** a OneShot. Input = Talk, shot = `blink`. Enable Filter and tick only the eyelid
   bones. Fade in/out about 0.05 s.
4. **Output.**

The GDScript controller (`scenes/characters/head/head.gd`) exposes:
`set_expression(name)`, `set_talking(on)`, `blink()`, an auto-blink loop, and the code-driven
bob. Gameplay code calls only those three methods and never touches tree parameter paths, so
renaming something in the tree only touches `head.gd`. Clip names live in `HeadClips`
(`head_clips.gd`) so a rename is centralized. To react when a clip ends, connect
`AnimationTree.animation_finished`.

### Original C# listing (reference only — the repo uses the GDScript port above)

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
