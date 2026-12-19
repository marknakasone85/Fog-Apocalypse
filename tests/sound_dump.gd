extends Node
## Writes sounds as .wav files to listen to or look at: --test=sound_dump --out=/folder --names=shriek,wail (all variants).
func _ready() -> void:
	Sfx.S.init_noise()
	for n: String in Settings.arg("names", "shriek").split(","):
		for v in int(Sfx.SOUNDS[n][1]):
			var w: AudioStreamWAV = Sfx.S.to_wav(Sfx.raw(n, v), int(Sfx.SOUNDS[n][2]))
			w.save_to_wav("%s/%s%d.wav" % [Settings.arg("out", "/tmp"), n, v])
	print("RESULT sound_dump: 1 ok, 0 FAILED")
	Settings.quit_game()
