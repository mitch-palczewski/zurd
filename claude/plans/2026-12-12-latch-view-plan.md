# Latched Zurds: one over the view, the rest at its edges; only dodges and dashes free the ship

Branch `EK_Test_Rogue` (local only). Status: **built** (2026-12-12). Also: after letting go, a Zurd stays passed-through for `unlatch_pass_time` (0.75 s), so the ship darting off doesn't ram the Zurd it just shook off.

## Answers (2026-12-12)

1. **Opaque, covering 60%** of the view's height (`latch_cover` 0.6).
2. **The cap goes up to 5** (`max_ship_attackers`): one in the middle and four at the edges (left,
   right, top, bottom).
3. **(a) Swats pass through** latched Zurds.
4. **The default:** calming doesn't free the ship.
5. **Yes, a cloud blast clears them.**
6. **Launches pass through** latched Zurds. Dodging and dashing are the only way to get free (apart
   from a cloud blast).
7. **It faces the camera.**

## Addendum (2026-12-12, built)

The user asked for two changes after playing it:

1. **The swat straight ahead frees the middle.** `ship_swat_ahead` (A / E) knocks the Zurd in the middle of the view off the ship. It takes a swat, as a dodge shake-off does (`Zurd.swat_off_ship`, called by `SwatEmitter` once the volley is paid for, picking `Zurd.get_middle_latched`). Mouse swats and the edge Zurds are unchanged: swats still pass through those.
2. **No launching while latched.** While any Zurd is latched on, the launch button does nothing and costs nothing (`LaunchStation`, `Zurd.count_latched`). There is no feedback yet.

3. **Spots are kept** (asked later the same day): each latched Zurd keeps the spot it latched into until it lets go. When the middle one is swatted (or shaken) off, the edge Zurds stay at their edges and the middle stays clear until the next Zurd latches on, which takes the lowest free spot (`ZurdDirector` keeps a slot per Zurd in place of an order). The swat ahead only ever hits the Zurd in the middle spot. Tests: `test_later_zurds_sit_at_the_edges_and_keep_their_spots` (was `..._and_move_up`) and more checks in the swat-ahead test.

