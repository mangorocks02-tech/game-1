# 99 Nights

Co-op (1–5 players) Roblox survival game. Players keep a campfire burning in a procedurally generated forest, gather and refine
resources, build defences, and survive nightly monsters. Each night adds "Days" (base + rescued survivors + beds); reaching
Day 99 calls a military helicopter rescue (play can continue).

## Where the code lives

Scripts live in `src/` and sync into Studio with **Rojo 7.7** (pinned in `rokit.toml`, mapping in `default.project.json`):
`src/server` → ServerScriptService, `src/shared` → ReplicatedStorage, `src/client` → StarterPlayerScripts.
Edit the files, not the scripts in Studio, then run `rojo serve` and connect the Rojo Studio plugin.
The map, the Axe tool (StarterPack) and other non-script objects live only in the published place
("wah", place 83038910816753); place files are gitignored. See `docs/PLAN.md`.

- `ReplicatedStorage.Config` — **all tuning and most design notes** (comment blocks explain each system). Read this first.
- `ReplicatedStorage.UiTheme` — shared HUD styling helpers; every HUD script builds UI through it.
- `ServerScriptService`:
  - `GameManager` — creates Remotes, day/night clock, Day gain, player setup, hunger, return to lobby
  - `WorldGen` — seeded chunk streaming (trees, scrap), seeds/saplings, camp, grinder → bench production line, bag items
  - `BuildServer` — grid building, enclosure (flood-fill) checks, beds
  - `MonsterManager` — nightly main monster (pathfinding, slash/charge, wall breaking) + Skeletal Wendigo (noise-driven)
  - `CultistManager` — killable roamers that avoid lit campfire, drop Monster Material / Meat
  - `SurvivorManager` — recruitable NPCs that follow players to camp
  - `DeathManager` — bodies, revive, carry-to-camp, game over
  - `SaveManager` — DataStore "best Day" per player (runs on lobby too)
  - `PartyServer` — lobby parties, teleport to reserved server
- `StarterPlayer.StarterPlayerScripts` — `ClientMain` (main HUD, inventory, build mode), `CampfireGauge`, `DeathClient`,
  `WinClient`, `PartyClient`, `TreeChopFX` (cosmetic only), `ShiftLockClient`.

## Conventions

- Scripts create their own instances/folders/remotes at runtime; the place file is nearly empty (Workspace has only Terrain).
- Lobby vs game: `Config.IsLobby` (true on non-reserved servers). Game scripts `return` early on the lobby and vice versa.
  `Config.Party.LobbyInStudio` switches Studio playtests to the lobby.
- Server-authoritative: clients fire Remotes in `ReplicatedStorage.Remotes`; the server validates and applies.
- Cross-script server signals use BindableEvents in ServerStorage (`Noise`, `SpawnItem`) and workspace attributes
  (`CampPosition`, `PhaseEndTime`, `CampfireFuel`, `MapSeed`).
- Put numbers in `Config`, not in scripts. Adding a bag item: follow the checklist in the `Config.Bag` comment.
