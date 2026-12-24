extends RefCounted
## Every number in Fog Apocalypse: guns, monsters, traps, places, difficulty. Change the game's balance here.

const GAME_VERSION := "0.9.0"
const NET_VERSION := "fog-11"
const MAX_PLAYERS := 4
const TEAM_COLORS := [Color(0.25, 0.5, 0.95), Color(0.95, 0.55, 0.15), Color(0.35, 0.8, 0.35), Color(0.8, 0.35, 0.85)]

# ---------------------------------------------------------------- time (seconds of real time)
const DAY_LEN := 420.0            # sunrise (06:00) to sunset (20:00)
const NIGHT_LEN := 210.0          # sunset to sunrise
const START_HOUR := 8.0
const DAWN := 6.0
const DUSK := 20.0

# ---------------------------------------------------------------- the bunker and the fog
const DOOR_LIMIT := 10.0          # the door can stay open this long before the fog gets in
const FOG_FILL := 8.0             # seconds for the bunker to fill up once it has
const FOG_CLEAR := 20.0           # seconds for the air cleaner to clear it
const FOG_HURTS := 0.2            # how much fog in the bunker before it hurts
const FOG_DAMAGE := 4.0           # health a second without a mask
const DOOR_HP := 100.0
const DOOR_FIX := 2.6             # door health a second while somebody holds E: one pair of hands keeps up with about
                                  # four monsters; more than that and somebody has to thin them out
const HALF := 262.0               # half the width of the world
const EDGE := 246.0               # the fog is too thick beyond this

# ---------------------------------------------------------------- people
const HP := 100.0

# ---------------------------------------------------------------- experience and levels
## What a kill is worth. The one who kills it gets all of it, everybody else alive gets half; a trap, fire or a blast
## is half for everybody. Each level makes your guns and knife hit harder and gives you more health.
const XP := {"crawler": 15, "stalker": 25, "brute": 90, "shade": 45, "howler": 35, "spitter": 35, "raider": 40, "egg": 5, "fake": 40, "mother": 400, "build": 60}
const BOUNTY := {"crawler": 1, "stalker": 1, "brute": 4, "shade": 2, "howler": 2, "spitter": 2}       # army rounds for the one who killed it
const LEVEL_MAX := 10
const LEVEL_DMG := 0.05
const LEVEL_HP := 6.0


## The experience you need to be level n: 100, 300, 600, 1000 ... 4500 for level 10.
static func level_xp(n: int) -> int:
	return 50 * n * (n - 1)


static func level(xp: int) -> int:
	var n := 1
	while n < LEVEL_MAX and xp >= level_xp(n + 1):
		n += 1
	return n
const ARMOR := 100.0
const ARMOR_TAKES := 0.6          # how much of a hit the armour takes
const FOOD_DRAIN := 100.0 / 560.0
const WATER_DRAIN := 100.0 / 430.0
const STARVE := 0.9               # health a second with no food or no water
const FOOD_GIVES := 40.0
const WATER_GIVES := 40.0
const MEDIKIT_HEAL := 65.0
const REVIVE_HP := 50.0
const REVIVE_TIME := 2.5
const WALK := 3.5
const SPRINT := 6.0
const CROUCH := 1.7
const PACK := {"food": 5, "water": 5, "scrap": 30, "medikit": 3, "lure": 3, "turret": 2, "shock": 4, "charge": 3, "fire": 5, "intel": 9, "mine": 4, "sensor": 3, "lamp": 4, "flare": 8, "filter": 3, "mil": 300, "fuel": 3}

