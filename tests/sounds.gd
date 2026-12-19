extends Node
## Builds every new sound and checks it: not silent, not broken, sensible length.
func _ready() -> void:
	var bad := 0
	var names: Array = []
	Sfx.S.init_noise()
	for n: String in Sfx.SOUNDS:
		if Sfx.SOUNDS[n][0] == 4:
			var b: PackedFloat32Array = Sfx.raw(n, 0)
			var pk := 0.0
			var sum := 0.0
			for x in b:
				pk = maxf(pk, absf(x))
				sum += x * x
			var sec := b.size() / float(Sfx.SOUNDS[n][2])
			var ok := is_finite(sum) and pk > 0.5 and pk <= 1.0 and sec > 0.02 and sqrt(sum / b.size()) > 0.005
			bad += 0 if ok else 1
			names.append("%s %.1fs" % [n, sec])
			if not ok:
				print("FAILED %s peak %.2f, %.2f s" % [n, pk, sec])
	print("SOUNDS ", ", ".join(names))
	print("RESULT sounds: %d checked, %d FAILED" % [names.size(), bad])
	Settings.quit_game()
