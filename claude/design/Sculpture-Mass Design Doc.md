# Sculpture-Mass Design Doc

Zurd game · Godot (GDScript) · Functional design with implementation notes only where a decision is needed

## 1. Overview

The player builds a **sculptural mass** out of objects. The player's ship launches rigid body objects into other objects; once an object has hit enough times it fuses to what it hit, or, if what it hit is the same kind of object, **combines** with it into one bigger object. Enemy Zurds, when provoked, eat objects off a mass to shrink it. When a mass reaches the threshold object count it transforms into a **cloud**, permanently, and ascends above the play area to drift for the rest of play. The world has zero gravity.

## 2. Core Concepts

| Term | Meaning |
| --- | --- |
| Loose object | A rigid body launched by the ship (or broken off a mass). Floats freely until it fuses. |
| Mass | A group of fused objects that moves as one body. More than one mass can exist at once. |
| Cloud | A mass that has reached 100% of the threshold. Permanent; cannot shrink or be eaten. |
| Cloud progress | Object count divided by the threshold count, from 0% to 100%. |
| Combined object | Two or more matching objects merged into one bigger object (4.10). |
| Part | One launched object's worth of matter. A plain object is one part; a combined object is all the parts that went into it. |

Object counts in this doc count parts: a combined object made of 3 objects counts as 3.

## 3. Parameters

All parameters are exposed as exported values so they can be tuned.

| Parameter | Description | Starting value |
| --- | --- | --- |
| Cloud threshold count | Objects needed to transform a mass into a cloud | 60 (range under consideration: 60-100) |
| Hits to fuse | Collisions before a loose object fuses, or combines with a matching object. May be set to 1 for simplicity | Tune by feel |
| Cloud zone | Where finished clouds circle | See the Cloud-Formation Design Doc §4.4 (`CloudSky`) |
| Mass damping (linear / angular) | Slows a mass so it does not float forever | Tune by feel |
| Eat duration | Time a Zurd needs to eat one object, or one part of a combined object | Tune by feel |
| Combine size mode | How a combined object's size is worked out (4.10): *Add volumes* (scales 3 and 4 make about 4.5) or *Add scales* (3 + 4 = 7). A toggle for testing | Add volumes |
| Resize animation time | Length of the grow and shrink animation. Short and snappy | About 0.25 s, tune by feel |
| Refuse delay | Time after an object leaves a mass (knocked or fallen off) before its hits count again, so it drifts clear instead of fusing straight back (4.1). 0 = no delay | 1 s |
| Detach speed | Extra speed pushing an object that leaves a mass away from it, on top of the mass's own velocity at that point (4.6) | 1 m/s |
| Fuse push | How hard a fusing object pushes the mass. 1 = plain momentum conservation (4.1); higher counts the object as that many objects, so masses get knocked around more | 1 (the world currently uses 7.15) |
| Fuse spin | How much an off-centre fuse spins the mass. 0 = no spin; 1 = roughly physical (5) | 0 (the world currently uses 3.25) |
| Growth break depth | How far a growing object must push into a fused neighbour before the neighbour breaks off (4.10) | 0.1 m |
| Cloud transition time | How long the white burst takes to settle into the cloud look (4.7) | 2 s (most of the flash is gone in about 0.3 s) |
| Rise delay | How long a new cloud holds still before it rises, so guests see the change (4.7) | 0.8 s (Cloud-Formation Design Doc §4.4) |
| Targets and shapes | When targets appear, what counts as a hit and how shapes form (4.11) | On the `SculptureShaper` node; see 4.11 |

## 4. Behaviors

### 4.1 Adding objects (fusion)

- The ship launches a rigid body object. On its own, a single object floats freely.
- Every collision between a loose object and another object, or an object in a mass, increments that object's hit counter.
- When the hit counter reaches *Hits to fuse*, the object fuses to the thing it is touching. Until then it clatters and bounces off as normal, which is the intended feel.
- If the thing it is touching at that moment is a matching object, loose or in a mass, the two **combine** instead of fusing (4.10).
- Two loose objects that collide also need to reach the hit counter before they form a new mass. (To be revisited as a special case if it does not feel right.)
- When two loose objects form a mass, the mass is created at their combined position.
- Fusion plays a **fusion animation** and a **fusion sound** (placeholders).
- **Momentum is conserved.** The velocity of the mass after fusion is the mass-weighted average of the mass and the incoming object. Each fused object therefore changes the mass's velocity less as the mass grows. *Fuse push* above 1 deliberately exaggerates the incoming object's weight in this average.
- **No impact threshold:** a collision at any speed counts toward the hit counter. There is no minimum impact speed and no cooldown, with one exception: an object that has just left a mass ignores hits for *Refuse delay*. Without it, a broken-off object, which starts out touching its old neighbours, would fuse straight back, and a falling-off chunk would re-form as a new mass at once.