## Guns. "model" is the War Front weapon model, rpm, mag, reserve, dmg, spread (deg), range, kick, sound.
const GUNS := {
	"rifle": {"name": "Assault Rifle", "model": "rifle", "rpm": 620.0, "mag": 30, "reserve": 180, "dmg": 27.0, "spread": 0.7, "range": 120.0, "kick": 0.9, "reload": 1.9, "auto": true, "zoom": 1.5, "sound": "rifle", "pellets": 1},
	"smg": {"name": "Submachine Gun", "model": "smg", "rpm": 850.0, "mag": 35, "reserve": 245, "dmg": 18.0, "spread": 1.4, "range": 70.0, "kick": 0.55, "reload": 1.5, "auto": true, "zoom": 1.3, "sound": "smg", "pellets": 1},
	"shotgun": {"name": "Shotgun", "model": "shotgun", "rpm": 75.0, "mag": 7, "reserve": 49, "dmg": 15.0, "spread": 3.6, "range": 32.0, "kick": 3.2, "reload": 2.4, "auto": false, "zoom": 1.2, "sound": "shotgun", "pellets": 9},
	"sniper": {"name": "Sniper Rifle", "model": "sniper", "rpm": 45.0, "mag": 5, "reserve": 40, "dmg": 130.0, "spread": 0.15, "range": 200.0, "kick": 3.6, "reload": 2.6, "auto": false, "zoom": 4.0, "sound": "sniper", "pellets": 1},
	"lmg": {"name": "Machine Gun", "model": "lmg", "rpm": 700.0, "mag": 100, "reserve": 300, "dmg": 26.0, "spread": 1.8, "range": 110.0, "kick": 1.0, "reload": 4.0, "auto": true, "zoom": 1.3, "sound": "mg", "pellets": 1},
	"pistol": {"name": "Pistol", "model": "pistol", "rpm": 380.0, "mag": 15, "reserve": 120, "dmg": 24.0, "spread": 0.8, "range": 60.0, "kick": 0.9, "reload": 1.2, "auto": false, "zoom": 1.3, "sound": "pistol", "pellets": 1},
	"revolver": {"name": "Revolver", "model": "revolver", "rpm": 130.0, "mag": 6, "reserve": 48, "dmg": 78.0, "spread": 0.6, "range": 80.0, "kick": 3.2, "reload": 2.6, "auto": false, "zoom": 1.4, "sound": "revolver", "pellets": 1},
	"crossbow": {"name": "Crossbow", "model": "crossbow", "rpm": 60.0, "mag": 1, "reserve": 24, "dmg": 120.0, "spread": 0.3, "range": 90.0, "kick": 0.8, "reload": 1.7, "auto": false, "zoom": 1.8, "sound": "bow", "pellets": 1, "quiet": true},
	"flamer": {"name": "Flamethrower", "model": "flamer", "rpm": 600.0, "mag": 120, "reserve": 240, "dmg": 9.0, "spread": 4.0, "range": 9.5, "kick": 0.05, "reload": 3.2, "auto": true, "zoom": 1.0, "sound": "", "pellets": 1, "quiet": true},
	"plasma": {"name": "Plasma Rifle", "model": "plasma", "rpm": 170.0, "mag": 10, "reserve": 50, "dmg": 115.0, "spread": 0.25, "range": 110.0, "kick": 1.3, "reload": 3.1, "auto": false, "zoom": 1.6, "sound": "plasma", "pellets": 1},
}
const GUN_ORDER := ["rifle", "smg", "shotgun", "sniper", "lmg", "pistol", "revolver", "crossbow", "flamer", "plasma"]
const BUILT := {"flamer": "Flamethrower", "plasma": "Plasma Rifle"}        # guns you make at the workbench first
const ANNOY := 18.0               # a loud shot this close to a calm monster and its eyes go orange; keep on and it attacks
const CRAWL := 45.0               # seconds down (with friends in the game) before you can crawl back to the bunker
const FAR := 105.0                # places further than this from the bunker have twice the loot, and a piece of intel
const LOUD := 34.0                # calm monsters this close come to see what the shooting is about (not if it's quiet)
const KNIFE := {"dmg": 60.0, "sneak": 420.0, "reach": 2.6}

## What you can fit to the guns at the workbench (once fitted, every copy of that gun on the wall has it).
const MODS := {
	"silencer": {"name": "Silencer", "cost": 7, "fits": ["rifle", "smg", "pistol", "sniper"], "info": "Monsters don't hear you. The rest of the pack stays calm."},
	"scope": {"name": "Scope", "cost": 5, "fits": ["rifle", "smg", "lmg", "crossbow", "revolver"], "info": "Zooms in 2.6 times."},
	"mag": {"name": "Big magazine", "cost": 5, "fits": ["rifle", "smg", "shotgun", "lmg", "pistol"], "info": "60% more bullets before you reload."},
	"laser": {"name": "Laser sight", "cost": 4, "fits": ["rifle", "smg", "shotgun", "lmg", "pistol", "revolver", "crossbow"], "info": "Shoots straighter from the hip. You see the red dot."},
	"barrel": {"name": "Heavy barrel", "cost": 8, "fits": ["rifle", "smg", "sniper", "lmg", "pistol", "revolver"], "info": "A quarter more damage."},
	"infrared": {"name": "Infrared sight", "cost": 10, "fits": ["rifle", "sniper", "lmg", "crossbow"], "info": "Aim, and warm bodies glow through the fog. Works anywhere."},
}
const MOD_ORDER := ["silencer", "scope", "mag", "laser", "barrel", "infrared"]
const PLASMA_COST := 30            # scrap, and intel step 2: it's built from Station 9's own drawings
const FLAMER_COST := 14
## Army rounds: rare, hit twice as hard, and everybody takes them as money.
const MIL_DMG := 2.0

