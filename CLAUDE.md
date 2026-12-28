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
- The little map with the scanner (top right): `hud._draw_scan` on its own clipped Control `hud.scan`; what it shows
  is `hud.scanned()` (within `GD.SCAN_RANGE`, or moving near a motion sensor), worked out on every computer.
- The yellow marker: `hud._advice()` may return a 4th part, a Vector3 (where to go); `hud.goal()` turns a spot in the
  bunker into its door when you're outside, and `_goal` is drawn on both maps, the compass and in the world
  (`_draw_goal`). New advice about a place should carry its place (`_spot(kind)`, `_place(id)`).
- Experience: `game.reward(what, name, by)` on the host (`GD.XP`, `GD.BOUNTY`), kept in `vit[id]["xp"]`;
  `game.level_of(id)`, `max_hp(id)`, `level_dmg(id)`. Never use `GD.HP` as somebody's most health. A hit that is
  nobody's in particular (fire, a blast) is dealt with `_shared` set.
- Six monsters on three bodies (`GD.FRAME`): the look is `Model.build(kind)`, the pose is foe flag 2 (a pale one
  frozen in light, a howler calling). `game.lit(at)` is every light that stops a pale one; `game.howled()`,
  `game.danger(..., "acid")` + `_ev "spit"`. A new kind needs: `GD.MONSTERS`, `FRAME`, `XP`, `Foe.KINDS` (add at
  the END: the index goes over the network), `monster._pitch`, `gore.beast` size, and a line in `GD.MET`.
- Tests that jump the clock backwards (23:00 to 12:00) get a morning: wait a moment before putting monsters down.
- `scripts/menu/licences.gd` (0.9.1): our licence and Godot's, straight from the engine, for Settings > Credits and licences
  (`menu.show_licences`) and for GODOT_COPYRIGHT.txt in the Windows and Linux zips (`scripts/dev/write_licences.gd`, `tools/build_all.sh`).
  Godot's licence asks for this: don't take it out. `tests/run.sh credits` presses its way there.
- `hud.gd`, `ui.gd`, `scripts/menu/menu.gd`; `shaders/screen.gdshader` = night vision, thermal, mask, hurt.
- `gore.gd`: blood, torn bodies, guts (cosmetic, every computer makes its own; driven by `vit.torn` and foe flags 16 / 32).
  Monsters too: `Monster.end` 16 = drops, 32 = torn apart (`gore.beast`), 0 = melts (plasma, or gore switched off).
- Killed by a monster (0.9.0): the host's `_die(id, why, foe)` writes `vit[id]["by"]` = {n, kind, uid, pack, scene}
  (`_killers`; `n` counts deaths so each computer shows each once) and `_feast` puts the killer and up to
  `GD.DEATH.most` others into `Monster.FEED`. Every computer then plays `death.gd` from `game._show_bodies`: it moves
  the body in step with `monster_model._kill(k)` (same clock: `game.death_of(uid).t`), tears it at `GD.DEATH.rip`
  (`player.tear_at`), and has the dead player's camera (`death.view`). `hud._draw_killers` + `_killers_picture`
  (a SubViewport with the real models) say what did it. `_scene_t` holds back "the fog wins". `tests/run.sh death`.
- Monster voices are in `sounds_fog.gd` (shriek, wail, chitter, claw, roar, deathcry); `monster._voice()` says when.
  `tests/sound_dump.tscn -- --out=/folder --names=shriek,wail` writes them as .wav files.
- After the fog (0.8.0): `st.after` (set by `game.go_on()`, the host's button on the end screen; `_ev "after"`),
  `st.after_day`, `st.built` (project -> scrap put in), `st.rebuilt`. `GD.projects()` is the list (`GD.REBUILD`
  plus an "open_<place>" for every place in `GD.REOPEN`); `game.green()` and `mended()` drive `world.set_life()`
  (grass, leaves, road paint, `grime`); `game.built(id)`,
  `cant_build(id)`, `_build()` (act "build"), `share()` (how many of the usual monsters are left: use it wherever
  monsters are counted). A game can also start there: the menu's "After the fog" button sends `cfg.after` (`st.head`, `GD.HEAD_START`), and a won game is saved with
  `st.won` and goes on when it's opened (`go_on()` in `_ready`). `rebuild.gd` shows it all on every computer from `st.built` (signs, buildings, lamps,
  settlers: for show only). Anything solid built by the bunker goes to `world.add_to_paths(kit)`: the host bakes the
  middle path square again. `world.cycle` = days and nights under the clear sky. A rule that mentions the fog, masks
  or intel needs an `st.after` branch (`hud._after()` is the whole advice list for it).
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
- A friend's main menu offers "Join ...'s bunker again" (`Net.rejoin`, `Profile.data.rejoin`); a host's join code
  (if they ask for one) stays the same for six hours (`host_code`) so that still works when the host starts again.
