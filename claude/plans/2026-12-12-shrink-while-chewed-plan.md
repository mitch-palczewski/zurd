# Grown objects shrink while they're chewed, and several Zurds can share one

Branch `EK_Test_Rogue` (local only). Status: **built 2026-12-12** (answers at the end). While building: a Zurd already on a shrinking object keeps its place, and only the Zurds that came before it count against the room, so the last to come leaves first (otherwise every chewer would see it full and all leave at once).

## Goal

**Today:**
- A grown object (several copies of one launchable) loses one copy only at the **end** of each bite.
- Each bite takes as many times longer as the object has copies left (`big_bite_exponent` 1, plan
  2026-12-07-tough-big-objects).
- So a 5-copy object sits unchanged for 15 s (calm Zurd), then steps down to 4, then waits 12 s, and so on.
  Eating all of it takes 45 s.
- Only one Zurd may go after a loose object (the director's claims), so a big object never has more
  than one Zurd on it.

**Wanted (user, 2026-12-12):**
- The object shrinks while it's being chewed: one step for every 3 s a Zurd chews on it.
- Several Zurds may chew on one big object, so it shrinks faster the more Zurds are on it.

## Proposed rules

1. **One copy per normal bite.** A bite of a grown object takes the normal bite time:
   - 3 s calm;
   - 2.75–1.75 s angry, by wanted level;
   - 0.75 s for thrown or stolen food.

   Each bite takes one copy off, so the object visibly shrinks every bite. The toughness slow-down
   (`big_bite_exponent`) goes: a 5-copy object takes 5 bites (15 s calm), not 15 bites' worth (45 s).
   - Question 1 asks whether big objects should still take longer in total.
2. **Shared chewing.** A grown object takes up to one Zurd per copy it has left, at most `max_chewers`
   (3) at once:
   - each Zurd chews on its own and takes its own copy off at the end of its bite;
   - three Zurds on a 6-copy object take it down in about 2 bites' time (6 s calm), not 6 (18 s).
   - Single objects stay one Zurd each, as now.
   - The same goes for a grown object fused into a sculpture: per piece, as now.
3. **Where they bite.** Each Zurd holds its mouth where it first touched the object (as built in plan
   2026-12-12-zurd-feeding-large-objects). Zurds already keep apart (their bubbles), so they spread
   around the object.
   - When the object shrinks, each mouth point shrinks with it toward the object's middle (already how
     `get_hold_point` works), so they stay on its surface.
4. **The red pulse** stays on while any Zurd is biting it, and stops when the last one stops (`SculptureFx`
   already counts bites per object).
5. **When it runs out.** If two Zurds finish a bite on the last copy at the same moment, the first takes
   it and the other's bite ends with nothing.

## Files to touch

| File | Change |
|---|---|
| `scenes/characters/enemy/zurd.gd` | Drop `big_bite_exponent` and `get_toughness` (or keep it at 0; question 1). |
| `scenes/characters/enemy/zurd_director.gd` | Claims hold a list of Zurds per target: `claim` admits a Zurd while there's room (a grown object: up to `max_chewers` and its copies left; anything else: 1). `is_claimed_by_other` becomes "full". |
| `scenes/characters/enemy/zurd_mouth_component.gd` | A bite whose target has already lost its last copy (or is gone) ends quietly. |
| `scenes/sculpture/mass_manager.gd` | Only if needed: two bites on one object in the same frame each take one copy, and a bite with nothing left does nothing. |
| `CLAUDE.md` | The eating rules in the Enemy section. |

## Tests

- **Shrinks every bite:** a calm Zurd on a 3-copy object takes one copy off after about one normal
  bite, then another, so it is visibly smaller every 3 s.
- **Shared:** two Zurds on one 4-copy object both chew it (both biting at once), and it is gone in about
  half the time one Zurd takes.
- **Room by copies:** a 1-copy object takes one Zurd only; a 2-copy object at most two.
- **Last copy:** two bites ending together take only what's left; nothing breaks.
- **The red pulse** stays on until the last chewer stops.
- **Test changes:** `test_a_grown_object_is_tougher_to_chew` is replaced, as are the claim tests that
  assume one Zurd per loose object (`test_one_zurd_per_target` keeps its rule for single objects).

## Risks

- **Big objects get eaten much faster:** 3 Zurds on a 10-copy object take about 10 s calm, not 2 min 45 s.
  This undoes most of plan 2026-12-07-tough-big-objects, which made grown objects deliberately slow.
  Question 1 offers a middle way.
- **Crowding:** three Zurds around a small grown object may push each other off it. Their bubbles keep
  them apart; if it looks bad, `max_chewers` can drop to 2.

## Open questions

1. Should a big object still be tougher in total? Options:
   - **(a) No (proposed):** every bite takes 3 s, one copy each.
   - **(b) Middle way:** a bite still takes one copy, but bites of bigger objects take a little longer
     (e.g. `big_bite_exponent` 0.5, so a bite of a 4-copy object takes 6 s).
2. Should "every 3 s" be fixed at 3 s for every Zurd? Or follow the Zurd's bite speed as proposed, so angry
   Zurds at high levels chew faster (1.75 s at level 5) and thrown food goes faster still?
3. How many Zurds at most on one object: 3 (proposed), or more?
4. Should a smooth shrink between steps matter? Each copy coming off is a visible step. An option is to
   shrink smoothly during each bite, so it's always getting smaller. It's more work and the collision
   shape would change every frame, so the proposal is steps.
5. Should calm Zurds share too, or only angry ones?

## Answers (2026-12-12)

1. (b) the middle way: a bite still takes one copy, but bites of bigger objects take a little longer
   (`big_bite_exponent` 0.5: a bite of a 4-copy object takes 2 normal bites' time).
2. Bites follow the Zurd's bite speed, as now.
3. At most 3 Zurds on one object.
4. Shrink in steps, one copy per bite.
5. Calm and angry Zurds both share.