## What a trader has: [what you get, how many, price in army rounds]; and what they'll buy.
const BUY := [["medikit", 1, 20], ["food", 1, 4], ["water", 1, 4], ["scrap", 10, 12], ["intel", 1, 30], ["fire", 1, 7], ["mine", 1, 10], ["sensor", 1, 9], ["flare", 4, 5], ["filter", 1, 5], ["fuel", 1, 8]]
const SELL := [["food", 1, 2], ["water", 1, 2], ["scrap", 5, 3], ["medikit", 1, 8]]
const FAKE_TRADER := 0.25         # from day 4: this often, the person at the door isn't a trader

const FILTER_LIFE := 300.0        # seconds of clean air in a filter (Hard only)
const BATTERY := 200.0            # seconds of torch
const FLARE_TIME := 45.0
const SENSOR_RANGE := 20.0
const SCAN_RANGE := 45.0             # the map on the screen: from you to its edge, and how far its scanner picks living things up
const MINE_DMG := 520.0
const MINE_R := 4.0
const RAIDER_GUN := {"dmg": 7.0, "range": 30.0}
## The people models (War Front's soldiers): which weapons each one can be seen holding.
const PERSON := {
	"assault": {"weapons": ["rifle", "smg", "sniper", "lmg"]},
	"scout": {"weapons": ["rifle", "smg"]},
	"engineer": {"weapons": ["rifle", "smg"]},
	"heavy": {"weapons": ["lmg", "smg"]},
}

# ---------------------------------------------------------------- monsters
## walk / run (m/s), hit (damage), every (s between hits), reach (m), door (damage to the door per hit),
## brave: how much scaring (trap hits) it takes before it runs away.
const MONSTERS := {
	"stalker": {"name": "Stalker", "hp": 170.0, "walk": 1.1, "run": 4.7, "hit": 24.0, "every": 1.25, "reach": 2.1, "door": 0.55, "brave": 30.0, "radius": 0.42, "height": 2.5},
	"crawler": {"name": "Crawler", "hp": 75.0, "walk": 1.5, "run": 5.6, "hit": 12.0, "every": 0.85, "reach": 1.7, "door": 0.3, "brave": 14.0, "radius": 0.45, "height": 1.0},
	"brute": {"name": "Brute", "hp": 650.0, "walk": 0.9, "run": 3.3, "hit": 45.0, "every": 1.9, "reach": 2.7, "door": 2.4, "brave": 90.0, "radius": 0.75, "height": 3.1},
	# The pale one: only at night. It doesn't show on thermal or on the scanner, makes no noise, and only moves in the dark:
	# a torch, a lamp, a flare or headlights on it and it stops dead.
	"shade": {"name": "Pale One", "hp": 140.0, "walk": 1.3, "run": 5.3, "hit": 30.0, "every": 1.1, "reach": 2.1, "door": 0.5, "brave": 9999.0, "radius": 0.4, "height": 2.8},
	# The howler: keeps its distance and calls the others. Kill it first.
	"howler": {"name": "Howler", "hp": 110.0, "walk": 1.2, "run": 5.0, "hit": 12.0, "every": 1.2, "reach": 1.9, "door": 0.3, "brave": 22.0, "radius": 0.42, "height": 2.2},
	# The spitter: stands off and spits acid where you are (a green ring: step out of it). It smears your mask.
	"spitter": {"name": "Spitter", "hp": 130.0, "walk": 1.0, "run": 4.0, "hit": 10.0, "every": 1.3, "reach": 1.8, "door": 0.35, "brave": 24.0, "radius": 0.6, "height": 1.5},
}
const MONSTER_ORDER := ["stalker", "crawler", "brute", "shade", "howler", "spitter"]
## Which body each one is built on (how it walks, how it comes apart).
const FRAME := {"stalker": "stalker", "crawler": "crawler", "brute": "brute", "shade": "stalker", "howler": "stalker", "spitter": "crawler"}
const TORCH_REACH := 26.0         # how far a torch stops a pale one
const TORCH_CONE := 0.9           # (cos of 26 degrees: a little wider than the beam looks)
const LAMP_REACH := 9.0           # a lamp or a flare
const HOWL_EVERY := 22.0
const HOWL_HEARD := 60.0          # monsters this near come running
const SPIT := {"every": 3.4, "near": 5.0, "far": 24.0, "wide": 1.7, "time": 0.9, "dmg": 15.0}
const MET := {"shade": ["A PALE ONE.", "It only moves in the dark, and thermal can't see it. Keep your torch on it."],
	"howler": ["A HOWLER.", "It calls the others. Kill it first."], "spitter": ["A SPITTER.", "It spits acid from far off. Step out of the green ring."]}
