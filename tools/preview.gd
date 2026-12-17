extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var room = load("res://chapel/room.tscn").instantiate()
	root.add_child(room)
	var args := OS.get_cmdline_user_args()
	if "--volleys" in args:
		room.set_physics_process(false)
		room.life_fx.hide()
		var seen := []
		for foe in room.enemies:
			if foe.species in seen:
				foe.hide()
				continue
			seen.append(foe.species)
			foe.position = [Vector2(274,193),Vector2(397,193),Vector2(336,260),Vector2(336,151)][foe.species]
			foe.refresh()
			foe.fire_volley(room,room.player.position)
		for i in 14:
			room.tick_shots(1.0/60)
		room.effects.queue_redraw()
	elif "--stick" in args:
		room.set_physics_process(false)
		room.life_fx.hide()
		room.controls.press(1,Vector2(88,176))
		room.controls.steer(Vector2(154,139))
	elif "--grid" in args or "--glitch" in args:
		room.set_physics_process(false)
		room.life_fx.hide()
		for gate in room.gates:
			gate.advance_grid(0.7)
		if "--glitch" in args:
			room.player.position = Vector2(336,149)
			room.controls.axis = Vector2.UP
			for i in 4:
				room.move_player(1.0/60)
			room.advance_life_fx(0.1)
			room.effects.queue_redraw()
	elif "--loot" in args:
		room.set_physics_process(false)
		room.life_fx.hide()
		for foe in room.enemies:
			foe.hide()
		room.enemies.clear()
		room.unlock()
		room.glow = 0.0
		for k in 3:
			var point: Vector2 = [Vector2(336,222),Vector2(300,202),Vector2(372,202)][k]
			room.pickups.append({"kind":k,"pos":point,"age":0.0})
		room.effects.queue_redraw()
	elif "--level" in args or "--hit" in args:
		room.set_physics_process(false)
		room.life_fx.hide()
		for i in room.enemies.size():
			var foe = room.enemies[i]
			foe.species = i%4
			foe.age = 0.1+i*0.25
			foe.refresh()
		for i in 2:
			for j in [-1,0,1]:
				var aim := Vector2.RIGHT.rotated(PI*i+0.24*j)
				room.fire(room.player.position-aim*38,aim,true,0,[],i)
				room.bullets[-1].time = 0.46
		if "--level" in args:
			for i in room.XP_PER_LEVEL:
				room.gain_xp()
			room.level_age = 0.83
		else:
			room.hurt(room.player.position+Vector2.LEFT)
			room.hit_age = 0.065
			room.hit_material.set_shader_parameter("elapsed",room.hit_age)
		room.controls.refresh()
		room.effects.queue_redraw()
	elif "--scanner" in args or "--soul" in args:
		room.set_physics_process(false)
		if "--soul" in args:
			room.hp = 1
			room.hurt(Vector2.ZERO)
		room.advance_life_fx(0.80 if room.dead else 0.50)
	elif "--actions" in args or "--directions" in args or "--wave" in args:
		room.life_fx.hide()
	if "--actions" in OS.get_cmdline_user_args():
		room.set_physics_process(false)
		room.controls.hide()
		room.effects.hide()
		for foe in room.enemies:
			foe.hide()
		var actor = room.player
		for i in 6:
			var copy = actor.duplicate()
			room.get_node("Actors").add_child(copy)
			copy.position = Vector2(283+(i%3)*53,164+int(i/3)*74)
			copy.face(Vector2.RIGHT)
			if i < 3:
				copy.swing(Vector2.RIGHT,i,0.16 if i!=1 else 0.20)
			else:
				copy.advance_pose((i-3)*0.1,true)
		actor.hide()
	if "--directions" in OS.get_cmdline_user_args():
		room.set_physics_process(false)
		for foe in room.enemies:
			foe.hide()
		room.controls.hide()
		room.effects.hide()
		var actor = room.player
		for i in 8:
			var direction := Vector2.RIGHT.rotated(i*PI/4)
			var copy = actor.duplicate()
			room.get_node("Actors").add_child(copy)
			copy.position = Vector2(336,193) + direction*Vector2(65,55)
			copy.face(direction)
		actor.hide()
	if "--wave" in OS.get_cmdline_user_args():
		room.set_physics_process(false)
		for enemy in room.enemies:
			enemy.queue_free()
		room.enemies.clear()
		room.unlock()
		room.glow = 0
		room.player.position = Vector2(295,193)
		room.player.face(Vector2.RIGHT)
		for i in 62:
			if i in [0,21,44]:
				room.controls.press(1,room.controls.ATTACK)
			if room.paused: room.resume()
			room._physics_process(1.0/60)
	if "--impact" in OS.get_cmdline_user_args():
		for i in 150:
			if room.paused: room.resume()
			if i==95: room.controls.press(3,room.controls.ATTACK)
			await physics_frame
			if room.stop_time>0: break
	if "--combat" in OS.get_cmdline_user_args():
		for i in 165:
			if room.paused: room.resume()
			if i==118:
				room.controls.press(1,room.controls.ATTACK)
			await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.save_png(OS.get_cmdline_user_args()[0])
	quit()