### 4.2 Multiple masses and merging

- More than one mass can exist at the same time.
- When two masses collide and merge, their objects are shared into one mass, and the combined object count is used for the threshold.
- The merged mass conserves momentum, like any other fusion.
- If the two objects that touch when the masses meet are matching objects, they also combine (4.10). Only that touching pair combines.
- Each mass tracks its own count and its own cloud progress.

### 4.3 Mass movement

- A mass is free floating.
- Its velocity is changed by fused objects (4.1), the ship colliding with it, and Zurds running into it.
- Damping slows it over time so it does not drift forever.

### 4.4 Growth and cloud blend

- Fused objects stay **solid**: opaque, shaded and casting shadows like loose objects, so a mass reads as a real thing until it becomes a cloud.
- As the mass grows, each object's look moves **part of the way** toward cloud-like: color toward white (about 45% of the way just before 100%) and slightly more matte. The change eases in, so most of it comes in the last stretch.
- The blend follows cloud progress, so it is **reversible**: if objects are eaten or broken off, the blend moves back.
- At 100% the appearance **jumps** (see 4.7). The blend deliberately stops well short of the cloud look, so the jump is big.

### 4.5 Zurds eating objects

- Zurd behavior (provocation, targeting) is covered in the separate Zurd design doc. The mass only needs to support the following.
- A Zurd eats one object at a time. Eating takes *Eat duration*.
- Objects have no individual health. If the Zurd is interrupted, the object is unharmed and stays on the mass.
- The object count drops **only when eating finishes**.
- **Combined objects are eaten one part per bite.** Each bite takes *Eat duration* and removes the most recently added part, so the object visibly shrinks back the way it grew. The Zurd keeps chewing while the object stays in its mouth, and the object is gone when its last part is eaten. The count drops by one per bite. This applies to loose combined objects too.
- When an object (or a part) is eaten, the whole mass **blinks red** and a **scream of devastation sound** plays (placeholders).
- If the eaten object was holding other objects to the mass, the dependents fall off (see 4.8).
- A mass that is a cloud can no longer be eaten. Zurds may still try, but nothing happens.

### 4.6 Ship collision

- If the ship collides with a mass, a **collision sound** plays (placeholder).
- Only the objects the ship actually hits break off. They become loose rigid bodies again and can be re-fused later.
- The ship's impact also changes the mass's velocity.
- Broken-off objects carry the mass's velocity at their position, plus *Detach speed* away from the mass, so they leave naturally.
- A combined object breaks off whole and stays combined.

### 4.7 Cloud transformation

- When a mass's object count reaches the *Cloud threshold count*, a **gong sound** plays and the mass takes on full cloud properties.
- At 100% the objects stay visible but the look jumps at once: the whole mass flashes white and every object puffs up (to 1.5× in 0.15 s), then over the *Cloud transition time* the flash settles into the see-through, glowing cloud material and each object settles 1.2× its size, so the cloud reads fuller and softer. Each object puffs around its own middle. Additional cloud puffs or fog may appear around the mass (placeholder effect). The mass does not collapse.
- The cloud holds still for the *Rise delay*, then rises into the cloud zone, high above the play area, growing as it goes (Cloud-Formation Design Doc §4).
- **Permanent:** a cloud never shrinks back, and Zurds are no longer a threat to it.
- **Collisions:** a cloud stops colliding with the ship, Zurds and new objects, so it does not interfere with gameplay.
- As a cloud it circles the play area in a slow gyre with the other clouds for the rest of play (Cloud-Formation Design Doc §4.3). This is purely cosmetic.
- The game keeps accepting new objects after a cloud forms, so a new mass can start. The end-game state is out of scope for now.

### 4.8 Structural dependents

- Each fused object remembers which fused objects it was touching when it fused.
- When an object is removed (eaten or knocked off), any objects no longer connected to the main body fall off as loose rigid bodies.
- If the structure splits into two chunks, the larger chunk (by count) stays as the mass. The smaller chunk falls off as loose objects.
- A combined object that shrinks from a bite keeps everything it is attached to, even if a gap opens. Only removing it breaks its links.

