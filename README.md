# Pile Deployments from FEED (Collective) Trophy Room
# The Terror of the all consuming *Zurd*
Developed by the Feed Collective: Eben Kling, Aude Jomini, Phil Lique, Mitch Palczewski

In this multiplayer immersive game guests steer a Trans-dimensional Trophy Room through a vast expanse of space. Players deploy objects from the room's cache of curiosities to build islands of matter and defend their constructions from an infestation of roving *Zurd* skulls which gobble up objects. Players can defend their constuctions by swatting these pests like flies. If *Zurds* are getting hungry and the ship is not properly defended, they will attempt to eat the ship. 

---
---
---
---

# Repo Set up
### Required Applications 
- [.NET SDK](https://dotnet.microsoft.com/en-us/download) - Allows you to run Godot Engine with C# 
- [Godot Engine - .NET](https://godotengine.org/download/windows/) - Make sure to select the .NET version
- [IDE like Visual Studio Code](https://code.visualstudio.com/) - Allows the editing of scripts and github integration

### Pinned versions
Everyone on the team uses the same versions — mismatches are the usual cause of import differences between machines:
- **Blender 4.5.3 LTS** — for authoring models/characters exported as `.glb`. For rigged, facially-animated characters follow [claude/plans/head_facial_animation.md](claude/plans/head_facial_animation.md).
- **Godot 4.7.2-stable — .NET (mono)**.
- **.NET 10 SDK** — required to build the C# lidar code.

## Running the project
### Cloning the project in Visual Studio Code
1. In VSCode open the desired workspace folder (**File -> Open Folder**).
> Note: Cloning the repository will automatically create a child folder for the project to live in.
> For Example create a folder called zurd-worspace and navigate to it in your IDE then clone the repo into it. A workspace folder is a great place to include sketches and material that is associated or yet to make it into the project.
2. Clone the repository. To clone the repository in VS code, in the top left navigate to **Terminal -> New Terminal**. Paste the following command into the terminal and press **Enter**. You should see a new folder called *Zurd* appear in your directory. This contains the project files. 
```
git clone https://github.com/mitch-palczewski/zurd.git
cd zurd
```
3. Open the *Zurd* folder in VS Code. Again go to **File -> Open Folder** and select the newly create *Zurd* folder.
> Success you are all set up in VS code. This is where you will be making git commits and editing scripts.

> ***OPTIONAL:* VScode Extensions**
> - godot-tools
> - Godot Files
> - C# Tools for Godot


### Opening the project in Godot 
1. Open Godot (the .net version)
2. Select *Import* in the top left.
3. Navigate to the *Zurd* folder cloned in the previous step and *Select Current Folder*
> Import and Godot will open up the project

# Git Commits
## How to commit in VS Code 
1. After making changes to the project navigate to the *Source Control* tab on the upper left hand side (the three dots connected with a branch).
2. Stage the files you wish to commit with the *+* button
3. Add a message like `commit tag : commit description `
> See the commit message standards bellow
4. Press Commit

## Git Commit Message Standards 

A git commit message should be of the form `commit tag (tag detail) : commit description `

### Commit Tags 
- `feat` - A new feature or capability added to the codebase.
> Example: `feat(player): Added flight controls` 
- `fix` - A bug fix or error resolution.
> Example: `fix(ui): Resolve status bar scaling`
- `docs` - Documentation-only changes (e.g., README updates, comments).
> Example: `docs`: updated readme
- `asset` - Adding media like models, images, audio
> Example: `asset(models): Added models to be launched`
- `tool` - An editor tool or enhancement.
- `refactor` - Script changes that do not change functionality. Like naming or code structure.

---
---
---
---

# Collision Layers 

Collision Layer ("Who am i?"): The category or identity assigned to the object itself. Its identity. It tells Godot which "bucket" this object belongs to.

Collision Mask ("Who do I collide with?"): The list of categories this object actively scans and checks for collisions against. It tells Godot which other objects this specific body should collide with or detect.

> The layer names are also set in Project Settings → Layer Names, so the Inspector shows them.
> The glb_post_importer.gd auto assigns imported .glb collision layers and masks. The generated Static object (models in `assets/models/scenery/`) gets assigned Layer 1 and the generated Rigid Object (models in `assets/models/objects/`) gets assigned Layer 3. 



### Collision Layer Definitions

| Layer # | Name | Description |
| ------- | -------- | --------- |
| Layer 1 | Environment | Static ground, Immovabele structures |
| Layer 2 | Player | Player, Ship |
| Layer 3 | Objects | Floating objects, collidable objects, space junk |
| Layer 4 | Enemies | Enemy Zurd |
| Layer 5 | UI | Clickable elements, interactable objects|


### Example implementation:

| Entity Type | Layer (Who am I?) | Mask (Who do I collide with?) | Notes |
| ------------ | ---------------- | ------------------ | ------ |
| **Environment** | 1 | None (0) | Disables unnecessary |
| **Player** | 2 | 1, 3, 4, 5 | Collides with ground, walls, floating objects, and enemies |
| **Object**s | 3 | 1, 2, 3, 4 | Floating Objects bounce off everything |
| **Enemies** | 4 | 1, 2, 3 | Enemies collide with walls, objects, and the player | 
| **UI** | 5 | None (0) | Interactable objects, 3d buttons, or triggers, need to be collided with but does not collide |

---
---
---
---

# Autoload Scripts

Autoload scripts in Godot are global scripts allowing functions to be called throughout the application without instancing a scene. 

| Autoload Name | Script Path | Responsibility |
| :--- | :--- | :--- |
| **EventBus** | `res://scripts/autoload/event_bus.gd` | Central message bus for global signals (interaction, spawning, UI). |
| **SceneChanger** | `res://scripts/autoload/scene_changer.gd` | Handles asynchronous scene loading and transition overlays. |
| **ObjectTracker** | `res://scripts/autoload/object_tracker.gd` | Tracks every object a Zurd can target: loose launched objects and objects fused into a sculpture mass. |
| **Controllers** | `res://scripts/autoload/controllers.gd` | Gives each connected controller its own layout (profile), saved per computer. |
| **Graphics** | `res://scripts/autoload/graphics.gd` | Performance settings (preset, resolution, shadows, reflections, sky canopy, anti-aliasing, frame limit), saved per computer; F3 shows the frame rate. |



