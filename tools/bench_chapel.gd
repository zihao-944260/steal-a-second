extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var room = load("res://chapel/room.tscn").instantiate()
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	for i in 120:
		room.fire(Vector2(336,193),Vector2.RIGHT.rotated(i*TAU/120),true,0,[],i%2)
	var samples := []
	for i in 150:
		room.paused = false
		room.immune = 2.0
		for shot in room.bullets:
			# Tangential lanes keep the extended cores off the player throughout the sample.
			shot.pos = Vector2(336,193)+shot.velocity.orthogonal()*0.35
			shot.ground_pos = shot.pos
			shot.time = 0.4+i%48/60.0
		var start := Time.get_ticks_usec()
		room._physics_process(1.0/60)
		await RenderingServer.frame_post_draw
		if i>=30:
			samples.append(Time.get_ticks_usec()-start)
	samples.sort()
	print("shots=",room.bullets.size()," frame_us median=",samples[60]," p95=",samples[114],
		" calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" texture_bytes=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	quit()
