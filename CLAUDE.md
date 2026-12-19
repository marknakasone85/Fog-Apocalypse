# Fog Apocalypse: project guide

Co-op survival in a bunker in nuclear fog, first person, Godot **4.8**. Started 2026-12-19. The owner's ideas and what
was filled in around them: `DESIGN.md` (keep it up to date). Scary and gory (`Settings.gore` must always turn it
off), plain words on the screen, and the screen always says what to do now (`hud._advice`).

## Where things are
- `scripts/data/game_data.gd`: every number (guns, monsters, traps, places, loot, difficulty). Balance here.
- `scripts/game/game.gd`: the rules, run by the host: clock, door and fog, vitals, spawning, raids, traps, what each
  E press does (`_act`), saving, and the network.
- `bunker.gd` builds the bunker and moves the door; `world.gd` builds everything outside from a seed, plus light and
  fog (`show_time`); `kit.gd` = mesh + colliders + path-finding boxes in one; `props.gd` small things and traps.
- `foe.gd` (walking, network) > `monster.gd`, `raider.gd` (thinking). `monster_model.gd` looks and animation.
- `player.gd`: mine (camera, guns, what E points at) and the others (War Front soldiers via `people.gd`).
- `hud.gd`, `ui.gd`, `scripts/menu/menu.gd`; `shaders/screen.gdshader` = night vision, thermal, mask, hurt.
- `gore.gd`: blood, torn bodies, guts (cosmetic, every computer makes its own; driven by `vit.torn` and foe flags 16 / 32).
  Monsters too: `Monster.end` 16 = drops, 32 = torn apart (`gore.beast`), 0 = melts (plasma, or gore switched off).
- Monster voices are in `sounds_fog.gd` (shriek, wail, chitter, claw, roar, deathcry); `monster._voice()` says when.
  `tests/sound_dump.tscn -- --out=/folder --names=shriek,wail` writes them as .wav files.
- `cave.gd` (two height maps: roof and hill; mouth plug, curtain, lab, source), `egg.gd`, `mother.gd`, `finale.gd`,
  `scripts/data/story.gd` (every word of the story). `trader.gd`.
- `car.gd` (driving, seats, what you see), `car_models.gd`, `scripts/data/vehicles.gd` (every number). The driver's computer
  moves the vehicle (`mine()`) and sends it (`_c_drive`); the host does fuel, damage, running things over (`_under_wheels`),
  cargo and upgrades. State is `st["cars"][id]`, so it's synced and saved by itself. Riders: `player.riding`, `seat`.
- Guns: `GD.GUNS` + what's fitted (`st.mods`) = `game.gun_stats(g)`; always use that, never `GD.GUNS` for numbers.
- Copied from Goat War Front (the owner's other game; don't change that one from here): `autoload/sfx.gd`,
  `scripts/audio/*` (ours: `sounds_fog.gd`), `scripts/battle/models_mats.gd`, `models_soldier.gd`, the idea of `net.gd`.

## The network
The host decides everything. The world is never sent: both sides build it from `cfg.seed`, so building must not depend
on anything else (`rng` in world.gd only; never change the order on one side). Change `NET_VERSION` when messages change.
Check everything a friend sends. **Nothing a player feels waits for a lost message to be sent again** (that froze
things for seconds on bad Wi-Fi):
- Friends send `_c_move` (20/s), `_c_drive`, and their button presses numbered in `_c_acts`, again and again until the
  host's `_s_acts` confirms them (`game.do()` does this; each runs once, in order).
- The host sends `_s_moves` (15/s); `_s_state` (everything, once, when a friend arrives or says `_c_hello`); then
  `_s_delta` 6/s: each change three times, plus everything else in turn (`_changes`, under 1000 bytes: one packet).
  A new key in `st`, `st.cars[id]` or `vit[id]` is synced by itself; never rely on a key being removed.
- `tell()` > `_ev` for things that must arrive (messages, the ending); sounds and flashes go by `_fx` and may be lost.
- Scenes change only with `Net.go_to()` (after the messages, before the free), and every `@rpc` in game.gd starts with
  `if not is_inside_tree(): return`: a message for a game that's just been left crashed the built app in Goat War.
  Never connect a timer or tween to a lambda that holds a node (bind values, or use the node's own tween).
- People are remembered by `Profile.player_id()` (`_pids`, `_gone`, the save's packs): a friend who drops out and joins
  again gets everything back. Joining needs `Net.join_code` (4 digits, new for each hosted game; tests on `--port` use 0000).

## Things that went wrong once
- The path map is 49 squares. Regions and the map must NOT use async iterations (`_bake`): they sometimes never arrive.
- World size is `GD.HALF` / `GD.EDGE`; roads `GD.ROADS` (also drawn by `ground.gdshader`, at most 12). Anything built far away
  goes through `world._far()` so it isn't drawn through the fog (the ending turns that off).
- Path-finding needs gaps of 1.5 m (agent radius 0.5): narrower stairs, doors or furniture gaps cut raiders off.
- A new trimesh in the path map can shift its voxel grid: keep `cell_height` at 0.1 or the stairs turn into a wall.
- Anything taller than 2.1 m gets a low body for walking and an Area3D "Hit" for bullets (else it sticks in doors).
- Time limits use game time (`_time`), not the computer's clock: tests run faster than real time.
- The fog is volumetric; the rooms are cleared with a negative FogVolume in bunker.gd. Trees cast no shadows (the
  biggest saving). Big screens are drawn at 1080 lines and scaled up (`Settings.apply_picture`).

## Testing
- `tests/run.sh` plays the game by script and checks every rule, all at once, about a minute; `tests/run.sh night traps`
  for some. `tests/together.sh`: two copies playing together. `tests/together.sh ride`: driving with a friend.
  `tests/party.sh`: four, and the host quits. **`tests/wifi.sh`: everything that has gone wrong over Wi-Fi (restart with
  a busy friend, rejoin, bad Wi-Fi through `tests/badwifi.py`, wrong code); it must say ALL GOOD. Add a case for every
  new Wi-Fi bug.** `--test=review`: prints FACT lines about suspected holes in the rules. `--test=hard
  --difficulty=hard`: filters, and how long the Mother takes. Add a check when you add a rule.
- `tests/shots.sh <folder> [names]`: pictures, in a window that doesn't take the keyboard or mouse. `--test=perf` (with
  `--shots=/tmp`): what each effect costs. `--test=balance --day=N --difficulty=hard`: how long the door holds alone.
  `--test=soak --speed=6 --day=3`: three days fast.
- Flags (after `--`): `--solo --host --join=ip --port= --hour= --day= --speed= --difficulty= --seed= --no-foes --mute
  --probe --exit-after=S`. Always use `--profile=test_x` so the real save and settings aren't touched.
- `tests/shots.sh <folder> "" shots2` (gore, cave, ending) `shots3` (gear, trader), `shots4` (vehicles, places, map)
  and `shots5` (dead monsters, plasma). `POS=3200,2200 tests/shots.sh ...` opens the window off the screen.
- Other games may be running on this computer: keep window tests short, and never stop what you didn't start.

## Releases
`GD.GAME_VERSION` and the versions in `export_presets.cfg` go up together. `tools/build_all.sh` makes the Mac, Windows and
Linux zips in `builds/` (not committed), `tools/check_build.sh` plays each one. A release `vX.Y.Z` carries all three zips.
The repo is public: no private details (addresses, network names, emails, saves). Commits use the GitHub noreply address.