- Finding and joining (0.5.3, from Goat War Front's two-Mac sessions): the host shouts "here's a game" twice a second
  on `DISCOVERY_PORT` AND answers questions sent straight to it on `QUERY_PORT` (`_answer`); a friend on the Play
  together page asks every address of its home network every 2 s (`_scan_targets`), so games are found when the
  router eats broadcasts. A game that is heard for 6 s but never answers shows `Net.cant_reach()` under its button
  (`direct`, `warned`): this computer can't send to it (Local Network switch, VPN, guest Wi-Fi) or the host's
  firewall. Joining makes a NEW connection every 4 s for 24 s (`_try_again`). `NET_VERSION` also changes when what a
  friend must do to join changes (fog-7: no code; fog-8: experience and levels; fog-9: new monsters; fog-10: after the fog; fog-11: death scenes, a new monster mode).
- **A button that names an action must do it, and a test must press that button** (Goat War 2.1.5: the green JOIN
  button only opened a page, and every test called the function behind it). `--find` presses the list's own button.
- `tell()` > `_ev` for things that must arrive (messages, the ending); sounds and flashes go by `_fx` and may be lost.
- Scenes change only with `Net.go_to()` (after the messages, before the free), and every `@rpc` in game.gd starts with
  `if not is_inside_tree(): return`: a message for a game that's just been left crashed the built app in Goat War.
  Never connect a timer or tween to a lambda that holds a node (bind values, or use the node's own tween).
- People are remembered by `Profile.player_id()` (`_pids`, `_gone`, the save's packs): a friend who drops out and joins
  again gets everything back. Joining needs no code (the owner's call, as in Goat War Front); a host who ticks "Ask
  friends for a code" (`Profile.data.ask_code`, `--code=` in tests) sets `Net.join_code` and friends get a box.

## Things that went wrong once
- **Two Macs couldn't join each other (0.5.0, and Goat War Front).** Every Godot game is the same program file with
  the same Mach-O UUID, macOS keeps its Local Network permission by that UUID, and with several such games installed
  it never asked and kept the game off the Wi-Fi: the host showed in the list and joining never got an answer.
  `tools/build_mac.sh` now gives the app its own UUID (`tools/own_uuid.py`) and signs it again; the game notices the
  block (`Net._shout`, `lan_blocked`) and says what to switch on. **Tests on one Mac cannot see this** (started from a
  shell they borrow its permission, and they talk to themselves): `tools/check_lan.sh` starts the built app the way a
  double-click does. A real answer needs two computers.
  Apple (TN3179) says it tracks a program by its code signature and cannot do that properly for ad-hoc signing, and
  macOS 26.3 can keep an allowed app blocked: the lasting fix is a Developer ID (the owner's call). Programs started
  from Terminal are let through, which is the fallback in INSTALL.md.
  Goat War Front (same symptom, 21 December, two Macs): the HOSTING Mac was allowed and got no packet on the game
  port (`nettop -p <pid> -L 2 -x -n` shows it), so look at the JOINING Mac first. They connected after the game was
  quit and reopened on the host, Local Network was toggled on the joining Mac, with Tailscale off: which step did it
  isn't known. A Mac is allowed when /Library/Preferences/com.apple.networkextension.plist has MulticastPreferenceSet
  true and DenyMulticast false for it (`tools/check_lan.sh` prints that).
- Test copies must not show up in a real game's list or ask it questions (the family plays on this Mac): a test on
  `--port` neither shouts nor looks; finding is tested on `--disc-port=N` (N and N + 1). Several picture windows at
  once don't all draw: take menu pictures one at a time.
- The log said "75% arrived" on a perfect link: a timer set back to 0.05 s fires every 4th frame at 60 frames a
  second (15 a second, not 20). Timers that set a rate add the interval (`_move_t`), and the link report measures
  each player over the time they've been there.
- ENet "throttles": after late answers it throws away quick messages for seconds (a friend who had just joined saw
  nothing for 2.6 s). `Net._patience` switches it off; `tests/stall_friend.gd` counts the first 5 seconds.
- The connection log (`Net.note`, `user://connection.log`, Play together > Show the connection log) is the first place
  to look after a bad session; godot.log is overwritten by test runs. Compile checks need `--profile=test_x` too.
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
  a busy friend, rejoin, bad Wi-Fi through `tests/badwifi.py`, found on the list and joined with its own button,
  found by asking alone (`--no-bcast`), heard but not reachable (`--no-ask`), a host that opens late, codes); it must say ALL GOOD. Add a case for every
  new Wi-Fi bug.** `--test=review`: prints FACT lines about suspected holes in the rules. `--test=hard
  --difficulty=hard`: filters, and how long the Mother takes. Add a check when you add a rule.
- `tests/shots.sh <folder> [names]`: pictures, in a window that doesn't take the keyboard or mouse. `--test=perf` (with
  `--shots=/tmp`): what each effect costs. `--test=balance --day=N --difficulty=hard`: how long the door holds alone.
  `--test=soak --speed=6 --day=3`: three days fast.
- Flags (after `--`): `--solo --host --join=ip --port= --hour= --day= --speed= --difficulty= --seed= --no-foes --mute
  --probe --exit-after=S`. Always use `--profile=test_x` so the real save and settings aren't touched.
- `tests/shots.sh <folder> "" shots2` (gore, cave, ending) `shots3` (gear, trader), `shots4` (vehicles, places, map),
  `shots5` (dead monsters, plasma), `shots6` (after the fog) and `shots7` (death scenes). `tests/run.sh after` also opens the game it saved
  (`afterload`); `skip` and `won`/`wonload` start from the main menu's own buttons (`--press="Text,Text"`); `--test=soak --after` is three fast days after the fog with everything built. `POS=3200,2200 tests/shots.sh ...` opens the window off the screen.
- Other games may be running on this computer: keep window tests short, and never stop what you didn't start.

## Releases
`GD.GAME_VERSION` and the versions in `export_presets.cfg` go up together. `tools/build_all.sh` makes the Mac, Windows and
Linux zips in `builds/` (not committed), `tools/check_build.sh` plays each one. A release `vX.Y.Z` carries all three zips.
The repo is public: no private details (addresses, network names, emails, saves). Commits use the GitHub noreply address.
