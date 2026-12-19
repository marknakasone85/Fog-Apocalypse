# Fog Apocalypse

![The Mother, in her cave](screenshots/mother.jpg)

The world is covered in nuclear fallout fog. You've got a bunker with **two windows and one door**, and things live
in the fog. Scavenge by day, hold the door by night, and piece together what really happened at Station 9. Then go
and end it. First-person survival horror for **one to four players** on the same Wi-Fi.

Made with [Godot](https://godotengine.org) 4.8. Every model, texture and sound is made by code: no asset packs, nothing
downloaded.

> Scary and bloody. **Settings > Blood and guts** turns the gore off.

<table>
<tr>
<td width="50%"><img src="screenshots/inside.jpg" width="100%" alt="Inside the bunker"><br><b>The bunker:</b> free guns, ammo and armour, a workbench, and food and water upstairs</td>
<td width="50%"><img src="screenshots/mask.jpg" width="100%" alt="A calm Stalker in the fog"><br><b>By day:</b> white eyes mean it's calm. Walk. Don't run</td>
</tr>
<tr>
<td><img src="screenshots/attack.jpg" width="100%" alt="Stalkers attacking at night"><br><b>By night:</b> they all hunt you</td>
<td><img src="screenshots/thermal.jpg" width="100%" alt="Thermal vision"><br><b>Thermal:</b> see them through the fog before they see you</td>
</tr>
<tr>
<td><img src="screenshots/fogin.jpg" width="100%" alt="The fog getting into the bunker"><br><b>Ten seconds:</b> leave the door open any longer and the fog gets in</td>
<td><img src="screenshots/trader.jpg" width="100%" alt="A trader at the window"><br><b>Somebody's knocking:</b> a lantern means a trader. No lantern? Don't open up</td>
</tr>
<tr>
<td><img src="screenshots/lights.jpg" width="100%" alt="Flare, lamp and motion sensor at night"><br><b>Lights, mines and motion sensors</b></td>
<td><img src="screenshots/lab.jpg" width="100%" alt="The hidden lab"><br><b>Station 9:</b> where it all comes from</td>
</tr>
</table>

## Play

- **Easiest:** download the zip for your computer (`FogApocalypse-mac.zip`, `FogApocalypse-windows.zip` or
  `FogApocalypse-linux.zip`) from the [Releases page](https://github.com/marknakasone85/Fog-Apocalypse/releases) and
  follow [INSTALL.md](INSTALL.md). Macs, PCs and Linux computers can play together.
- **From the code:** double-click **Play Fog Apocalypse.command**, or run `godot --path .` in the folder. Both need Godot 4.8.
- **Building the downloads:** `tools/build_all.sh`, then `tools/check_build.sh`.

**Together:** one person picks *Play together on the Wi-Fi > Open my bunker to friends*. The others pick *Play together*
and click that bunker in the list. Everybody needs the same version.

## Staying alive

- **The door:** open for more than 10 seconds and the fog gets in. Shut it and the air cleans itself. They can bash it
  down at night: stand by it and hold **E** to fix it.
- **The fog** hurts unless you're wearing a gas mask (**G**). One hangs by the door; two more are in the Old House. Hits crack
  the glass; wipe the blood and dust off with **Z**. On Hard the filters run out.
- **Monsters, by day:** white eyes mean calm. Run at one and its eyes go orange, then red. Shoot it and it attacks at once.
  Loud guns bring others over for a look; silencers, the crossbow and the knife don't.
- **Monsters, at night:** they all hunt you. They bash the door and claw at you through open windows.
- **Food and water:** search the abandoned buildings and store what you find upstairs.
- **Raiders** come to steal it, from day 2. Monsters and raiders fight each other too.
- **If somebody's killed,** even ripped apart, hold **E** by them with a medikit. Otherwise they're back at sunrise.
- **The radio** tells you once a day what's coming, and every third day there's a supply drop.
- **Army rounds** are rare, hit twice as hard (**B**), and are the money traders want.

## The workbench (made from scrap)

| | |
|---|---|
| **Traps** | Noise Maker, Scare Gun, Shock Plate, Land Mine, Motion Sensor, Lamp, Fire Bomb, Blast Charge |
| **Gun parts** | silencer, scope, big magazine, laser sight, heavy barrel, infrared sight |
| **Gear** | better night vision and thermal, the Flamethrower, flares, gas masks |

## Finding out what happened

Attacks leave **intel**: on dead raiders, on what's left of monsters you kill at night, and from living through the night.
Pin it on the board by the door. It tells you what they're afraid of, where they come from, and how to kill the thing
that's making them. Then get ready, and go there.

## Keys

| | | | |
|---|---|---|---|
| **W A S D** | walk | **E** | use (hold: fix the door, revive, pick a trap up) |
| **Shift** | run | **G** | gas mask on / off |
| **C** | crouch | **Z** | wipe the mask |
| **Space** | jump | **V** | night vision / thermal / off |
| **Mouse** | look, shoot, aim | **F** | torch (hold: wind it up) |
| **R** | reload | **N** | throw a flare |
| **B** | army rounds | **Q** | eat or drink from your pack |
| **X** | knife | **T** | use a medikit on yourself |
| **1 2** | guns | **3 to 9, 0** | traps and bombs |
| **Y** or middle click | mark a spot for friends | **Tab** | radio a friend |
| **H** | hide the keys | **Esc** | menu |

The game saves itself every morning.