### 4.9 Cloud look (material)

The look comes from two materials per mass, each shared by all its fused objects: a solid blend material before 100%, driven by a single cloud amount value, and a cloud material from 100%. A cloud also gets puffs and wisps (Cloud-Formation Design Doc §4.2); fog is deferred.

- Cloud amount equals cloud progress (0 to 1) and updates whenever the mass's object count changes.
- From 0% to 99%, each fused object stays opaque and blends part of the way from its original look toward white and matte, easing in (4.4). The blend reverses if objects are eaten or broken off.
- At 100%, the mass swaps to the cloud material: white, see-through, glowing at the rim, with a hint of each object's own color. It starts as a white flash timed to the gong (4.7). The exact cloud look is a placeholder.
- Only fused objects show the blend. An object that leaves the mass returns to its original look.
- Puffs and wisps belong to the Cloud-Formation Design Doc (§4.2); fog is out of scope for now.

### 4.10 Combining matching objects

When an object is shot into the same kind of object, the two become one bigger object instead of fusing.

- **Matching:** two objects match when they are the same model, at any size. Any loose object can combine, including objects broken off a mass.
- **When:** combining uses the hit counter. When an object's counter reaches *Hits to fuse* and the thing it is touching is a matching object, they combine instead of fusing.
- **Which pairs combine:**
  - Loose + loose: the bigger object (more parts, then larger size) stays where it is and grows; the smaller one is absorbed. The combined object's hit counter starts again from 0.
  - Loose + an object in a mass: the object in the mass grows in place and the loose one is absorbed.
  - Masses merging: only the pair that touches combines (4.2).
