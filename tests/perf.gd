extends "res://tests/base.gd"
## What each effect costs: GPU and CPU milliseconds a frame, with each one switched off in turn.

func measure(n: String) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await get_tree().create_timer(0.35).timeout
	var gpu := 0.0
	var cpu := 0.0
	var frames := 0
	var t := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t < 900000:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		frames += 1
	var sec := (Time.get_ticks_usec() - t) / 1e6
	print("PERF %-26s %5.1f fps  gpu %5.1f ms  draw cpu %4.1f ms  scripts %4.1f ms" % [n, frames / sec, gpu / frames, cpu / frames, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	clear_foes()
	var v: Dictionary = game.my()
	v["has"] = true
	v["on"] = true
	var env: Environment = game.world.env
	game.st["hour"] = 12.0
	put(Vector3(0.4, 0.05, 1.0))
	look_at(Vector3(-4, 1.4, 0))
	await measure("inside")
	put(Vector3(5, 0.05, 15))
	look_at(Vector3(-20, 1.8, 34))
	await measure("outside, everything on")
	env.ssao_enabled = false
	await measure("- ssao")
	env.volumetric_fog_enabled = false
	await measure("- volumetric fog")
	env.volumetric_fog_enabled = true
	game.world.sun.shadow_enabled = false
	await measure("- sun shadow")
	for l: Node in game.world.bunker.lamps:
		(l as OmniLight3D).shadow_enabled = false
	await measure("- lamp shadows")
	for c: Node in game.world.get_children():
		if c is MultiMeshInstance3D:
			(c as Node3D).visible = false
	await measure("- trees and grass")
	game.hud.post.visible = false
	await measure("- screen effects")