# Killed by a monster: it takes its time over you (death.gd, monster_model._kill), and the ones near join in.
# len: how long it stays on you; rip: when you come apart; card: when the screen says what killed you;
# near: how close the others must be to count as having helped; most: how many of them join in.
const DEATH := {"len": 5.8, "rip": 3.3, "card": 4.5, "near": 6.5, "most": 3, "recent": 10.0}
const DEATH_CUT := {"stalker": 2.55, "crawler": 1.8, "brute": 0.75}     # until then you see it through your own eyes
const FEED_AT := {"stalker": 1.0, "crawler": 0.8, "brute": 1.4}        # how far from you it stands (by body: FRAME)
const KILLED := {"stalker": "Don't let it reach you: back away and keep shooting.", "crawler": "They're quick and they come in numbers. Don't let them get round you.",
	"brute": "Too strong up close. Run, and use traps, fire or a vehicle.", "shade": "It only moves in the dark. Keep a light on it.",
	"howler": "It calls the others. Kill it first.", "spitter": "Step out of the green ring when it spits.",
	"mother": "Keep moving, and keep your distance.", "raider": "They shoot back. Get behind something."}
const RUN_NOTICE := 15.0          # run at a calm monster from closer than this and it gets angry
const SHOT_NOTICE := 4.0          # a bullet passing this close makes it angry
const WARN_TIME := 1.6            # orange eyes before red

# ---------------------------------------------------------------- intel, the cave and the Mother
## Pieces of intel on the board for each step (easy needs 2/3 of them, hard 4/3).
const INTEL := [3, 6, 9]
const INTEL_SAYS := [
	["THEY'RE AFRAID OF FIRE", "Now you can make Fire Bombs at the workbench."],
	["THEY ALL COME FROM ONE CAVE", "It's marked on your compass, to the north-west. The way in is grown shut: make a Blast Charge to open it."],
	["THE MOTHER HAS A HEART", "She opens up when she screams. Shoot it then: it hurts her three times as much."],
]
const CHARGE_FUSE := 6.0
const CHARGE_DMG := 1100.0
const CHARGE_R := 6.5
const FIRE_TIME := 8.0
const FIRE_R := 2.8
const FIRE_DPS := 26.0
const MOTHER := {"name": "The Mother", "hp": 8200.0, "slam": 29.0, "slam_r": 2.4, "spit": 12.0}
const EGG_HP := 70.0

const RAIDER := {"hp": 110.0, "walk": 2.6, "run": 4.4, "radius": 0.35, "height": 1.8, "door": 1.3}

# ---------------------------------------------------------------- traps and the workbench
const TRAPS := {
	"lure": {"name": "Noise Maker", "cost": 3, "hp": 160.0, "info": "Screams for 45 seconds. Every monster near it runs to it and leaves you alone."},
	"turret": {"name": "Scare Gun", "cost": 7, "hp": 260.0, "info": "Shoots angry monsters and raiders by itself, and scares the monsters off."},
	"shock": {"name": "Shock Plate", "cost": 4, "hp": 100.0, "info": "Put it on the floor by the door. Zaps whatever steps on it."},
	"charge": {"name": "Blast Charge", "cost": 8, "hp": 50.0, "needs": 2, "info": "Put it down and RUN: it goes off in 6 seconds. It opens the cave, and hurts the Mother badly."},
	"mine": {"name": "Land Mine", "cost": 5, "hp": 40.0, "info": "Blows up whatever comes hunting you or your loot. Calm ones and friends are safe to step on it."},
	"sensor": {"name": "Motion Sensor", "cost": 4, "hp": 40.0, "info": "Beeps when something moves within 20 m and shows you where, through walls and fog."},
	"lamp": {"name": "Lamp", "cost": 2, "hp": 60.0, "info": "A bright light to put anywhere. It never runs out."},
	"fire": {"name": "Fire Bomb", "cost": 3, "hp": 1.0, "needs": 1, "info": "Throw it. Monsters run from fire, and it burns their eggs."},
}
const TRAP_ORDER := ["lure", "turret", "shock", "charge", "fire", "mine", "sensor", "lamp"]        # keys 3 to 9, and 0
const LURE_TIME := 45.0
const LURE_RANGE := 75.0
const TURRET_RANGE := 24.0
const TURRET_AMMO := 240
const TURRET_DMG := 7.0
const SHOCK_DMG := 45.0
const SHOCK_REST := 6.0

