# 99 Nights — Plan

Snapshot taken 2026-12-04 from Place1.rbxl (18 scripts, ~6,500 lines of Luau).

## The game

Survive 99 days in a forest with up to 5 friends. Day 180 s, night 90 s. By day you chop trees and loot scrap, feed it into
the camp grinder to make refined resources, craft upgrades and build walls. At night a main monster hunts you; a blind
Skeletal Wendigo may come for anyone making noise. Keep the campfire fuelled, keep fed, revive fallen friends. Each night
adds `1 + survivors rescued + beds` to the Day count.

## Done

- **Core loop:** day/night clock and lighting, Day gain formula, win at Day 99 (helicopter + keep playing/leave screen).
- **World:** seeded 2048-stud map streamed in 64-stud chunks; trees and scrap piles that stay gone; seeds that replant and
  grow into saplings.
- **Gathering:** Axe tool (3 tiers), tree chopping with client FX, bag tool with pickup/drop (LIFO), 3 bag tiers.
- **Camp:** campfire with fuel and gauge, grinder hopper → chute → intake bin → crafting bench, shared refined resource pool.
- **Crafting:** Axe / Bag / Armor tiers 2–3 and Beds (max 4).
- **Building:** grid placement, rotate, open/close gates, wood and metal pieces, piece health, enclosure detection, camp-only beds.
- **Enemies:** one main monster ("Moder": slash, charge, breaks walls), Skeletal Wendigo (noise from chopping, building,
  jumping, sprinting), cultists (killable, avoid firelight, drop Monster Material and Meat).
- **Survivors:** scattered NPCs, recruit with prompt, follow to camp, add Day gain.
- **Survival:** hunger with starvation, eating Meat, sprint (drains hunger faster, makes noise), armor damage reduction.
- **Death:** no auto-respawn; revive in place or carry body to camp; game over when everyone is down.
- **Meta:** lobby with parties → reserved-server teleport, return to lobby, DataStore best-Day stat.
- **UI:** themed dark-survival HUD (UiTheme), icons, mobile buttons, custom shift lock.

## Next

1. **Live test.** Published 2026-12-04 as "wah" (place 83038910816753). Lobby and game share this one place, so
   `Config.Party` place ids can stay 0 ("this place"). Test lobby → game → lobby teleports and the best-Day save in a
   live server (teleports don't work in Studio).
2. ~~**Back up the code.**~~ Done 2026-12-04: scripts are in `src/`, synced with Rojo, tracked in git. Still to do: add a
   GitHub remote for an off-machine backup.
3. **More main monsters.** `Config.Monsters` has only Moder, so the rotation every `MonsterRotationNights` does nothing yet.
4. **Replace placeholder art.** Monsters are block-with-head bodies; the campfire is a plain part. Models for monsters,
   cultists, survivors, campfire and stations.
5. **Metal resource.** Metal pieces cost Scrap directly ("no separate metal resource yet" in `Config.Build`).
6. **Balance pass to Day 99.** Check difficulty scaling over a full run: Day gain, monster damage vs wall health, hunger,
   cultist density, campfire fuel.
7. **Security & quality review.** Run a remote-validation and DataStore audit (e.g. the roblox-reviewer agent) before launch.
