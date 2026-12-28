# Fog Apocalypse

[![Watch the trailer](screenshots/trailer.jpg)](https://youtu.be/AA-SP_2nUPI)

**[Watch the trailer](https://youtu.be/AA-SP_2nUPI)** (1 minute)

![The Mother, in her cave](screenshots/mother.jpg)

The world is covered in nuclear fallout fog. You've got a bunker with **two windows and one door**, and things live
in the fog. Scavenge by day (on foot, or in whatever you can get running), hold the door by night, and piece together what really happened at Station 9. Then go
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
<tr>
<td><img src="screenshots/drive.jpg" width="100%" alt="Driving an armed old car at a monster at dusk"><br><b>Wheels:</b> find them, fix them, arm them, run things over</td>
<td><img src="screenshots/vehicles.jpg" width="100%" alt="Golf cart, quad bike, old car, Humvee and the Ark"><br><b>Golf cart, quad bike, old car, Humvee, and the Ark</b></td>
</tr>
</table>

## Play

- **Easiest:** download the zip for your computer (`FogApocalypse-mac.zip`, `FogApocalypse-windows.zip` or
  `FogApocalypse-linux.zip`) from the [Releases page](https://github.com/marknakasone85/Fog-Apocalypse/releases) and
  follow [INSTALL.md](INSTALL.md). Macs, PCs and Linux computers can play together.
- **From the code:** double-click **Play Fog Apocalypse.command**, or run `godot --path .` in the folder. Both need Godot 4.8.
- **Building the downloads:** `tools/build_all.sh`, then `tools/check_build.sh`.

**Together:** one person picks *Play together on the Wi-Fi > Open my bunker to friends*. The others pick *Play
together* and click that bunker in the list: no code needed (a host can tick *Ask friends for a code*). Everybody needs
the same version. If your Wi-Fi drops, press **Join ...'s bunker again** on the main menu: you get your things back.
On a Mac, press **Allow** when it asks about your local network (see [INSTALL.md](INSTALL.md) if joining gets no answer).

## Staying alive

- **The door:** open for more than 10 seconds and the fog gets in. Shut it and the air cleans itself. They can bash it
  down at night: stand by it and hold **E** to fix it. One pair of hands keeps up with four or five of them, no more:
  somebody has to shoot. Nothing on wheels fits in the doorway.
- **The fog** hurts unless you're wearing a gas mask (**G**). One hangs by the door for each player; two more are in the Old House. Hits crack
  the glass; wipe the blood and dust off with **Z**. On Hard the filters run out.
- **Monsters, by day:** white eyes mean calm. Run at one and its eyes go orange, then red. Shoot it and it attacks at once.
  Loud guns bring others over for a look, and the third loud shot close to one makes it attack; silencers, the crossbow
  and the knife don't.
- **Monsters, at night:** they all hunt you. They bash the door and claw at you through open windows. You'll hear them
  coming. Shot dead they drop where they stood; a big gun, a blast or a bumper tears them apart.
- **Food and water:** search the abandoned buildings and store what you find upstairs. The far-off places have twice
  as much, and somebody's notes (intel) hidden in each.
- **Raiders** come to steal it, from day 2. Monsters and raiders fight each other too.
- **If somebody's killed,** even ripped apart, hold **E** by them with a medikit. Nobody coming? After 45 seconds you
  can crawl back to the bunker, without your pack. Otherwise you're back at sunrise.
- **Traders** carry a lantern and knock: press **E** at the window to trade army rounds. Somebody at the window with no
  lantern is a raider. Shoot first: press E and it's a trap.
- **The radio** tells you once a day what's coming, and every third day there's a supply drop.
- **Army rounds** are rare, hit twice as hard (**B**), and are the money traders want.

## Vehicles

Six kinds of monster: the Stalker, the Crawler and the Brute, and from day 2 the Pale One (it only moves in the dark, and
thermal can't see it), the Howler (it calls the others) and the Spitter (acid, from far off).
Beat it and the fog lifts for good: then you can keep going under a blue sky, explore the whole valley and rebuild it
(a garden, a well, the radio mast, homes for the families who come back, every shop and school on the map, the power, a
wall and gate), while the last monsters die off and the green comes back.

If a monster gets you, you see what it does to you (and which ones did it). Gore can be switched off in Settings.
Every kill gives experience and a bounty in army rounds: ten levels, each one hitting harder with more health.
A little map with a scanner sits in the corner of the screen: buildings, roads, friends, and every living thing
within 45 m (red is hunting you). A yellow diamond on the map, the compass and in the world shows where the thing
to do now is, and how far. The valley is big: 24 places, a loop of roads, and question marks on the map (**M**) until you've been there. Five vehicles
are out there. The golf cart and the quad bike still run; the others are broken down. **Hold E** next to one to fix it with scrap, pour in fuel from the Gas Station or from cans you
find, and drive.

| | Seats | |
|---|---|---|
| **Golf Cart** | 4 | Slow and silent: monsters don't hear it. Charges itself at the bunker |
| **Quad Bike** | 2 | Very quick, and no protection at all |
| **Old Car** | 4 | Shoot out of the windows, and there's room in the back |
| **Humvee** | 4 | Army steel with a machine gun on the roof |
| **The Ark** | 4 | An eight-wheeled armoured truck. Nothing out there can stop it |

Park one by the bunker and the workbench can fit ram bars, armour plates, a tuned engine, spotlights, a spare tank, a sealed
cabin (no mask needed), a gun mount or a grenade launcher. Put what you find in the back, and unload it all at home.

## The workbench (made from scrap)

| | |
|---|---|
| **Traps** | Noise Maker, Scare Gun, Shock Plate, Land Mine, Motion Sensor, Lamp, Fire Bomb, Blast Charge |
| **Gun parts** | silencer, scope, big magazine, laser sight, heavy barrel, infrared sight |
| **Gear** | better night vision and thermal, the Flamethrower, the Plasma Rifle (what it hits melts away), flares, gas masks |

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
| **M** | map | **Esc** | menu, and what every button does |
| **H** | show or hide the keys | | |

**Driving:** W A S D, **Space** handbrake, **F** headlights, **click** horn or gun, **C** change the view, **X** next free seat, **E** get out.

The game saves itself every morning.