## Night vision and thermal levels: price to reach it, how far each one sees (m), works outside?
const VISION := [
	{},
	{"name": "Level 1: window scopes", "cost": 0, "night": 30.0, "thermal": 40.0, "outside": false, "info": "Night vision and thermal, inside the bunker."},
	{"name": "Level 2: long range scopes", "cost": 10, "night": 55.0, "thermal": 85.0, "outside": false, "info": "See twice as far through the fog."},
	{"name": "Level 3: goggles", "cost": 18, "night": 60.0, "thermal": 95.0, "outside": true, "info": "Wear night vision and thermal outside too."},
]
const MASK_COST := 5

# ---------------------------------------------------------------- places (all face a side of the world: 0 +z, 1 +x, 2 -z, 3 -x)
const PLACES := [
	{"id": "oldhouse", "name": "Old House", "kind": "house", "pos": Vector2(-20, 34), "size": Vector2(10, 8), "face": 2, "col": Color(0.52, 0.47, 0.38), "tex": "siding"},
	{"id": "shop", "name": "Corner Shop", "kind": "shop", "pos": Vector2(27, 35), "size": Vector2(12, 9), "face": 2, "col": Color(0.5, 0.3, 0.24), "tex": "brick"},
	{"id": "gas", "name": "Gas Station", "kind": "gas", "pos": Vector2(64, 36), "size": Vector2(10, 7), "face": 2, "col": Color(0.6, 0.6, 0.56), "tex": "concrete"},
	{"id": "clinic", "name": "Clinic", "kind": "clinic", "pos": Vector2(-62, 36), "size": Vector2(14, 10), "face": 2, "col": Color(0.62, 0.64, 0.62), "tex": "concrete"},
	{"id": "garage", "name": "Garage", "kind": "garage", "pos": Vector2(-50, -22), "size": Vector2(12, 10), "face": 1, "col": Color(0.4, 0.42, 0.44), "tex": "metal"},
	{"id": "farm", "name": "Farmhouse", "kind": "house", "pos": Vector2(16, -50), "size": Vector2(11, 9), "face": 0, "col": Color(0.56, 0.54, 0.48), "tex": "siding"},
	{"id": "barn", "name": "Barn", "kind": "barn", "pos": Vector2(46, -62), "size": Vector2(13, 16), "face": 3, "col": Color(0.42, 0.16, 0.12), "tex": "planks"},
	{"id": "school", "name": "School", "kind": "school", "pos": Vector2(-26, -76), "size": Vector2(22, 12), "face": 0, "col": Color(0.5, 0.34, 0.26), "tex": "brick"},
	{"id": "police", "name": "Police Station", "kind": "police", "pos": Vector2(74, -18), "size": Vector2(13, 11), "face": 3, "col": Color(0.42, 0.45, 0.5), "tex": "brick"},
	{"id": "market", "name": "Supermarket", "kind": "market", "pos": Vector2(6, 84), "size": Vector2(22, 14), "face": 2, "col": Color(0.6, 0.57, 0.5), "tex": "concrete"},
	{"id": "redhouse", "name": "Red House", "kind": "house", "pos": Vector2(-72, 82), "size": Vector2(10, 9), "face": 1, "col": Color(0.5, 0.2, 0.16), "tex": "siding"},
	{"id": "cabin", "name": "Cabin", "kind": "house", "pos": Vector2(80, 84), "size": Vector2(8, 7), "face": 3, "col": Color(0.36, 0.26, 0.18), "tex": "planks"},
	# further out: you'll want wheels
	{"id": "golf", "name": "Golf Club", "kind": "shop", "pos": Vector2(-136, 118), "size": Vector2(14, 10), "face": 3, "col": Color(0.58, 0.58, 0.52), "tex": "siding"},
	{"id": "checkpoint", "name": "Army Checkpoint", "kind": "police", "pos": Vector2(171, -70), "size": Vector2(13, 11), "face": 3, "col": Color(0.36, 0.38, 0.28), "tex": "concrete"},
	{"id": "depot", "name": "Army Depot", "kind": "garage", "pos": Vector2(172, -206), "size": Vector2(16, 13), "face": 3, "col": Color(0.34, 0.37, 0.28), "tex": "metal"},
	{"id": "motel", "name": "Motel", "kind": "school", "pos": Vector2(60, 187), "size": Vector2(22, 12), "face": 2, "col": Color(0.6, 0.45, 0.36), "tex": "siding"},
	{"id": "church", "name": "Church", "kind": "barn", "pos": Vector2(-58, 190), "size": Vector2(13, 18), "face": 2, "col": Color(0.6, 0.6, 0.56), "tex": "siding"},
	{"id": "junkyard", "name": "Junkyard", "kind": "garage", "pos": Vector2(202, 96), "size": Vector2(13, 11), "face": 3, "col": Color(0.42, 0.33, 0.24), "tex": "metal"},
	{"id": "hospital", "name": "Hospital", "kind": "clinic", "pos": Vector2(-186, -64), "size": Vector2(20, 14), "face": 3, "col": Color(0.62, 0.63, 0.6), "tex": "concrete"},
	{"id": "station", "name": "Train Station", "kind": "market", "pos": Vector2(62, -206), "size": Vector2(24, 14), "face": 0, "col": Color(0.46, 0.32, 0.25), "tex": "brick"},
	{"id": "mast", "name": "Radio Mast", "kind": "police", "pos": Vector2(-118, -214), "size": Vector2(12, 10), "face": 0, "col": Color(0.5, 0.5, 0.47), "tex": "concrete"},
	{"id": "ranch", "name": "Ranch", "kind": "house", "pos": Vector2(92, 150), "size": Vector2(12, 9), "face": 0, "col": Color(0.5, 0.36, 0.24), "tex": "planks"},
	{"id": "bigbarn", "name": "Cattle Barn", "kind": "barn", "pos": Vector2(124, 144), "size": Vector2(14, 18), "face": 0, "col": Color(0.44, 0.2, 0.14), "tex": "planks"},
	{"id": "warehouse", "name": "Warehouse", "kind": "market", "pos": Vector2(-236, 52), "size": Vector2(22, 16), "face": 2, "col": Color(0.4, 0.43, 0.46), "tex": "metal"},
]

