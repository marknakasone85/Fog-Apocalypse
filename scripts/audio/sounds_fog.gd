extends RefCounted
## The fog's own sounds for the Sfx autoload, all made in code: the things in the fog, the bunker door, the gas mask,
## the traps. make(name, variant, rate, rng) returns finished samples; wind, hum, breath and screamer are loops.

const S := preload("res://scripts/audio/synth.gd")
const M := preload("res://scripts/audio/sounds_monster.gd")
const W := preload("res://scripts/audio/sounds_weapons.gd")

const SHOTGUN := {"len": 1.2, "nw": [0.9, 0.0009], "snap": [0.6, 0.005, 10000.0, 1800.0],
	"blast": [1.0, 0.0006, 0.06, 3800.0, 600.0, 45.0], "boom": [1.0, 105.0, 36.0, 0.03, 0.11],
	"tail": [0.24, 0.02, 0.05, 0.3, 1200.0, 320.0, 60.0], "echo": [0.17, 0.26, 1100.0], "drive": 2.4}

const PISTOL := {"len": 0.6, "nw": [0.6, 0.0003], "snap": [0.55, 0.0025, 12000.0, 2800.0],
	"blast": [0.9, 0.0003, 0.018, 4600.0, 1300.0, 110.0], "boom": [0.5, 170.0, 72.0, 0.015, 0.035],
	"mech": [0.16, 0.03, 3000.0], "tail": [0.13, 0.012, 0.02, 0.13, 1600.0, 520.0, 160.0], "echo": [0.1, 0.2, 1800.0], "drive": 1.5}
const REVOLVER := {"len": 1.2, "nw": [0.95, 0.0007], "snap": [0.65, 0.004, 12000.0, 2000.0],
	"blast": [1.0, 0.0005, 0.045, 4000.0, 800.0, 55.0], "boom": [0.9, 120.0, 42.0, 0.03, 0.09],
	"tail": [0.24, 0.02, 0.05, 0.3, 1300.0, 320.0, 70.0], "echo": [0.18, 0.28, 1300.0], "drive": 2.2}


