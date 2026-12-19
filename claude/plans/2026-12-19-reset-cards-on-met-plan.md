# Reset every card when one is met (plan)

Mitch, 2026-12-19: "When any card get completed all cards should reset." This changes a decided rule
in the Objectives Design Doc §3 ("A met card is replaced at once by a new card of the same tier").
Built on the objective cards (`claude/plans/archive/2026-12-17-objective-cards-plan.md`).

## Goal

When a sculpture meets any card and becomes a cloud, the board deals a whole new forecast: a new easy,
medium and hard card, not only a new card for the tier that was met. The cloud still pays every card
it met, as now.

## How it works

- `ObjectiveBoard._on_cloud_formed`: if any card the cloud met is still on the board, deal all three
  tiers again (`_deal`), instead of only the met tiers. Points are paid as now.
- **No repeats** (q2): a tier's new card is never like its old one. `ObjectiveCard.is_like(other)`:
  the same kind and the same models (in any order), group and shape, whatever the counts.
  `ObjectiveDeck.deal_unlike(tier, easy_count, old)` deals again (up to `REDEALS`, 20 tries) until
  the card is unlike the old one. The easy card is always a count, so it's dealt again with its count
  only (q3).
- **Two clouds in one frame:** the second cloud's cards were already swept away by the first cloud's
  reset. It still pays its cards (as a cloud pays a replaced card today), but doesn't reset the board
  a second time, so the board doesn't change twice in one frame.
- **A new card already met** by another sculpture still makes that sculpture a cloud (as today),
  which resets the board again. That chain is rare: the new easy card asks for the round's next,
  bigger cloud size.
- **Ring hits** stay on the sculptures (`SculptureMass.shape_hits`), as today, so if the new hard card
  is a ring card the hits count toward it.
- **The cockpit:** the met card(s) flash and drop away as now (`ForecastCard.play_met`); the cards
  that weren't met wait out the flash and drop with it, without the flash and keeping their
  percentage, and all three rise with their new cards (q1). A card already dropping isn't started again (the second of two clouds in a
  frame).
- `easy_only` (tests): only the easy card is dealt again, as now.

## Files to touch

| File | Change |
|---|---|
| `scenes/world/objective_board.gd` | reset all three tiers on a met card |
| `scripts/objectives/objective_card.gd`, `objective_deck.gd` | `is_like`; `deal_unlike` |
| `scenes/characters/player/interior/ship_interior.gd`, `forecast_card.gd` | every card drops and rises; only the met one flashes (q1) |
| `tests/unit/test_objective_cards.gd` | `is_like`; `deal_unlike` never repeats a medium or hard card |
| `tests/scene/test_objectives.gd` | the met-card test: every tier is dealt again, none like its old card; a cloud whose cards were already swept away pays but doesn't reset |
| `tests/scene/test_ship_interior.gd` | the met-card test: the other cards drop and rise too, without the flash |
| Docs | Objectives Design Doc §3, CLAUDE.md (Objective cards), `tests/README.md` |

## Steps

1. Board, cockpit, tests and docs, in one step; the full suite passes; one commit with your go-ahead.

## Risks

- **Progress lost:** a sculpture built toward the medium or hard card loses that goal when any other
  card is met first. That is what was asked; it makes the race between cards sharper. Judge it in
  playtests.
- **The same card again:** ruled out (q2), except when the deck has nothing else of that tier to
  deal (a catalog of one model).

## Verification

- The test suite passes (`RESULT: PASS`), with the changed tests.
- In the game: meet the easy card and see all three cards change; the met one flashes.

## Questions

All answered 2026-12-19 (1: yes; 2: no repeats; 3: fine) and built into the sections above.

1. **The cockpit:** should the cards that weren't met drop away and rise with new ones like the met
   card (without its flash), or just change in place?
2. **Repeats:** may a new deal repeat a card that was just on the board (same model, group or
   shape), or should each tier's new card always differ from its old one?
3. **Easy card:** the easy card is always "N items" at the round's cloud size, so its reset only
   changes its count. Is that fine, or did you mean only medium and hard to reset?