## The roads, as [from, to].
const ROADS := [
	[Vector2(-262, 19), Vector2(262, 19)], [Vector2(150, 19), Vector2(150, -170)], [Vector2(150, -170), Vector2(152, -240)], [Vector2(150, -170), Vector2(-20, -190)],
	[Vector2(-20, -190), Vector2(-205, -186)], [Vector2(-205, -186), Vector2(-218, 19)], [Vector2(-160, 19), Vector2(-160, 168)], [Vector2(-160, 168), Vector2(180, 168)],
	[Vector2(180, 168), Vector2(180, 19)],
]

## What's in the cupboards: for each container kind, [item, chance, least, most].
const LOOT := {
	"fridge": [["food", 0.9, 1, 3], ["water", 0.8, 1, 2]],
	"cupboard": [["food", 0.75, 1, 2], ["water", 0.45, 1, 1], ["scrap", 0.3, 1, 2]],
	"shelf": [["food", 0.8, 1, 2], ["water", 0.7, 1, 2]],
	"crate": [["flare", 0.3, 1, 3], ["scrap", 1.0, 3, 6], ["food", 0.25, 1, 2], ["water", 0.25, 1, 2]],
	"toolbox": [["fuel", 0.35, 1, 1], ["scrap", 1.0, 4, 7], ["flare", 0.25, 1, 2]],
	"medbox": [["medikit", 1.0, 1, 1], ["water", 0.4, 1, 1]],
	"locker": [["mil", 0.6, 4, 12], ["filter", 0.5, 1, 1], ["scrap", 0.8, 2, 4], ["mask", 0.35, 1, 1], ["medikit", 0.3, 1, 1]],
	"trunk": [["fuel", 0.5, 1, 1], ["mil", 0.25, 2, 6], ["scrap", 0.9, 2, 5], ["water", 0.4, 1, 2], ["food", 0.3, 1, 1]],
}
const CONTAINER_NAMES := {"fridge": "fridge", "cupboard": "cupboard", "shelf": "shelf", "crate": "crate", "toolbox": "toolbox", "medbox": "first-aid box", "locker": "locker", "trunk": "car boot"}
const RESTOCK := 0.3              # each morning, this share of the empty ones has something in again

