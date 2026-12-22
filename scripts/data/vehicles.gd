extends RefCounted
## Every number about the vehicles: five of them, found broken down around the valley, fixed up with scrap.

## speed (m/s), pull (m/s2), turn (how tightly), grip, half (half width, half length), tall, hp, fix (health per piece of
## scrap), thirst (fuel % per metre), tank (fuel % one can gives), ram (how hard it hits), rough (speed off the road),
## hold (how much fits in the back), noise (metres monsters hear it), closed (bullets and claws hit the metal, not you),
## air (you can breathe inside without a mask), seats: [kind, where, open]. Forward is -z.
const ALL := {
	"golf": {"name": "Golf Cart", "info": "Slow, small and electric: monsters don't hear it. Charges itself at the bunker.", "speed": 9.5, "pull": 4.5, "turn": 1.5, "grip": 7.0,
		"half": Vector2(0.65, 1.25), "tall": 1.8, "hp": 160.0, "fix": 25.0, "thirst": 0.035, "tank": 0.0, "ram": 0.45, "rough": 0.8, "hold": 14, "noise": 0.0, "engine": "turret", "pitch": 0.8,
		"seats": [["drive", Vector3(-0.28, 0.62, -0.1), true], ["ride", Vector3(0.28, 0.62, -0.1), true], ["ride", Vector3(-0.28, 0.62, 0.62), true], ["ride", Vector3(0.28, 0.62, 0.62), true]],
		"mount": Vector3(0.0, 1.86, 0.2), "gun_seat": 1, "wheel": 0.24, "fits": ["ram", "engine", "lights", "mount"]},
	"atv": {"name": "Quad Bike", "info": "Very quick, goes anywhere, and no protection at all.", "speed": 18.0, "pull": 9.0, "turn": 1.7, "grip": 8.0,
		"half": Vector2(0.6, 1.0), "tall": 1.2, "hp": 180.0, "fix": 25.0, "thirst": 0.034, "tank": 60.0, "ram": 0.55, "rough": 0.95, "hold": 8, "noise": 34.0, "engine": "jeep", "pitch": 1.35,
		"seats": [["drive", Vector3(0, 0.72, 0.05), true], ["ride", Vector3(0, 0.8, 0.55), true]],
		"mount": Vector3(0.0, 1.02, -0.62), "gun_seat": 0, "wheel": 0.3, "fits": ["ram", "engine", "lights", "mount", "tank"]},
	"car": {"name": "Old Car", "info": "Four seats, windows you can shoot out of, and room in the back.", "speed": 19.0, "pull": 6.5, "turn": 1.1, "grip": 7.5,
		"half": Vector2(0.88, 2.15), "tall": 1.5, "hp": 420.0, "fix": 16.0, "thirst": 0.042, "tank": 45.0, "ram": 1.0, "rough": 0.68, "hold": 26, "noise": 36.0, "engine": "jeep", "pitch": 1.0,
		"seats": [["drive", Vector3(-0.38, 0.5, 0.0), true], ["ride", Vector3(0.38, 0.5, 0.0), true], ["ride", Vector3(-0.38, 0.52, 0.85), true], ["ride", Vector3(0.38, 0.52, 0.85), true]],
		"mount": Vector3(0.0, 1.5, 0.75), "gun_seat": 2, "wheel": 0.33, "fits": ["ram", "plates", "engine", "lights", "tank", "seal", "mount"]},
	"humvee": {"name": "Humvee", "info": "Army steel with a heavy machine gun on the roof.", "speed": 17.5, "pull": 6.0, "turn": 1.0, "grip": 7.5,
		"half": Vector2(1.08, 2.4), "tall": 1.9, "hp": 800.0, "fix": 12.0, "thirst": 0.052, "tank": 40.0, "ram": 1.6, "rough": 0.9, "hold": 32, "noise": 40.0, "engine": "jeep", "pitch": 0.85, "closed": true,
		"seats": [["drive", Vector3(-0.45, 0.75, -0.1), false], ["gun", Vector3(0, 1.35, 0.35), true], ["ride", Vector3(0.45, 0.75, -0.1), false], ["ride", Vector3(0.45, 0.75, 0.6), false]],
		"mount": Vector3(0, 1.95, 0.3), "gun_seat": 1, "wheel": 0.45, "fits": ["ram", "plates", "engine", "lights", "tank", "seal", "nade"]},
	"truck": {"name": "The Ark", "info": "An eight-wheeled armoured truck. Slow to fix and thirsty, but nothing out there can stop it. Sealed: no mask needed inside.", "speed": 13.5, "pull": 4.2, "turn": 0.75, "grip": 7.0,
		"half": Vector2(1.45, 3.8), "tall": 2.3, "hp": 1900.0, "fix": 8.0, "thirst": 0.07, "tank": 30.0, "ram": 2.8, "rough": 0.85, "hold": 70, "noise": 48.0, "engine": "wheeled", "pitch": 0.9, "closed": true, "air": true,
		"seats": [["drive", Vector3(-0.6, 1.0, -1.8), false], ["gun", Vector3(0, 1.6, 0.45), true], ["ride", Vector3(0.6, 1.0, -1.0), false], ["ride", Vector3(0.6, 1.0, 1.4), false]],
		"mount": Vector3(0, 2.25, 0.4), "gun_seat": 1, "wheel": 0.6, "fits": ["ram", "plates", "engine", "lights", "tank", "nade"]},
}
const ORDER := ["golf", "atv", "car", "humvee", "truck"]

