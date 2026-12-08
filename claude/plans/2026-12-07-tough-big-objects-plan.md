# Big combined objects are tougher to chew

Branch `eben/tinker` (local only). Status: **built** (2026-12-07, exponent 1; the test checks the eating speed the mouth is given rather than timing a bite).

## Goal

When players grow an object by combining copies of the same asset (Sculpture-Mass Design Doc §4.10),
Zurds chew it down too quickly. Monumentalizing an object should be worth it: the bigger it grows,
the longer the Zurds take to chew through it.

## Why it's fast today

The cause isn't the hitbox. It's that **every bite costs the same time, whatever the object's size.**
- **Bite time:** a bite takes the mouth's `eat_duration` divided by the eating speed:
  - Passive grazing: 3 s (`passive_eat_time`).
  - Hostile: 3 s, falling to 1.75 s at Threat 5 (`full_threat_bite_time`).
  - Caught food: 0.75 s (`catch_eat_speed` 4).
- **Parts:** a combined object of N parts needs N bites (`ObjectParts.remove_last`). Each bite takes
  off the newest part.
- **Size:** under the default size mode (`ADD_VOLUMES`), N parts are only ∛N times as big. 8 parts
  are twice as big, 27 are three times.

So an 8-part object goes in 8 × 3 = 24 s. One Zurd chews a given object at a time (`claim`).

The hitbox plays a smaller part. A big object fills the mouth easily, so the bite timer rarely resets.
That's a reason it *feels* quick, not the cause.

## The change

**A bite takes longer the more parts the object holds:** bite time × parts^`big_bite_exponent`.
- **The default** is 0.67, about the object's surface. Under `ADD_VOLUMES` a part-count^(2/3) grows
  exactly like the outside area of the object. A bigger object has more surface to chew through.
- **Single objects are unchanged:** one part gives ×1.
- **Each bite still takes one part,** so the object still shrinks a step per bite. Bites get quicker
  as it shrinks.

Total time for one Hostile Zurd at Threat 0 to eat a whole combined object:

| Parts | Size (× one part) | Now | Proposed (0.67) | If exponent 1 |
|---|---|---|---|---|
| 1 | 1 | 3 s | 3 s | 3 s |
| 4 | 1.6 | 12 s | 22 s | 30 s |
| 8 | 2 | 24 s | 63 s | 108 s |
| 16 | 2.5 | 48 s | 3 min 12 s | 6 min 48 s |
| 27 | 3 | 81 s | about 7½ min | about 19 min |

At Threat 5 Hostile bites are 0.58× as long. Passive grazing is the same as Threat 0.

## Changes

1. **`scenes/characters/enemy/zurd.gd`:**
   - **New export** (in the eating group): `big_bite_exponent` = 1.0 (question 5). 0 turns the change off.
   - **New** `get_toughness(target) -> float`:
     - It returns parts^`big_bite_exponent`.
     - For a fused target the parts come from `MassPiece.parts`. For a loose body they come from
       `ObjectParts.of(body)`, read only if the body already carries the meta, so it isn't given one
       just by being looked at.
     - Anything without parts counts as 1.
   - **Where it applies:** where the eating speed is set (`_physics_process`, before
     `mouth_component.set_target`), the speed is divided by the target's toughness. It applies to
     Passive grazing, Hostile bites and caught food alike (question 2).
2. **No change to** the mass manager's bites, `ObjectParts`, claims, the Zurds' growth per part, or
   `fed_calm` per part.
3. **Docs:**
   - Repo `CLAUDE.md`'s Zurd and mouth notes.
   - Private `.claude/zurd-spawning-and-dispatch.md` if it covers eating.
   - The plan-log copy and its index row.

## Tests

In `tests/scene/test_zurds.gd` (or the existing eating tests):
- **A tougher bite:** a Zurd biting a 4-part combined object takes longer per bite than one biting a
  single object of the same asset.
  - Measured as: no bite has landed by the single object's bite time, then one does by about 4^0.67
    times it.
- **Off switch:** with `big_bite_exponent` 0, both take the same time.
- **Each bite still takes one part:** the object steps down one part per bite.

These check rules, not tuning. The full suite must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit, build and launch.
4. Playtest: grow an object to 8+ parts and let a Zurd at it. It should chew visibly longer between
   each shrink, and take about a minute or more in total.

## Risks

- **A Zurd stuck chewing for a long time:** a 27-part bite alone takes about 27 s.
  - It sits there purple, which is also a long, easy target to swat. Probably fine, maybe even good.
  - If it feels dead, a cap per bite (question 3) fixes it.
- **Less calming:** Zurds calm by `fed_calm` per part eaten, so a slower meal calms them more slowly. A
  Hostile Zurd stays Hostile longer while chewing a monument.
- **Grazers clearing mess:** Grazers tidy loose objects. A big loose combined object will now linger
  longer. That's what's wanted.

## Answers (2026-12-07)

1. Players should be able to build one large object without the same harassment: committing to one
   grown object should make it harder for the Zurds to pull apart. (Read as: tougher than 0.67; see 5.)
2. All three bites.
3. No cap per bite.
4. Only objects grown from the same asset. Mixed sculptures stay harassed as they are.

## Follow-up questions

5. **Toughness:** proposed exponent **1** (by parts): an 8-part object takes about 2 minutes, a 16-part
   one about 7. That puts a grown object clearly ahead of a mixed sculpture of the same objects, which
   Zurds take apart one 3 s bite at a time. OK, or stronger still?
6. **Fewer visits too?** Answered: no. Making a big version of a single asset makes it harder for the
   Zurds to break down; they still go for it as before. Only the chewing changes.
