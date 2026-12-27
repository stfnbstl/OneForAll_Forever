# OneForAll

All-in-one companion addon for **WoW Forever**: dungeons and raids, armory and gear planner, professions, talents, Library Books,
hunter pets, map landmarks and many quality of life options. No other addons required.

- **Download:** [CurseForge - OneForAll Forever](https://www.curseforge.com/wow/addons/oneforall-forever)
- **Bug reports and ideas:** [Discord](https://discord.gg/bQhjSpdA3S) (#bug-reports or #suggestions)
- **Support the addon:** [Ko-fi](https://ko-fi.com/smoergi)

This repository holds the source of each released version (folder `OneForAll/`). Licensed under GPL-3.0-or-later, see `LICENSE`
and `OneForAll/THIRD_PARTY_LICENSES.txt`.

## Testing Forever Leveling BiS

Enable both addons and restart the client. Open **Armory → Gear Planner** on the character you are playing.
Click the spec under the character name and choose **Forever Leveling BiS**. The info bar's spec menu offers the same choice.
It is saved per character. Choose **Active spec**, a spec, a custom profile or a Pawn scale to return to native scoring.

- The **FLB** label shows the main spec selected in Forever Leveling BiS. Configure its weapons, weights and comparison gear there.
  OneForAll uses the [public Lua API](https://github.com/thunder426/ForeverLevelingBiS-API) (v6 or later).
  If the API is missing or incompatible, OneForAll uses its own weights.
- Keep OneForAll's **Gear Value** enabled. You can turn off FLB's own tooltip. Hover a trinket or ring to see each eligible
  FLB spec's score and the point and percentage change against each equipped item. OneForAll compares the actual worn
  items even for specs configured to compare against bags or a set. Those lines are marked **worn**.
  A zero baseline has no percentage. Weapon swaps use FLB's point gain because both hands can change.
- The planner and `/ofa gv` continue to use FLB's main spec gain relative to the worn total. Items still loading or
  excluded by FLB receive no substitute recommendation.
- Change the main spec or weights in FLB and check the planner and bag arrows again. Reload and verify the selection persists.
  If both addons draw arrows, disable bag upgrades in FLB to see only OneForAll's marks.
- Alternate characters, OneForAll gear sets, additional OneForAll spec comparisons and enchant rankings use native scoring.
  The static BiS lists and Gear Score are unchanged.

Run `lua5.1 tests/gear_value.lua` from the repository root for the mocked provider and native regression tests.