## Where each one is found: [which, where, which way it faces, health %, fuel %]
const FOUND := [["golf", Vector2(-149, 108), 0.4, 70.0, 80.0], ["atv", Vector2(27, -41), 2.2, 55.0, 45.0], ["car", Vector2(-38, -14), 1.7, 12.0, 30.0],
	["humvee", Vector2(160, -58), 0.2, 8.0, 35.0], ["truck", Vector2(160, -194), 3.0, 4.0, 25.0]]
const DRIVES_AT := 35.0           # health % it needs before the engine will start
const FIX_EVERY := 0.2            # seconds between pieces of scrap while you hold E


## Pieces of scrap it still takes before the engine starts.
static func scrap_to_run(kind: String, hp_pc: float) -> int:
	return maxi(0, ceili((DRIVES_AT - hp_pc) / float(ALL[kind]["fix"])))

## The guns on the vehicles.
const GUNS := {
	"mg50": {"name": ".50 Machine Gun", "rpm": 480.0, "dmg": 62.0, "spread": 0.7, "range": 140.0, "belt": 240, "sound": "hmg"},
	"nade": {"name": "Grenade Launcher", "rpm": 80.0, "dmg": 210.0, "spread": 0.8, "range": 90.0, "belt": 36, "sound": "gl", "wide": 3.6},
}

## Upgrades, fitted at the workbench while the vehicle is parked by the bunker.
const UPGRADES := {
	"ram": {"name": "Ram bars", "cost": 8, "info": "Hits twice as hard, and the bumps hurt it much less."},
	"plates": {"name": "Armour plates", "cost": 12, "info": "Welded steel: half again as tough."},
	"engine": {"name": "Tuned engine", "cost": 10, "info": "A quarter faster, and it pulls away quicker."},
	"lights": {"name": "Spotlights", "cost": 4, "info": "A bar of big lights. They cut a long way into the fog."},
	"tank": {"name": "Spare fuel tank", "cost": 6, "info": "Goes twice as far on the same fuel."},
	"seal": {"name": "Sealed cabin", "cost": 9, "info": "Windows taped and filtered: breathe without a mask, but nobody can shoot out."},
	"mount": {"name": "Gun mount", "cost": 14, "info": "A .50 machine gun. On the quad bike the driver fires it."},
	"nade": {"name": "Grenade launcher", "cost": 16, "info": "Swaps the machine gun for one that blows things up."},
}


static func stat(kind: String, ups: Array) -> Dictionary:
	var d: Dictionary = (ALL[kind] as Dictionary).duplicate()
	if "engine" in ups:
		d["speed"] *= 1.25
		d["pull"] *= 1.35
	if "plates" in ups:
		d["hp"] *= 1.5
	if "ram" in ups:
		d["ram"] *= 2.0
	if "tank" in ups:
		d["thirst"] *= 0.5
	if "seal" in ups:
		d["air"] = true
		d["closed"] = true
	d["gun"] = "nade" if "nade" in ups else ("mg50" if "mount" in ups or kind in ["humvee", "truck"] else "")
	return d


static func fresh() -> Dictionary:
	var out := {}
	for i in FOUND.size():
		var f: Array = FOUND[i]
		out[i + 1] = {"kind": f[0], "pos": Vector3(f[1].x, 0.0, f[1].y), "yaw": f[2], "hp": f[3], "fuel": f[4], "ammo": GUNS["mg50"]["belt"] if f[0] in ["humvee", "truck"] else 0,
			"ups": [], "seats": [], "cargo": {}, "lights": false}
		out[i + 1]["seats"].resize((ALL[f[0]]["seats"] as Array).size())
		out[i + 1]["seats"].fill(0)
	return out
