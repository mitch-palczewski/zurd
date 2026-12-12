# Dispatching Zurds grows the stamina meter

Branch `EK_Test_Rogue` (local only). Status: **built** (2026-12-12), straight from the user's request.

## Request

"Please add a counter to the Dev UI that indicates how many zurds have been dispatched. starting with 10 - once this is reached increase the capacity of the stamina bar by 10 as well. do this for every 10 zurds up to 50."

## What was built

- **Counting:** `ZurdDirector.zurds_dispatched` counts every Zurd dispatched in the world (`EventBus.zurd_dispatched`, a Zurd's last swat), whatever its role. A cloud's blast doesn't dispatch, so it doesn't count.
- **Rewards:** every `dispatch_reward_every` (10) dispatched, up to `dispatch_reward_until` (50), the ship's `LaunchStamina.max_stamina` grows by `dispatch_reward_stamina` (10). That's 100 at the start and 150 after 50. The rewards are kept for the rest of the world and lost when a new world loads.
- **The testing HUD** shows `dispatched  N/next   then stamina +10` under the stamina line (`get_next_dispatch_reward`), then `stamina rewards all won` after 50. The stamina line already shows the meter's maximum.

## Assumptions (my defaults; say if any is wrong)

1. Pursuit Zurds count as well as Grazers and Shadows.
2. A bigger meter only means more room: costs and the recovery rate stay the same, so an exhaustion lasts longer from full.
3. There's no in-game (non-testing) sign of a reward yet.

## Tests

`tests/scene/test_zurd_respawn.gd`: `test_every_ten_dispatched_grow_the_stamina_meter_up_to_fifty`.