- **Size:** set by *Combine size mode*: add the volumes (default) or add the scales. There is no maximum size.
- **Counting:** a combined object counts as all its parts, for cloud progress and for weight, whether it is loose or in a mass.
- **Momentum:** conserved like fusion (4.1), weighted by parts.
- **Look and sound:** the collision shape grows at once; the object visibly scales up in a short, snappy animation with a **yellow flash** on the combined object only, and a **combine sound** plays (placeholders; the animation is not designed yet).
- **Breaking off:** when an object in a mass grows, the fused objects it now pushes into by more than *Growth break depth* (and didn't before it grew) break off as loose objects, pushed outward, and anything left disconnected falls off (4.8). Neighbours that were only touching stay. A loose object that grows simply shoves its neighbours away.
- **Combined objects stay combined,** including when they break off a mass. Only Zurds take them apart, one part per bite (4.5).
- **In a sculpture with a shape** (4.11) a growing object breaks nothing off: its neighbours move aside at the shape's next step instead.

### 4.11 Targets and shapes

*Added 2026-12-03 (plan `claude/plans/2026-12-03-sculpture-shape-targets-plan.md`), a first look to judge in playtests.*
*Changed 2026-12-17 (Objectives Design Doc §5.4, plan `claude/plans/archive/2026-12-17-objective-cards-plan.md`):* targets appear only while the forecast board's hard card is a ring card, on every sculpture of 2 objects or more (not 5 parts); the hits build the shape that card names, a sculpture keeps its hits from card to card, and the card is met (and the sculpture becomes a cloud) when they reach its count. There's no longer a *Sculpture targets* checkbox, and sculptures no longer become clouds by size. The bullets below are otherwise as built on 2026-12-03 to 12-05.
Targets give the players something to aim at on a sculpture. Hitting them makes the sculpture arrange itself, step by step, into a simple distinct shape, so sculptures stop all looking like heaps. The shapes don't need to be read as letters.

- **When a target appears:** whenever a sculpture holds *Target min parts* objects (5, counting every part of a combined object), it has a target: after each hit the next one comes, with no end *(playtest round 2, 2026-12-04)*. One target per sculpture for now. It goes away below 5 (the hits are kept) and comes back at 5, so a sculpture has to be big enough before it shapes itself.
- **The target:** a yellow ring that always faces the camera, *Target size* across (5 m), the same on every sculpture, rocking gently like a boat on water: it tilts side to side and toward and away (*Target sway*, 20°, over 3.5 s) and bobs (0.25 m) *(playtest round 3)*. It sits in front of the sculpture toward the camera, the sculpture's radius (how far its objects reach from its centre, in any direction) plus *Target gap* (1 m) out from its centre, at a random spot over the sculpture as the players see it: each ring picks a point in a disc facing the camera around the sculpture's centre, *Target spread* (0.7) times that radius, and keeps it relative to the view *(playtest round 2)*. The radius doesn't change as the sculpture spins, so the ring holds still on it; when objects join, leave or glide, the ring eases to the new radius over *Target ease time* (0.5 s) *(round 7: placing it by the objects nearest the camera made it jitter with the spin)*. It follows the sculpture's position and size but not its spin, so it is always on the side facing the players. Things in front of it can hide it. Its hit area is the ring's own size. No marker shows a target off screen. *(Playtest round 1, 2026-12-04: it used to spin like a coin, about 1.5× the objects' size, at a spot fixed in the sculpture's frame.)*
- **A hit:** an object launched from the ship no more than *Target hit window* ago (10 s) flying into the ring, at any speed, bounced or not. Objects that broke off a sculpture never count. The object joins the sculpture at once, ignoring the hit count and the launch no-stick time: it combines with a matching object it touches (4.10), or else fuses where it is. Being a normal join, it changes the sculpture for detaching (4.6) and fires the usual join flash. The target pops; the next one appears after *Target respawn delay* (1.5 s).
- **Misses** *(playtest round 6, 2026-12-04)*: a fresh launch (from the last 10 s) that joins a sculpture with a target without going through the ring is a miss; a target hit resets the count. *Miss steps*: 2 misses in a row hide the target, with a grey pop, for the next object that joins the sculpture; 5 in a row hide it for the next 3; the 11th ends that sculpture's targets for good (with the same grey pop). Objects joining while it's hidden aren't misses, so the count carries on when it returns. The count belongs to the sculpture (a merge keeps the survivor's).
- **The shape:** the first hit picks one at random, each equally likely, from the shape list: the flat **l** (one bar), **L**, **T** and **X**, and the 3D **jack** (three bars crossing at right angles), **pyramid** and **diamond** (two pyramids base to base, without the middle square) *(playtest round 4, 2026-12-04; V, U and + were dropped as hard to read as globs, and + is X turned)*. Each is a resource in `data/sculpture_shapes/` with its strokes (3D points; flat shapes keep z at 0) and a target colour (all yellow for now). It's laid out in the sculpture's own frame (a flat shape in its X/Y plane), centred where the sculpture's centre was then, and turns and drifts with the sculpture. The pyramid and diamond are **outlines**: each edge a thin line of objects centred on it, with room left at the corners (a filled pyramid would read as a heap). Each shape scales the stroke boldness (*Boldness scale*: 0.4 for l, so it stays a bar; 0 for the outlines).
- **Each hit is a step:** every object glides (over *Step time*, about 1 s) *Step share* (0.4; round 2 had a fifth, round 4 a quarter) of the remaining way from where it is to its place in the shape, every hit the same *(playtest round 2; it used to be 1/k with k hits left, finishing on the 5th)*. So the shape gets closer with each hit but is never exactly reached: about 78% of the way after 3 hits, 92% after 5. The object that just joined goes all the way at once. The places are worked out fresh at each step, matched nearest-first to where the objects are, so objects may trade places. Between hits nothing moves: a launch that misses the ring fuses where it lands and stays put until the next hit. **A sculpture doesn't become a cloud while its objects glide** *(round 4)*: when a hit brings it to the cloud count, the step finishes (the hitting object in its place) and then the cloud forms. A sculpture reaching the cloud count with no glide under way becomes a cloud at once, its objects where they are.
- **Places:** the shape is a stubby glob of objects that leans toward its shape, not a thin outline *(playtest round 1, 2026-12-04)*. The objects are shared out over the shape's strokes by the strokes' lengths (at least one each when there are enough). Each stroke is a bar of lanes, side by side across the stroke and in layers front to back, staggered like bricks: the fewest lanes that make the bar *Stroke boldness* (0.45; 0.7 until round 5) as wide as it is long, with layers *Layer share* (0.4; 0.75 until round 8) of the lanes in flat shapes, so a growing shape mostly grows wider and longer and only a little deeper (the jack keeps square arms), the same in every stroke, so more objects make a bigger glob with the same proportions and few make a small stubby pile. Along a lane the objects lie end to end by their longest edges, overlapping a little (*Shape spacing*, 0.85; an estimate from each object's box, not a contact check), each turned as little as possible so its longest edge lies along the stroke. Each object leans off its stroke by its own random tilt (*Shape tilt*: between 30% and 100% of 15°), kept from step to step, so the glob looks a little loose rather than neat; the overlap is what makes it a glob *(round 5: the tilt was 40° and each object also sat up to 20% of its length off its spot, *Shape jitter*, now 0; together they hid the shape)*. Bigger (combined) objects take more room in their lane. A **big** object, longer than 1.5× the sculpture's median object (a big combined one, say), counts for its length on its stroke, so its stroke takes fewer of the others until the other strokes are as long; then they're shared out by stroke length again. Big objects go on different strokes first, each on the one it lies most toward. Outside an outline a big object sits at its stroke's **tip**, centred across the bar, past every lane, so no lane runs through it (on a stroke with two free ends, the end it lies toward); in an outline it lies in the middle of its edge, and the outline grows if it must so the big object stays one thickness clear of each corner *(2026-12-05, plan `2026-12-05-shape-arms-by-parts`; a trial: the arms were laid as if the core weren't there, so the core swallowed them)*. The **core** is off for now (*Core size* 0) and kept to try again: oversized objects, longer than *Core size* times the median, would stack front to back at the point most strokes meet, the arms laid out from the rest.
- **No finished moment** *(playtest round 2)*: there is no last hit, no blink and no signal for a shape being done, and a shape is never laid out again by itself: only hits move the objects.
- **Otherwise a normal sculpture:** it spins, rolls, is pushed by physics and Zurds, sheds objects (4.6), is eaten (4.5) and becomes a cloud, which keeps the objects where they are. Gliding objects never combine (only joining objects and merging masses combine). On a merge the surviving (bigger) mass keeps its own shape and hits. The structure links (4.8) aren't changed by the shape.
- **Switches:** an `enabled` setting on the `SculptureShaper`, and a *Sculpture targets* checkbox on the main menu (on each time the game starts). F10 counts a hit on the nearest sculpture's target, for playtesting.
- **Later:** a target colour per shape so the players choose which shape to build, more than one target per sculpture, and what a well-formed shape earns.

## 5. Implementation Decision: One Rigid Body Per Mass

Each mass is a single rigid body. Fused objects become children (their mesh and collision shape), and the original loose body is removed.

- One velocity, one damping value, and one total mass per mass.
- Mass equals the object count (in parts) times the per-object mass. All parts have the same mass, whatever their size.
- Momentum conservation is one formula: `new_velocity = (M * V_mass + m * v_object) / (M + m)`.
- Removing an object spawns a new loose rigid body at its position, carrying the mass's velocity at that point.
- Shapes cannot be changed inside a physics callback, so fusion and removal are deferred by a frame.
- Angular momentum from off-center hits is approximate; treat exact conservation as optional polish. *Fuse spin* adds the spin from an off-centre fuse using an estimated inertia (0 turns it off).
- Expected size is 60-100 shapes per mass, which this approach handles comfortably. Joint-based approaches were rejected as jittery and costly at that count.

## 6. Events and Placeholders (Event Bus signals)

Animation and sound hooks are signals on an Event Bus, so audio and effects can be attached without touching the mass code.

| Signal | Fired when | Placeholder hooked to it |
| --- | --- | --- |
| object\_hit | A counted hit lands on a loose object | Clatter sound |
| object\_fused | An object fuses to a mass | Fusion animation and sound |
| masses\_merged | Two masses combine | Merge effect |
| object\_eaten | A Zurd finishes eating an object, or one part of a combined object | Red blink and scream sound |
| objects\_broken\_off | The ship, or a growing object, breaks objects off a mass | Collision sound |
| objects\_combined | Two matching objects combine | Yellow flash and combine sound |
| object\_resized | An object grows from a combine or shrinks from a bite | Grow and shrink animation |
| cloud\_progress\_changed | A mass's count changes | Cloud blend update |
| cloud\_formed | A mass reaches the threshold | Gong sound; objects puff up (the white flash and cloud material are the mass's own); later, cloud puffs |
| object\_joined | A loose object joins a sculpture, fused or combined (4.11: counts misses) | None |
| sculpture\_target\_hit | An object (or the F10 cheat) hits a sculpture's target (4.11) | Yellow flash on the sculpture; the target pops (its own animation) |

## 7. Out of Scope

- Zurd behavior (separate doc).
- Ship launching and controls (separate doc).
- End-game state.

## 8. Open Items

- Add fog later if the cloud material and puffs are not enough.