# ---------------------------------------------------------------- after the fog: rebuilding
## What can be built once the fog has lifted. "do" is how the screen puts it; "cost" is scrap; "at" is where you stand to build it (hold E);
## "place" = a building from PLACES (the spot is worked out from its door: see site()); "needs" = another one first.
const REBUILD := [
	{"id": "garden", "do": "Plant a garden", "name": "Garden", "cost": 8, "at": Vector3(9.5, 0, 4.4), "gives": "2 food on the shelf every morning"},
	{"id": "well", "do": "Dig a well", "name": "Well", "cost": 8, "at": Vector3(-9.5, 0, 2.6), "gives": "2 water on the shelf every morning"},
	{"id": "radio", "do": "Get the Radio Mast working", "name": "Radio Mast", "cost": 12, "at": Vector3(-108.0, 0, -210.6), "gives": "survivors hear it and come; a trader every day"},
	{"id": "home_oldhouse", "do": "Mend the Old House", "name": "Old House", "cost": 8, "place": "oldhouse", "needs": "radio", "gives": "a family moves in, and brings you scrap every morning"},
	{"id": "home_farm", "do": "Mend the Farmhouse", "name": "Farmhouse", "cost": 8, "place": "farm", "needs": "radio", "gives": "a family moves in, and brings you scrap every morning"},
	{"id": "home_redhouse", "do": "Mend the Red House", "name": "Red House", "cost": 8, "place": "redhouse", "needs": "radio", "gives": "a family moves in, and brings you scrap every morning"},
	{"id": "home_cabin", "do": "Mend the Cabin", "name": "Cabin", "cost": 8, "place": "cabin", "needs": "radio", "gives": "a family moves in, and brings you scrap every morning"},
	{"id": "wall", "do": "Build a wall and gate", "name": "Wall and Gate", "cost": 24, "at": Vector3(4.4, 0, 16.2), "gives": "the only way in is the gate"},
	{"id": "power", "do": "Get the power back on", "name": "Power", "cost": 12, "at": Vector3(31.0, 0, 12.6), "gives": "street lamps all along the roads at night"},
]
## Every other place on the map can be opened again once the mast is working: [what you get (said on the screen),
## what turns up in the bunker every morning]. "pump", "law" and "watch" are rules of their own (see game.gd).
const REOPEN := {
	"shop": ["1 food every morning", {"food": 1}], "gas": ["the pumps never run dry", {}], "clinic": ["a medikit every morning", {"medikits": 1}],
	"garage": ["2 scrap every morning", {"scrap": 2}], "barn": ["2 food every morning", {"food": 2}], "school": ["the children are back at school", {}],
	"police": ["law in the valley: no more raids", {}], "market": ["2 food and 1 water every morning", {"food": 2, "water": 1}],
	"golf": ["somewhere to go on a Sunday", {}], "checkpoint": ["the road in is watched: no more false traders", {}], "depot": ["3 scrap every morning", {"scrap": 3}],
	"motel": ["room for everybody who's still coming", {}], "church": ["a place to remember the ones who didn't make it", {}], "junkyard": ["4 scrap every morning", {"scrap": 4}],
	"hospital": ["a medikit every morning", {"medikits": 1}], "station": ["the line to the next valley is open", {}],
}
const YARD := Rect2(-13.0, -11.0, 26.0, 25.5)       # the wall goes round this (x, z); the gate is in the middle of the front
const GATE_W := 6.0
const HEAD_START := {"day": 5, "level": 4, "food": 8, "water": 8, "scrap": 12, "medikits": 3}      # a game started after the fog, from the menu
const AFTER_NIGHTS := 4           # how many nights the last monsters keep coming once the fog has gone
## Ground that's kept free of trees for what gets built later: [x, z, width, depth].
const KEEP_CLEAR := [Rect2(6.6, -4.0, 5.8, 9.5), Rect2(-11.4, -1.6, 3.8, 5.2), Rect2(-14.2, -12.2, 2.4, 28.0), Rect2(11.8, -12.2, 2.4, 28.0),
	Rect2(-14.2, -12.2, 28.4, 2.4), Rect2(-14.2, 13.3, 28.4, 2.4), Rect2(28.5, 8.6, 5.0, 5.4)]