4. **Spots vary** (asked later the same day): each latch rolls `Zurd.latch_jitter` as it latches on and keeps it while it holds on. The middle Zurd sits up to `latch_middle_shift` (0.15 of half the view's height) off centre. An edge Zurd slides along its edge up to `latch_edge_slide` (0.4) and peeks in more or less by up to `latch_edge_peek` (0.2). Test: `test_each_latch_sits_a_little_differently`; the placement tests zero the roll.

5. **Shake-offs and more spots** (asked later the same day): a latched Zurd takes 1–3 dodges (`shake_off_dodges`). Each new latcher picks, within that range, a count the fewest other latched Zurds have left (`_roll_dodges_to_shake`), so they tend to come off one dodge at a time. There are now eight spots around the middle: left, right, the top corners, top, bottom, the bottom corners. `max_ship_attackers` goes from 5 to 9 to fill them. Tests: `test_latched_zurds_tend_to_need_different_dodge_counts`, `test_latched_zurds_have_spots_on_every_edge_and_corner`; the 2–3 test is now `..._one_to_three_...`.

6. **Random spots and longer dodges** (asked later the same day): the middle still goes to the first Zurd when it's free, but a later Zurd takes a random free spot of the eight around it (`ZurdDirector.on_latched`, `Zurd.LATCH_EDGE_SPOTS`), not the next one in order. Dodges go 40% further: `dodge_distance` 45 to 63 m, `vertical_dodge_distance` 25 to 35 m. Test: `test_later_zurds_sit_at_random_edge_spots_and_keep_them`.

Tests (`tests/scene/test_zurd_attacks.gd`):
- `test_the_swat_ahead_knocks_the_middle_zurd_off_with_a_swat`
- `test_no_launching_while_a_zurd_is_latched_on`
- The old `test_only_dodges_dashes_and_a_cloud_blast_free_the_ship` is renamed `test_a_latched_zurd_holds_on_through_swats_rams_launches_and_calm`.

## Goal

1. **The view:**
   - The first Zurd to latch onto the ship sits in the middle of the camera's view and blocks much of
     what the players can see.
   - Every Zurd that latches on after it sits at the edges of the view.
2. **Getting free:** dodging (2–3 dodges, then the Zurd takes a swat) and dashing (all at once) become
   the only ways to get rid of latched Zurds.

## Today

- **Where it rides:** a latched Zurd rides wherever it reached the ship (`_latch_offset`, up to
  `latch_distance` 15 m away).
- **How it leaves:** it lets go by itself after `latch_time` (8 s). A swat knocks it off, stunned. It
  also lets go if it calms down.
- **How many:** at most `max_ship_attackers` (3) attack the ship at once, latching and charging
  together.

## How it would work (defaults, open below)

1. **Places in view:** the director keeps the latched Zurds in latch order. The first takes the
   **middle** spot; the others take **edge** spots in turn: left, right, then top, bottom.
2. **The middle spot:**
   - It sits `latch_front_distance` ahead of the camera, sized so its head covers about
     `latch_cover` (55%) of the view's height.
   - It faces the camera.
   - It fills over `latch_settle_time` (0.4 s) as it slides in.
3. **The edge spots:** each sits so about half its head shows at that edge of the view, at the same
   distance.
4. **Moving up:** when the middle Zurd is shaken off, the next in line slides to the middle.
5. **The ship's own hits:** a latched Zurd is never rammed by the ship. Today, flying into a Zurd counts
   as a swat, and one held in front of the ship would be "rammed" every frame.
6. **Only dodges and dashes free the ship:**
   - Latched Zurds no longer let go after `latch_time`.
   - A swat no longer knocks one off. See question 3 for what it does instead.
   - They stay on while they calm down. See question 4.
   - Dodges and dashes work as now: each latched Zurd counts every dodge since it latched on, so a
     dodge counts for all of them at once.
7. **Stamina:** latched Zurds still strain the meter and bump the ship. Their strain already stops
   while the ship is exhausted (`LaunchStamina.add_strain`). So an exhausted ship's meter always drains
   back to 0, and dodging and dashing come back: there is always a way out.

## Tests

In `tests/scene/test_zurd_attacks.gd`:
- **The first Zurd:**
  - It's in the middle of the camera's view, close, and covers about `latch_cover` of it.
  - It stays there as the ship flies and turns.
- **Later Zurds:** the second and third sit at the view's edges, partly on screen.
- **Moving up:** shaking off the middle one moves the next to the middle.
- **Not freed by time or swats:**
  - A latched Zurd is still on after `latch_time` and more.
  - A swat doesn't free it.
- **Only dodges and dashes free it:** dodges (2–3) and a dash still free it.
- **No ramming:** flying forward with one latched in front doesn't ram it.

Existing tests that check letting go after `latch_time`, or a swat knocking one off, change to match.
The full suite must pass.

## Docs

- Update CLAUDE.md: Ship attacks.
- Copy this plan to the plan log.

## Open questions

1. **How much it blocks:**
   - Should the middle Zurd cover about half the view (my default, 55% of its height)?
   - Or nearly all of it, so the players fly almost blind?
   - Should it be see-through at all (my default: no, fully solid)?
2. **Edge order:** left, right, then top and bottom (my default)? `max_ship_attackers` is 3, so
   usually just left and right. Should the cap stay at 3?
3. **Swats on a latched Zurd:**
   - (a) Swats pass through latched Zurds and hit nothing (my default).
   - (b) A swat still damages it (stun, count toward dispatch) but doesn't free the ship.
   - (c) Something else.
   - This matters most for the swat straight ahead (A), which would hit the middle one every time.
4. **Calming down:**
   - A latched Zurd that calms down (the Threat drains, or a cloud's calm) stays on until dodged off (my
     default).
   - Or should calming still let it go?
5. **Cloud blast:** a new cloud blasts away every Zurd near the ship. Should it still throw off latched
   Zurds (my default: yes, the blast is the big payoff)? Or do only dodges and dashes count, even then?
6. **Launching:** objects launch from the middle of the ship, straight ahead, into the middle Zurd. A
   launched object hitting a Zurd is food: it catches and eats it, calming it a little.
   - (a) Launches feed the middle Zurd (my default): you can still calm it, but you can't build while
     blinded.
   - (b) Launches pass through latched Zurds.
7. **Facing:** should the middle Zurd face the camera, staring in (my default)? Or face away, showing
   the back of its head?