static func make(name: String, v: int, rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match name:
		"shotgun": return shotgun(rate, rng)
		"growl": return growl(rate, rng)
		"snarl": return snarl(rate, rng)
		"howl": return howl(rate, rng)
		"yelp": return yelp(rate, rng)
		"swipe": return swipe(rate, rng)
		"bite": return bite(rate, rng)
		"melt": return melt(rate, rng)
		"bang": return bang(rate, rng)
		"door_move": return door_move(rate, rng)
		"door_break": return door_break(rate, rng)
		"shutter": return shutter(rate, rng)
		"rummage": return rummage(rate, rng)
		"zap": return zap(rate, rng)
		"screamer": return screamer(rate)
		"hiss": return hiss(rate, rng)
		"fix": return fix(rate, rng)
		"wind": return wind(rate, rng)
		"hum": return hum(rate, rng)
		"breath": return breath(rate, rng)
		"heart": return heart(rate)
		"geiger": return geiger(rate, rng, v)
		"eat": return eat(rate, rng)
		"drink": return drink(rate, rng)
		"mask_on": return mask_on(rate, rng)
		"cough": return cough(rate, rng)
		"heal": return heal(rate, rng)
		"alarm": return alarm(rate)
		"dry": return S.finish(W.clack(S.make(0.12, rate), rate, 0.0, 0.8, 2200.0, rng), rate, 0.7)
		"vision": return vision(rate, rng)
		"pickup": return pickup(rate, rng)
		"levelup": return levelup(rate)
		"birds": return birds(rate, rng)
		"hurt": return hurt(rate, rng)
		"rip": return rip(rate, rng)
		"squelch": return squelch(rate, rng)
		"scream": return scream(rate, rng)
		"scratch": return scratch(rate, rng)
		"shriek": return shriek(rate, rng)
		"plasma": return plasma(rate, rng)
		"wail": return wail(rate, rng)
		"chitter": return chitter(rate, rng)
		"claw": return claw(rate, rng)
		"roar": return roar(rate, rng)
		"deathcry": return deathcry(rate, rng)
		"whisper": return whisper(rate, rng)
		"mother": return mother(rate, rng)
		"fire": return fire(rate, rng)
		"fuse": return fuse(rate)
		"smash": return smash(rate, rng)
		"pistol": return W.gun(PISTOL, rate, rng)
		"revolver": return W.gun(REVOLVER, rate, rng)
		"bow": return bow(rate, rng)
		"hushed": return hushed(rate, rng)
		"stab": return stab(rate, rng)
		"knock": return knock(rate, rng)
		"ping": return ping(rate)
		"crank": return S.finish(W.clack(S.make(0.1, rate), rate, 0.0, 0.5, 1300.0 * rng.randf_range(0.9, 1.1), rng), rate, 0.7)
		"wipe": return S.finish(S.band(S.make(0.6, rate), rate, 0.0, 0.5, 1.0, 1500.0, 700.0, 1.0, 0.12, 0.25, rng), rate, 0.6)
		"glass": return glass(rate, rng)
		"static": return static_(rate, rng)
		"crash": return crash(rate, rng)
		"thud": return thud(rate, rng)
		"horn": return horn(rate)
		"starter": return starter(rate, rng)
		"whoosh": return S.finish(S.band(S.make(0.5, rate), rate, 0.0, 0.45, 1.0, 700.0, 350.0, 0.6, 0.06, 0.3, rng), rate, 0.8)
	return PackedFloat32Array()


static func pf(a: Array) -> PackedFloat32Array:
	return PackedFloat32Array(a)


# ------------------------------------------------------------------ guns
static func shotgun(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := W.gun(SHOTGUN, rate, rng)
	var n := b.size()
	b.resize(maxi(n, int(0.75 * rate)))
	b = W.clack(b, rate, 0.36, 0.16, 1500.0, rng)        # the pump: back, then forward
	b = W.clack(b, rate, 0.52, 0.2, 1900.0, rng)
	return b


# ------------------------------------------------------------------ the things in the fog
## A low rattling growl: "don't come any closer".
static func growl(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.85, 1.15)
	var b := S.make(1.5, rate)
	var amp := pf([0.0, 0.0, 0.2, 0.7, 0.7, 1.0, 1.1, 0.7, 1.45, 0.0])
	b = M.voice(b, rate, 0.0, 1.45, 1.0, pf([0.0, 62.0 * j, 0.5, 78.0 * j, 1.45, 50.0 * j]), [330.0, 420.0, 4.0, 1.0],
		[900.0, 1100.0, 5.0, 0.6], 24.0 * j, 0.85, 0.35, 0.12, 5.0, 0.04, amp, rng)
	b = S.crackle(b, rate, 0.1, 1.2, 0.18, 50, 0.002, 2600.0, rng, 0.2)
	return S.finish(b, rate, 0.89, 1.8, 35.0)


## The attack: a rasping shriek that drops into a snarl.
static func snarl(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.85, 1.18)
	var b := S.make(1.1, rate)
	var amp := pf([0.0, 0.0, 0.04, 1.0, 0.5, 0.9, 0.85, 0.4, 1.05, 0.0])
	b = M.voice(b, rate, 0.0, 1.05, 1.0, pf([0.0, 210.0 * j, 0.12, 420.0 * j, 0.5, 300.0 * j, 1.05, 110.0 * j]),
		[900.0, 600.0, 4.0, 1.0], [2300.0, 1700.0, 6.0, 0.8], 38.0, 0.7, 0.45, 0.08, 7.0, 0.04, amp, rng)
	b = M.voice(b, rate, 0.0, 1.05, 0.6, pf([0.0, 70.0 * j, 0.5, 95.0 * j, 1.05, 55.0 * j]), [300.0, 260.0, 3.0, 1.0],
		[800.0, 600.0, 4.0, 0.5], 19.0, 0.7, 0.3, 0.1, 5.0, 0.03, amp, rng)
	return S.finish(b, rate, 0.89, 2.4, 50.0)


## Far away in the fog: a long hollow rising moan.
static func howl(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.82, 1.2)
	var b := S.make(4.6, rate)
	var amp := pf([0.0, 0.0, 0.6, 0.7, 1.6, 1.0, 2.6, 0.8, 3.4, 0.0])
	b = M.voice(b, rate, 0.0, 3.4, 1.0, pf([0.0, 120.0 * j, 0.9, 235.0 * j, 1.9, 260.0 * j, 2.7, 190.0 * j, 3.4, 95.0 * j]),
		[420.0, 560.0, 7.0, 1.0], [980.0, 800.0, 8.0, 0.5], 9.0, 0.25, 0.22, 0.03, 4.5, 0.03, amp, rng)
	b = S.echo(b, rate, 0.43, 0.42, 900.0)
	return S.finish(b, rate, 0.89, 1.2, 60.0)


## It's seen you. A scream from two throats at once, a little out of tune with each other, that cracks in the middle.
static func shriek(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.82, 1.22)
	var crack := rng.randf_range(0.45, 0.75)
	var b := S.make(2.5, rate)
	var amp := pf([0.0, 0.0, 0.03, 1.0, crack, 0.95, crack + 0.06, 0.3, crack + 0.13, 1.0, 1.35, 0.8, 1.7, 0.0])
	var f: Array = [0.0, 380.0, 0.1, 900.0, crack, 1050.0, crack + 0.07, 610.0, crack + 0.14, 1190.0, 1.2, 960.0, 1.7, 290.0]
	var one := PackedFloat32Array()
	var two := PackedFloat32Array()
	for i in f.size():
		one.append(f[i] * (j if i % 2 == 1 else 1.0))
		two.append(f[i] * (j * 1.067 if i % 2 == 1 else 1.0))
	b = M.voice(b, rate, 0.0, 1.7, 1.0, one, [1400.0, 1100.0, 5.0, 1.0], [2900.0, 2300.0, 7.0, 0.9], 57.0, 0.45, 0.3, 0.1, 9.0, 0.05, amp, rng)
	b = M.voice(b, rate, 0.0, 1.7, 0.7, two, [1200.0, 900.0, 4.0, 1.0], [2500.0, 2000.0, 6.0, 0.7], 43.0, 0.6, 0.4, 0.14, 11.0, 0.06, amp, rng)
	# the rattle in its chest underneath
	b = M.voice(b, rate, 0.0, 1.7, 0.45, pf([0.0, 95.0 * j, 0.6, 130.0 * j, 1.7, 60.0 * j]), [350.0, 300.0, 3.0, 1.0],
		[900.0, 700.0, 4.0, 0.5], 27.0, 0.85, 0.4, 0.1, 5.0, 0.03, amp, rng)
	b = S.echo(b, rate, 0.21, 0.3, 2200.0)
	return S.finish(b, rate, 0.89, 2.3, 80.0)


## They were people once. Somebody crying out there, nearly a person's voice, and something growling inside it.
static func wail(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.86, 1.16)
	var b := S.make(4.3, rate)
	var amp := pf([0.0, 0.0, 0.5, 0.8, 1.1, 0.35, 1.5, 1.0, 2.3, 0.5, 2.6, 0.9, 3.3, 0.0])
	b = M.voice(b, rate, 0.0, 3.3, 1.0, pf([0.0, 250.0 * j, 0.5, 340.0 * j, 1.1, 270.0 * j, 1.5, 430.0 * j, 2.3, 310.0 * j, 2.6, 380.0 * j, 3.3, 180.0 * j]),
		[720.0, 560.0, 6.0, 1.0], [1250.0, 1000.0, 8.0, 0.7], 5.5, 0.35, 0.3, 0.035, 6.0, 0.045, amp, rng)
	b = M.voice(b, rate, 0.9, 2.4, 0.42, pf([0.0, 110.0 * j, 1.2, 150.0 * j, 2.4, 70.0 * j]), [300.0, 260.0, 3.0, 1.0],
		[800.0, 600.0, 4.0, 0.5], 21.0, 0.8, 0.35, 0.1, 5.0, 0.03, pf([0.0, 0.0, 0.8, 0.3, 1.6, 1.0, 2.4, 0.0]), rng)
	b = S.echo(b, rate, 0.37, 0.38, 1400.0)
	return S.finish(b, rate, 0.89, 1.3, 70.0)


## Clicking in its throat, faster and faster, then a wet breath in. It does this when it's listening for you.
static func chitter(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.82, 1.22)
	var b := S.make(1.9, rate)
	var at := 0.05
	var gap := rng.randf_range(0.09, 0.13)
	for i in 16:
		var k := j * rng.randf_range(0.92, 1.08)
		b = S.thump(b, rate, at, 0.75, 950.0 * k, 430.0 * k, 0.006, 0.0005, 0.011)
		b = S.band(b, rate, at, 0.03, 0.5, 2300.0 * k, 1500.0 * k, 6.0, 0.001, 0.02, rng)
		at += gap
		gap = maxf(gap * 0.86, 0.028)
	b = M.voice(b, rate, at, 0.6, 0.55, pf([0.0, 70.0 * j, 0.6, 108.0 * j]), [400.0, 700.0, 4.0, 1.0], [1300.0, 1800.0, 5.0, 0.6],
		30.0, 0.9, 0.6, 0.1, 5.0, 0.03, pf([0.0, 0.0, 0.15, 0.8, 0.6, 0.0]), rng)
	return S.finish(b, rate, 0.85, 1.5, 60.0)


## Claws dragged down the steel door: a hand lands, three claws shriek on the metal, and the door groans.
static func claw(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.82, 1.22)
	var long := rng.randf_range(0.55, 0.85)
	var b := S.make(1.6, rate)
	b = S.thump(b, rate, 0.0, 0.7, 110.0, 60.0, 0.03, 0.003, 0.09)
	for k in 3:
		b = S.band(b, rate, 0.04 + k * 0.035, long, 0.6, 2100.0 * j * (1.0 + k * 0.13), 3300.0 * j * (1.0 + k * 0.11), 14.0, 0.03, 0.25, rng)
	b = S.band(b, rate, 0.04, long + 0.05, 0.5, 700.0 * j, 520.0 * j, 9.0, 0.04, 0.3, rng)
	b = S.crackle(b, rate, 0.05, long, 0.45, 70, 0.0012, 5000.0, rng, 0.3)
	b = S.echo(b, rate, 0.09, 0.25, 2500.0)
	return S.finish(b, rate, 0.85, 1.6)


## The big one, coming. You feel it before you see it.
static func roar(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.9, 1.1)
	var b := S.make(3.5, rate)
	var amp := pf([0.0, 0.0, 0.12, 1.0, 1.3, 0.95, 2.0, 0.5, 2.6, 0.0])
	b = M.voice(b, rate, 0.0, 2.6, 1.0, pf([0.0, 95.0 * j, 0.25, 165.0 * j, 1.2, 140.0 * j, 2.6, 62.0 * j]), [520.0, 330.0, 4.0, 1.0],
		[1300.0, 800.0, 5.0, 0.8], 24.0, 0.7, 0.4, 0.07, 5.0, 0.03, amp, rng)
	b = M.voice(b, rate, 0.0, 2.6, 0.8, pf([0.0, 48.0 * j, 0.25, 82.0 * j, 1.2, 70.0 * j, 2.6, 31.0 * j]), [240.0, 170.0, 3.0, 1.0],
		[600.0, 380.0, 4.0, 0.5], 13.0, 0.6, 0.3, 0.06, 4.0, 0.02, amp, rng)
	b = M.voice(b, rate, 0.05, 1.2, 0.35, pf([0.0, 400.0 * j, 0.2, 620.0 * j, 1.2, 330.0 * j]), [1100.0, 800.0, 5.0, 1.0],
		[2400.0, 1800.0, 6.0, 0.7], 41.0, 0.6, 0.5, 0.12, 8.0, 0.05, pf([0.0, 0.0, 0.1, 1.0, 0.7, 0.5, 1.2, 0.0]), rng)
	b = M.rumble(b, rate, 0.1, 0.5, 0.2, 1.2, 260.0, 70.0, rng)
	b = S.echo(b, rate, 0.31, 0.3, 700.0)
	return S.finish(b, rate, 0.89, 2.4, 22.0)


## Dying: the scream falls and drowns.
static func deathcry(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.82, 1.22)
	var b := S.make(2.4, rate)
	b = M.voice(b, rate, 0.0, 1.6, 1.0, pf([0.0, 760.0 * j, 0.15, 880.0 * j, 0.6, 520.0 * j, 1.1, 260.0 * j, 1.6, 90.0 * j]), [1300.0, 500.0, 5.0, 1.0],
		[2600.0, 1100.0, 6.0, 0.8], 33.0, 0.5, 0.4, 0.12, 9.0, 0.06, pf([0.0, 0.0, 0.04, 1.0, 0.5, 0.8, 1.0, 0.6, 1.6, 0.0]), rng)
	b = M.voice(b, rate, 0.3, 1.3, 0.6, pf([0.0, 120.0 * j, 1.3, 45.0 * j]), [350.0, 200.0, 3.0, 1.0], [900.0, 500.0, 4.0, 0.5],
		17.0, 0.9, 0.5, 0.1, 4.0, 0.03, pf([0.0, 0.0, 0.3, 1.0, 1.3, 0.0]), rng)
	b = S.crackle(b, rate, 0.6, 1.2, 0.3, 80, 0.003, 1800.0, rng, 0.5)
	return S.finish(b, rate, 0.89, 2.0, 40.0)


## The Plasma Rifle: a crack, a falling whine, and the air closing behind it.
static func plasma(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.94, 1.06)
	var b := S.make(1.1, rate)
	b = S.nwave(b, rate, 0.0, 0.7, 0.0005)
	b = S.tone(b, rate, 0.0, 0.5, 0.8, 2900.0 * j, 240.0 * j, 0.002, 0.3, 0.4, 0.2)
	b = S.tone(b, rate, 0.0, 0.42, 0.5, 4300.0 * j, 520.0 * j, 0.002, 0.25, 0.3, 0.0, 60.0, 0.06)
	b = S.band(b, rate, 0.0, 0.45, 0.7, 6000.0, 900.0, 3.0, 0.002, 0.3, rng)
	b = S.thump(b, rate, 0.0, 0.9, 150.0, 48.0, 0.05, 0.002, 0.1)
	b = S.crackle(b, rate, 0.03, 0.35, 0.3, 30, 0.001, 6000.0, rng, 0.6)
	b = S.echo(b, rate, 0.17, 0.25, 2400.0)
	return S.finish(b, rate, 0.89, 1.8)


## Scared off.
static func yelp(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.85, 1.2)
	var b := S.make(0.9, rate)
	for k in 2:
		var at := 0.0 + k * 0.36
		b = M.voice(b, rate, at, 0.34, 1.0 - 0.3 * k, pf([0.0, 380.0 * j, 0.07, 820.0 * j, 0.34, 300.0 * j]), [1000.0, 800.0, 4.0, 1.0],
			[2400.0, 1900.0, 6.0, 0.6], 30.0, 0.4, 0.3, 0.06, 8.0, 0.04, pf([0.0, 0.0, 0.03, 1.0, 0.34, 0.0]), rng)
	return S.finish(b, rate, 0.89, 1.8, 80.0)


static func swipe(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.4, rate)
	b = S.band(b, rate, 0.0, 0.3, 1.0, 500.0, 1900.0 * rng.randf_range(0.8, 1.2), 1.2, 0.1, 0.16, rng)
	return S.finish(b, rate, 0.8, 1.2)


static func bite(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.4, rate)
	b = S.thump(b, rate, 0.0, 1.0, 130.0, 55.0, 0.03, 0.001, 0.07)
	b = S.burst(b, rate, 0.0, 0.8, 0.001, 0.03, 2600.0, 700.0, 80.0, rng)
	b = S.crackle(b, rate, 0.0, 0.12, 0.5, 18, 0.0015, 4500.0, rng, 1.0)
	return S.finish(b, rate, 0.89, 2.0)


## Melting back into the fog: a falling breath with a last low note.
static func melt(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.2, rate)
	b = S.band(b, rate, 0.0, 2.0, 1.0, 1800.0, 240.0, 1.0, 0.1, 1.6, rng)
	b = S.tone(b, rate, 0.0, 1.6, 0.35, 210.0 * rng.randf_range(0.9, 1.1), 60.0, 0.1, 1.2, 0.0, 0.0, 5.0, 0.04)
	return S.finish(b, rate, 0.85, 1.2)


# ------------------------------------------------------------------ the bunker
## Something hitting the steel door.
static func bang(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k := rng.randf_range(0.9, 1.1)
	var b := S.make(1.6, rate)
	b = S.thump(b, rate, 0.0, 1.0, 95.0 * k, 42.0, 0.04, 0.001, 0.13)
	b = S.burst(b, rate, 0.0, 0.6, 0.001, 0.03, 2200.0, 500.0, 60.0, rng)
	b = S.ring(b, rate, 0.0, 0.5, pf([148.0 * k, 1.0, 0.35, 231.0 * k, 0.7, 0.28, 367.0 * k, 0.5, 0.2, 611.0 * k, 0.35, 0.13, 940.0 * k, 0.2, 0.08]))
	b = S.echo(b, rate, 0.09, 0.3, 900.0)
	return S.finish(b, rate, 0.89, 2.2, 25.0)


## The heavy door sliding on its rail, with a clunk at the end.
static func door_move(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.5, rate)
	b = S.burst(b, rate, 0.0, 0.5, 0.002, 0.04, 1800.0, 500.0, 60.0, rng)
	b = S.band(b, rate, 0.05, 0.85, 0.5, 260.0, 340.0, 1.6, 0.1, 0.2, rng)
	b = S.band(b, rate, 0.05, 0.8, 0.14, 2100.0, 2500.0, 6.0, 0.15, 0.2, rng)
	b = S.thump(b, rate, 0.9, 1.0, 110.0, 48.0, 0.03, 0.001, 0.1)
	b = S.ring(b, rate, 0.9, 0.4, pf([173.0, 1.0, 0.2, 291.0, 0.7, 0.15, 502.0, 0.5, 0.1]))
	return S.finish(b, rate, 0.89, 1.6, 30.0)


static func door_break(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.6, rate)
	b = S.thump(b, rate, 0.0, 1.2, 80.0, 30.0, 0.06, 0.001, 0.25)
	b = S.burst(b, rate, 0.0, 0.9, 0.001, 0.09, 3200.0, 400.0, 40.0, rng)
	b = S.ring(b, rate, 0.0, 0.7, pf([127.0, 1.0, 0.6, 203.0, 0.8, 0.5, 339.0, 0.6, 0.35, 577.0, 0.4, 0.2]))
	b = S.crackle(b, rate, 0.1, 1.2, 0.5, 60, 0.003, 3000.0, rng, 1.0)
	b = S.thump(b, rate, 0.55, 0.9, 70.0, 34.0, 0.05, 0.001, 0.2)
	b = S.ring(b, rate, 0.55, 0.5, pf([151.0, 1.0, 0.4, 247.0, 0.7, 0.3, 413.0, 0.4, 0.2]))
	return S.finish(b, rate, 0.89, 2.4, 22.0)


static func shutter(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.6, rate)
	b = S.band(b, rate, 0.0, 0.26, 0.6, 700.0, 1100.0, 1.6, 0.04, 0.08, rng)
	b = S.thump(b, rate, 0.26, 0.8, 170.0, 80.0, 0.02, 0.001, 0.05)
	b = S.ring(b, rate, 0.26, 0.4, pf([420.0, 1.0, 0.09, 733.0, 0.7, 0.07, 1211.0, 0.4, 0.04]))
	return S.finish(b, rate, 0.85, 1.4)


static func fix(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k := rng.randf_range(0.9, 1.12)
	var b := S.make(0.35, rate)
	b = S.burst(b, rate, 0.0, 0.5, 0.0002, 0.004, 9000.0, 4000.0, 800.0, rng)
	b = S.ring(b, rate, 0.0, 1.0, pf([610.0 * k, 1.0, 0.07, 1390.0 * k, 0.7, 0.05, 2470.0 * k, 0.5, 0.03]))
	return S.finish(b, rate, 0.8, 1.2)


static func hiss(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.4, rate)
	b = S.band(b, rate, 0.0, 1.3, 1.0, 5200.0, 2600.0, 0.8, 0.03, 1.0, rng)
	return S.finish(b, rate, 0.8)


static func hum(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.0 * rate)
	var b := S.lowpass_loop(S.noise_loop(n, rng), rate, 220.0, 2)
	b = S.normalize(b, 0.4)
	b = S.sine_loop(b, rate, 50.0, 0.8, 0.5, 0.25)
	b = S.sine_loop(b, rate, 100.5, 0.2)
	return S.finish_loop(b, 0.8)


static func rummage(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.8, rate)
	for i in 5:
		var at := 0.03 + i * 0.12 + rng.randf_range(-0.03, 0.03)
		b = S.burst(b, rate, at, rng.randf_range(0.3, 0.8), 0.004, 0.03, 3500.0, 1200.0, 200.0, rng)
		if rng.randf() < 0.6:
			var f := rng.randf_range(700.0, 1900.0)
			b = S.ring(b, rate, at + 0.01, 0.25, pf([f, 1.0, 0.05, f * 1.6, 0.6, 0.04]))
	return S.finish(b, rate, 0.8, 1.0)


static func alarm(rate: int) -> PackedFloat32Array:
	var b := S.make(2.2, rate)
	for k in 3:
		b = S.tone(b, rate, k * 0.7, 0.62, 1.0, 420.0, 640.0, 0.03, 0.06, 0.4, 0.25)
	b = S.echo(b, rate, 0.12, 0.25, 2000.0)
	return S.finish(b, rate, 0.75, 1.6)


# ------------------------------------------------------------------ traps
static func zap(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(0.8 * rate)
	var b := S.make(0.8, rate)
	b = M.voice(b, rate, 0.0, 0.6, 1.0, pf([0.0, 100.0, 0.6, 100.0]), [2400.0, 1800.0, 1.2, 1.0], [5200.0, 4000.0, 1.5, 1.0], 33.0, 0.6, 0.5,
		0.15, 5.0, 0.0, pf([0.0, 1.0, 0.25, 0.8, 0.6, 0.0]), rng)
	b = S.crackle(b, rate, 0.0, 0.7, 0.9, 70, 0.0008, 11000.0, rng, 0.8)
	b = S.thump(b, rate, 0.0, 0.6, 140.0, 60.0, 0.03, 0.001, 0.08)
	b.resize(n)
	return S.finish(b, rate, 0.89, 2.2, 60.0)


## LOOP: the Noise Maker. A siren with clanging, horrible on purpose.
static func screamer(rate: int) -> PackedFloat32Array:
	var n := int(2.0 * rate)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	for i in n:
		var t := float(i) / n
		var f := 760.0 + 260.0 * sin(TAU * t * 4.0)       # (whole cycles, so the loop has no seam)
		ph = fmod(ph + f / rate, 1.0)
		ph2 = fmod(ph2 + f * 1.5 / rate, 1.0)
		b[i] = 0.6 * (2.0 * ph - 1.0) + 0.3 * signf(ph2 - 0.5)
	var bell := S.make(0.5, rate)
	bell = S.ring(bell, rate, 0.0, 1.0, pf([1230.0, 1.0, 0.14, 1980.0, 0.8, 0.1, 3110.0, 0.5, 0.07]))
	for k in 8:
		b = S.add_wrapped(b, bell, int(k * 0.25 * rate), 0.5)
	b = S.lowpass_loop(b, rate, 4200.0, 1)
	return S.finish_loop(b, 0.7)


# ------------------------------------------------------------------ the air, and you
## LOOP: the wind in the fog.
static func wind(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(8.0 * rate)
	var low := S.lowpass_loop(S.noise_loop(n, rng), rate, 300.0, 2)
	low = S.normalize(S.resonate_loop(low, rate, 190.0, 3.0, 1.2))
	low = S.am_loop(low, rate, 0.25, 0.5)
	var hi := S.normalize(S.resonate_loop(S.lowpass_loop(S.noise_loop(n, rng), rate, 1200.0, 2), rate, 620.0, 9.0, 2.0))
	hi = S.am_loop(S.am_loop(hi, rate, 0.125, 0.8, 1.0), rate, 0.375, 0.5)
	for i in n:
		low[i] += 0.35 * hi[i]
	return S.finish_loop(low, 0.8)


## LOOP: breathing through a gas mask: in through the filter, out through the valve.
static func breath(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(3.6, rate)
	b = S.band(b, rate, 0.1, 1.25, 1.0, 900.0, 1500.0, 1.4, 0.45, 0.4, rng)
	b = S.band(b, rate, 0.1, 1.25, 0.35, 3000.0, 3800.0, 1.0, 0.45, 0.4, rng)
	b = W.clack(b, rate, 1.62, 0.1, 900.0, rng)
	b = S.band(b, rate, 1.7, 1.4, 0.8, 700.0, 380.0, 1.1, 0.15, 1.0, rng)
	return S.finish_loop(b, 0.8)


static func heart(rate: int) -> PackedFloat32Array:
	var b := S.make(0.6, rate)
	b = S.thump(b, rate, 0.0, 1.0, 72.0, 44.0, 0.03, 0.008, 0.07)
	b = S.thump(b, rate, 0.22, 0.7, 64.0, 40.0, 0.03, 0.008, 0.08)
	return S.finish(b, rate, 0.89, 1.5)


static func geiger(rate: int, rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := S.make(0.16, rate)
	for i in 1 + v:
		b = S.burst(b, rate, 0.002 + rng.randf() * 0.1 * minf(i, 1.0), rng.randf_range(0.6, 1.0), 0.0001, 0.0009, 9000.0, 6000.0, 900.0, rng)
	return S.finish(b, rate, 0.8)


static func eat(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.1, rate)
	b = S.ring(b, rate, 0.0, 0.3, pf([1900.0, 1.0, 0.03, 3100.0, 0.6, 0.02]))       # the tin
	for i in 4:
		b = S.crackle(b, rate, 0.2 + i * 0.21, 0.1, 0.9, 12, 0.003, 2600.0, rng, 0.6)
	return S.finish(b, rate, 0.7, 1.0)


static func drink(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.1, rate)
	for i in 4:
		b = S.thump(b, rate, 0.05 + i * 0.24, 0.8, 170.0, 330.0 * rng.randf_range(0.9, 1.1), 0.05, 0.02, 0.05)
		b = S.band(b, rate, 0.05 + i * 0.24, 0.12, 0.2, 600.0, 1200.0, 2.0, 0.03, 0.06, rng)
	return S.finish(b, rate, 0.7)


static func mask_on(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.9, rate)
	b = S.burst(b, rate, 0.0, 0.5, 0.02, 0.05, 2200.0, 900.0, 150.0, rng)
	b = S.burst(b, rate, 0.18, 0.7, 0.004, 0.03, 3000.0, 900.0, 150.0, rng)
	b = S.band(b, rate, 0.3, 0.5, 0.8, 900.0, 1600.0, 1.4, 0.2, 0.2, rng)
	return S.finish(b, rate, 0.75)


static func cough(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.85, 1.2)
	var b := S.make(0.95, rate)
	for k in 2:
		var at := k * 0.4
		b = S.burst(b, rate, at, 0.9, 0.004, 0.05, 2600.0, 900.0, 150.0, rng)
		b = M.voice(b, rate, at, 0.25, 0.8, pf([0.0, 170.0 * j, 0.25, 110.0 * j]), [700.0, 600.0, 3.0, 1.0], [1500.0, 1300.0, 4.0, 0.6], 30.0,
			0.3, 0.6, 0.08, 5.0, 0.0, pf([0.0, 1.0, 0.1, 0.6, 0.25, 0.0]), rng)
	return S.finish(b, rate, 0.75, 1.4)


static func hurt(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.85, 1.2)
	var b := S.make(0.4, rate)
	b = M.voice(b, rate, 0.0, 0.34, 1.0, pf([0.0, 150.0 * j, 0.06, 210.0 * j, 0.34, 120.0 * j]), [680.0, 560.0, 5.0, 1.0],
		[1250.0, 1050.0, 6.0, 0.6], 25.0, 0.15, 0.2, 0.03, 5.0, 0.0, pf([0.0, 0.0, 0.02, 1.0, 0.34, 0.0]), rng)
	return S.finish(b, rate, 0.75, 1.2)


static func heal(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.2, rate)
	b = S.band(b, rate, 0.0, 0.25, 0.7, 1800.0, 3200.0, 1.2, 0.05, 0.08, rng)      # velcro
	b = S.tone(b, rate, 0.35, 0.22, 0.4, 523.0, 523.0, 0.02, 0.14)
	b = S.tone(b, rate, 0.55, 0.5, 0.4, 784.0, 784.0, 0.02, 0.4)
	return S.finish(b, rate, 0.75)


static func vision(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.7, rate)
	b = S.tone(b, rate, 0.0, 0.55, 0.6, 900.0, 5200.0, 0.02, 0.3)
	b = W.clack(b, rate, 0.0, 0.5, 2600.0, rng)
	return S.finish(b, rate, 0.6)


static func pickup(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.4, rate)
	b = S.burst(b, rate, 0.0, 0.4, 0.003, 0.03, 3000.0, 1200.0, 200.0, rng)
	b = S.tone(b, rate, 0.04, 0.12, 0.4, 660.0, 660.0, 0.01, 0.06)
	b = S.tone(b, rate, 0.14, 0.2, 0.4, 990.0, 990.0, 0.01, 0.15)
	return S.finish(b, rate, 0.7)


## A new level: four notes going up, the last one held.
static func levelup(rate: int) -> PackedFloat32Array:
	var b := S.make(1.1, rate)
	var notes := [523.0, 659.0, 784.0, 1047.0]
	for i in 4:
		var long := 0.5 if i == 3 else 0.14
		b = S.tone(b, rate, 0.02 + i * 0.13, long, 0.38, notes[i], notes[i], 0.01, long * 0.6)
		b = S.tone(b, rate, 0.02 + i * 0.13, long, 0.14, notes[i] * 2.0, notes[i] * 2.0, 0.01, long * 0.6)
	return S.finish(b, rate, 0.7)


## LOOP: birds, back in the valley once the fog has gone.
static func birds(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(9.0, rate)
	var at := 0.3
	while at < 8.2:
		var f := rng.randf_range(2400.0, 4600.0)
		var g := rng.randf_range(0.25, 0.7)
		for i in rng.randi_range(2, 5):
			var up := rng.randf() < 0.6
			b = S.tone(b, rate, at, 0.07, g, f * (0.85 if up else 1.2), f * (1.25 if up else 0.8), 0.008, 0.03)
			at += rng.randf_range(0.08, 0.14)
		at += rng.randf_range(0.5, 1.4)
	return S.finish_loop(b, 0.7)


# ------------------------------------------------------------------ blood, guts and the cave (0.2.0)
## Somebody being torn open: cloth, then wet.
static func rip(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.5, rate)
	b = S.crackle(b, rate, 0.0, 0.3, 0.9, 90, 0.002, 5200.0, rng, 0.2)
	b = S.thump(b, rate, 0.05, 0.9, 120.0, 50.0, 0.04, 0.002, 0.1)
	for i in 7:                                              # squelches
		var at := 0.18 + i * 0.13 + rng.randf_range(-0.03, 0.03)
		b = S.band(b, rate, at, 0.16, rng.randf_range(0.5, 1.0), 420.0 * rng.randf_range(0.7, 1.4), 1500.0, 3.0, 0.02, 0.1, rng)
		b = S.thump(b, rate, at, 0.35, 210.0, 90.0, 0.03, 0.005, 0.04)
	return S.finish(b, rate, 0.89, 1.8)


static func squelch(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.5, rate)
	for i in 3:
		b = S.band(b, rate, 0.02 + i * 0.08, 0.14, 0.9, 380.0 * rng.randf_range(0.8, 1.3), 1300.0, 3.5, 0.015, 0.09, rng)
	b = S.burst(b, rate, 0.0, 0.6, 0.001, 0.025, 1600.0, 500.0, 80.0, rng)
	return S.finish(b, rate, 0.85, 1.6)


## A person, dying.
static func scream(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.85, 1.25)
	var b := S.make(2.2, rate)
	b = M.voice(b, rate, 0.0, 1.5, 1.0, pf([0.0, 260.0 * j, 0.12, 520.0 * j, 0.6, 560.0 * j, 1.1, 430.0 * j, 1.5, 210.0 * j]), [900.0, 760.0, 6.0, 1.0],
		[1500.0, 1250.0, 8.0, 0.8], 31.0, 0.25, 0.22, 0.05, 6.5, 0.035, pf([0.0, 0.0, 0.05, 1.0, 0.8, 0.9, 1.2, 0.5, 1.5, 0.0]), rng)
	b = S.echo(b, rate, 0.19, 0.25, 1800.0)
	return S.finish(b, rate, 0.89, 1.6, 90.0)


## Something dragging its claws over the roof.
static func scratch(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.2, rate)
	for i in 3:
		var at := i * rng.randf_range(0.5, 0.65)
		b = S.band(b, rate, at, 0.5, 0.8, 1700.0, 2600.0 * rng.randf_range(0.8, 1.2), 7.0, 0.08, 0.2, rng)
		b = S.crackle(b, rate, at, 0.45, 0.5, 40, 0.0015, 3500.0, rng, 0.1)
		b = S.thump(b, rate, at, 0.4, 90.0, 50.0, 0.03, 0.004, 0.08)
	return S.finish(b, rate, 0.8, 1.3)


## A voice with no words, right behind you.
static func whisper(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.4, rate)
	var at := 0.1
	while at < 1.9:
		var d := rng.randf_range(0.07, 0.24)
		b = S.band(b, rate, at, d, rng.randf_range(0.4, 1.0), rng.randf_range(900.0, 2900.0), rng.randf_range(900.0, 3400.0), 3.5, 0.03, d * 0.5, rng)
		at += d * rng.randf_range(0.7, 1.4)
	return S.finish(S.echo(b, rate, 0.11, 0.3, 2400.0), rate, 0.8)


## The Mother: a wall of sound, with a shriek on top.
static func mother(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(4.2, rate)
	var amp := pf([0.0, 0.0, 0.3, 0.8, 1.0, 1.0, 2.6, 0.8, 3.4, 0.0])
	b = M.voice(b, rate, 0.0, 3.4, 1.0, pf([0.0, 38.0, 0.8, 58.0, 2.4, 46.0, 3.4, 28.0]), [180.0, 260.0, 3.0, 1.0], [520.0, 700.0, 4.0, 0.7], 13.0, 0.8, 0.3, 0.1, 4.0, 0.04, amp, rng)
	b = M.voice(b, rate, 0.2, 2.8, 0.5, pf([0.0, 420.0, 0.6, 980.0, 1.6, 860.0, 2.8, 300.0]), [1100.0, 900.0, 5.0, 1.0], [2600.0, 2100.0, 7.0, 0.7], 27.0, 0.6, 0.4, 0.07, 7.0, 0.05,
		pf([0.0, 0.0, 0.3, 1.0, 2.0, 0.7, 2.8, 0.0]), rng)
	b = S.thump(b, rate, 0.1, 0.7, 48.0, 26.0, 0.3, 0.05, 0.7)
	b = S.echo(b, rate, 0.37, 0.4, 1100.0)
	return S.finish(b, rate, 0.89, 2.4, 22.0)


## LOOP: burning.
static func fire(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	return M.fire_breath(rate, rng)


static func fuse(rate: int) -> PackedFloat32Array:
	return S.finish(S.tone(S.make(0.14, rate), rate, 0.0, 0.1, 1.0, 1900.0, 1900.0, 0.004, 0.03, 0.3), rate, 0.7)


static func smash(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.9, rate)
	b = S.burst(b, rate, 0.0, 0.8, 0.0005, 0.02, 9000.0, 4000.0, 900.0, rng)
	for i in 6:
		var f := rng.randf_range(2200.0, 6200.0)
		b = S.ring(b, rate, rng.randf_range(0.0, 0.2), 0.3, pf([f, 1.0, 0.05, f * 1.41, 0.6, 0.03]))
	b = S.band(b, rate, 0.03, 0.7, 0.9, 300.0, 900.0, 0.8, 0.08, 0.4, rng)
	return S.finish(b, rate, 0.85, 1.4)


# ------------------------------------------------------------------ gear (0.3.0)
static func bow(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.5, rate)
	b = S.thump(b, rate, 0.0, 1.0, 240.0, 120.0, 0.02, 0.001, 0.05)
	b = S.ring(b, rate, 0.0, 0.4, pf([310.0, 1.0, 0.1, 467.0, 0.6, 0.07]))
	b = S.band(b, rate, 0.01, 0.25, 0.5, 2200.0, 900.0, 1.2, 0.02, 0.18, rng)
	return S.finish(b, rate, 0.7, 1.2)


## A gun with a silencer on.
static func hushed(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.35, rate)
	b = S.burst(b, rate, 0.0, 0.8, 0.001, 0.016, 2600.0 * rng.randf_range(0.9, 1.1), 900.0, 200.0, rng)
	b = S.thump(b, rate, 0.0, 0.5, 130.0, 70.0, 0.02, 0.001, 0.03)
	b = W.clack(b, rate, 0.03, 0.35, 2700.0, rng)
	return S.finish(b, rate, 0.75, 1.2)


static func stab(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.45, rate)
	b = S.band(b, rate, 0.0, 0.1, 0.5, 1800.0, 3200.0, 2.0, 0.03, 0.04, rng)
	b = S.burst(b, rate, 0.08, 0.9, 0.001, 0.03, 1900.0, 600.0, 90.0, rng)
	b = S.band(b, rate, 0.1, 0.2, 0.8, 500.0, 1300.0, 3.0, 0.02, 0.12, rng)
	return S.finish(b, rate, 0.85, 1.6)


static func knock(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.2, rate)
	for i in 3:
		var at := i * 0.28
		b = S.thump(b, rate, at, 0.9, 190.0, 95.0, 0.02, 0.001, 0.05)
		b = S.ring(b, rate, at, 0.35, pf([233.0, 1.0, 0.12, 391.0, 0.6, 0.08, 688.0, 0.3, 0.05]))
		b = S.burst(b, rate, at, 0.3, 0.001, 0.01, 3000.0, 1200.0, 200.0, rng)
	return S.finish(b, rate, 0.85, 1.3)


static func ping(rate: int) -> PackedFloat32Array:
	var b := S.make(0.5, rate)
	b = S.tone(b, rate, 0.0, 0.09, 0.8, 1480.0, 1480.0, 0.003, 0.05)
	b = S.tone(b, rate, 0.1, 0.3, 0.6, 1980.0, 1980.0, 0.003, 0.25)
	return S.finish(b, rate, 0.6)


static func glass(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.4, rate)
	b = S.burst(b, rate, 0.0, 0.9, 0.0002, 0.004, 12000.0, 6000.0, 1500.0, rng)
	b = S.crackle(b, rate, 0.0, 0.25, 0.6, 24, 0.0006, 9000.0, rng, 1.0)
	return S.finish(b, rate, 0.7)


static func static_(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.7, rate)
	b = S.band(b, rate, 0.0, 0.6, 0.8, 2400.0, 1700.0, 0.8, 0.02, 0.1, rng)
	b = S.crackle(b, rate, 0.0, 0.6, 0.6, 40, 0.001, 6000.0, rng, 0.1)
	return S.finish(b, rate, 0.55, 1.2)


# ------------------------------------------------------------------ vehicles (0.4.0)
static func crash(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.5, rate)
	b = S.thump(b, rate, 0.0, 1.1, 85.0, 36.0, 0.05, 0.001, 0.16)
	b = S.burst(b, rate, 0.0, 0.9, 0.001, 0.06, 3600.0, 600.0, 60.0, rng)
	for i in 5:
		var f := rng.randf_range(240.0, 1500.0)
		b = S.ring(b, rate, rng.randf_range(0.0, 0.14), 0.35, pf([f, 1.0, 0.16, f * 1.53, 0.6, 0.1]))
	b = S.crackle(b, rate, 0.05, 0.9, 0.5, 50, 0.002, 5000.0, rng, 1.0)
	return S.finish(b, rate, 0.89, 2.2, 25.0)


## Something soft, hit by something heavy.
static func thud(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.8, rate)
	b = S.thump(b, rate, 0.0, 1.2, 105.0, 42.0, 0.04, 0.001, 0.12)
	b = S.burst(b, rate, 0.0, 0.6, 0.001, 0.04, 1500.0, 400.0, 60.0, rng)
	b = S.band(b, rate, 0.04, 0.25, 0.7, 420.0, 1200.0, 3.0, 0.02, 0.14, rng)
	return S.finish(b, rate, 0.89, 2.0, 25.0)


static func horn(rate: int) -> PackedFloat32Array:
	var b := S.make(0.75, rate)
	b = S.tone(b, rate, 0.0, 0.65, 0.8, 392.0, 388.0, 0.015, 0.06, 0.6, 0.45)
	b = S.tone(b, rate, 0.0, 0.65, 0.7, 494.0, 489.0, 0.015, 0.06, 0.6, 0.45)
	return S.finish(b, rate, 0.8, 1.8)


static func starter(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.1, rate)
	for i in 6:
		b = S.band(b, rate, i * 0.11, 0.1, 0.7, 420.0, 620.0, 3.0, 0.02, 0.04, rng)
		b = S.thump(b, rate, i * 0.11, 0.4, 120.0, 80.0, 0.02, 0.003, 0.04)
	b = S.burst(b, rate, 0.7, 0.9, 0.02, 0.14, 900.0, 300.0, 50.0, rng)
	return S.finish(b, rate, 0.8, 1.6)