static var _projects: Array = []


## Everything that can be rebuilt: REBUILD, and every place in REOPEN ("open_shop", ...).
static func projects() -> Array:
	if _projects.is_empty():
		_projects = REBUILD.duplicate()
		for q: Dictionary in PLACES:
			if REOPEN.has(q["id"]):
				_projects.append({"id": "open_" + str(q["id"]), "do": "Open the %s again" % q["name"], "name": q["name"], "cost": 8 if (q["pos"] as Vector2).length() > FAR else 6,
					"place": q["id"], "needs": "radio", "gives": REOPEN[q["id"]][0], "morning": REOPEN[q["id"]][1]})
	return _projects


## "a Stalker and 2 Crawlers": what killed somebody (vit.by), in words.
static func killers(by: Dictionary) -> String:
	var k := str(by.get("kind", ""))
	var out := "the Mother" if k == "mother" else ("a raider" if k == "raider" else "a " + str(MONSTERS.get(k, {"name": "monster"})["name"]))
	var more: PackedStringArray = []
	for o: String in by.get("pack", {}):
		var n := int(by["pack"][o])
		more.append(("%d %ss" % [n, MONSTERS[o]["name"]]) if n > 1 else "a " + str(MONSTERS[o]["name"]))
	return out + (" and " + ", ".join(more) if not more.is_empty() else "")


static func project(id: String) -> Dictionary:
	for p: Dictionary in projects():
		if p["id"] == id:
			return p
	return {}


## Where a project is: for a house, [where you stand to build, where the door is, which way it faces].
static func site(p: Dictionary) -> Array:
	if not p.has("place"):
		return [p["at"], p["at"], 0.0]
	for q: Dictionary in PLACES:
		if q["id"] == p["place"]:
			var t := Transform3D(Basis(Vector3.UP, float(q["face"]) * PI * 0.5), Vector3(q["pos"].x, 0, q["pos"].y))
			var hz: float = q["size"].y * 0.5
			return [t * Vector3(2.4, 0, hz + 1.8), t * Vector3(0, 0, hz), float(q["face"]) * PI * 0.5]
	return [Vector3.ZERO, Vector3.ZERO, 0.0]


## How many of the usual monsters still turn up, n days after the fog went (1 = all, 0 = none).
static func after_share(n: int) -> float:
	return clampf(1.0 - float(n) / AFTER_NIGHTS, 0.0, 1.0) * 0.6

# ---------------------------------------------------------------- difficulty
const DIFFICULTY := {
	"easy": {"name": "Easy", "hurt": 0.5, "many": 0.6, "door": 0.5, "drain": 0.7, "raid": 0.6, "aim": 0.6},
	"normal": {"name": "Normal", "hurt": 0.8, "many": 1.0, "door": 1.0, "drain": 1.0, "raid": 1.0, "aim": 1.0},
	"hard": {"name": "Hard", "hurt": 1.2, "many": 1.4, "door": 1.5, "drain": 1.2, "raid": 1.4, "aim": 1.35},
}


## How many monsters hunt you on night n (1, 2, 3...) with p players.
static func night_monsters(n: int, p: int, many: float) -> int:
	return clampi(int(round((3.0 + 1.8 * n) * many * (1.0 + 0.35 * (p - 1)))), 2, 24)


## How many are about by day.
static func day_monsters(n: int) -> int:
	return clampi(6 + n / 2, 6, 11)


## A gun with whatever's been fitted to it.
static func gun_with(g: String, mods: Array) -> Dictionary:
	var d: Dictionary = (GUNS[g] as Dictionary).duplicate()
	for m: String in mods:
		match m:
			"silencer": d["quiet"] = true
			"scope": d["zoom"] = 2.6
			"mag": d["mag"] = ceili(d["mag"] * 1.6)
			"laser": d["spread"] *= 0.55
			"barrel": d["dmg"] *= 1.25
			"infrared": d["infrared"] = true
	return d


static func intel_needed(step: int, difficulty: String) -> int:
	return ceili(INTEL[step] * float({"easy": 0.67, "normal": 1.0, "hard": 1.34}[difficulty]))


static func raid_size(n: int, p: int, raid: float) -> int:
	return clampi(int(round((1.2 + 0.5 * n) * raid * (1.0 + 0.3 * (p - 1)))), 1, 7)
