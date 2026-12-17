extends SceneTree

var room
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok, label):
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS ",label)

func contact(origin, motion, name):
	var hit := KinematicCollision2D.new()
	var blocked = room.player.test_move(Transform2D(0,origin),motion,hit)
	check(blocked and hit.get_collider().name==name if name else not blocked, str(origin)+" -> "+name)

func check_input(stage):
	var origin = room.player.position
	var pad = room.controls
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = Vector2(113,155)
	touch.pressed = true
	pad._input(touch)
	check(pad.finger==7 and pad.stick_center==touch.position and pad.axis==Vector2.ZERO,stage+" off-stick start is neutral")
	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = touch.position+Vector2(3,0)
	pad._input(drag)
	room.move_player(1.0/60)
	check(room.player.position==origin,stage+" dead zone ignores finger jitter")
	drag.position = Vector2(163,155)
	pad._input(drag)
	room.move_player(1.0/60)
	check(room.player.position.x>origin.x and pad.axis==Vector2.RIGHT and pad.stick_center.x>touch.position.x,stage+" off-stick swipe moves player and base")
	pad.press(8,Vector2(75,140))
	for point in [Vector2(400,72),Vector2(400,124),Vector2(377,137),Vector2(339,182)]:
		pad.press(9,point)
	for key in [KEY_Q,KEY_E]:
		var event := InputEventKey.new()
		event.pressed = true
		event.keycode = key
		pad._input(event)
	check(pad.finger==7 and pad.attack_buffer==0,stage+" old skill inputs do not attack or steal joystick")
	pad.press(9,pad.ATTACK)
	check(pad.finger==7 and pad.attack_buffer>0,stage+" simultaneous attack and steering")
	drag.position = Vector2(418,6)
	pad._input(drag)
	check(pad.stick_center.distance_to(touch.position)<=pad.MAX_FOLLOW+0.001 and pad.stick_center.x<=188 and pad.stick_center.y>=78 and pad.thumb.length()<=17.001,stage+" base and thumb stay bounded")
	drag.position = Vector2(355,6)
	pad._input(drag)
	check(pad.axis.x<0,stage+" reversal works past travel limit")
	touch.pressed = false
	pad._input(touch)
	check(pad.axis==Vector2.ZERO and pad.stick_center==pad.STICK and pad.attack_buffer>0,stage+" release recenters only movement")
	pad.reset()
	room.player.position = origin
	pad.press(8,Vector2(240,130))
	drag.index = 8
	drag.position = pad.STICK+Vector2(15,0)
	pad._input(drag)
	room.move_player(1.0/60)
	check(room.player.position==origin and pad.finger==-1,stage+" ignores outside drags")
	pad.press(7,Vector2(200,130))
	pad._input(touch)
	room.move_player(1.0/60)
	check(room.player.position==origin and pad.finger==-1,stage+" floor taps do not move player")
	Input.action_press("ui_right")
	room.move_player(1.0/60)
	Input.action_release("ui_right")
	check(room.player.position==origin,stage+" ignores arrows")

func passage(start,direction,target):
	room.player.position = start
	room.controls.press(3,room.controls.STICK+direction*18)
	for i in 60:
		await physics_frame
		if room.player.position.distance_to(target)<2:
			break
	check(room.player.position.distance_to(target)<2,"joystick passage "+str(target))
	var release := InputEventScreenTouch.new()
	release.index = 3
	release.pressed = false
	room.controls._input(release)
	var stopped = room.player.position
	await physics_frame
	check(room.player.position==stopped,"release stops player")

func attack_touch(down: bool):
	var e := InputEventScreenTouch.new()
	e.position = room.controls.ATTACK
	e.index = 11
	e.pressed = down
	room.controls._input(e)

# The test driver must find a destination even when the hero faces away.
func navigation_target():
	var target = null
	var best := INF
	for foe in room.enemies:
		var distance: float = room.player.position.distance_squared_to(foe.position)
		if distance<best:
			target = foe
			best = distance
	return target

func run():
	seed(1698161164)
	room = load("res://chapel/room.tscn").instantiate()
	root.add_child(room)
	await physics_frame
	check(room.life_fx.visible and room.life_fx.texture==room.SCANNER and room.life_fx.position==room.player.position,"scanner on spawn")
	var kinds = room.enemies.map(func(foe): return foe.species)
	check(range(4).all(func(i): return i in kinds),"all four animated monsters spawn")
	check(room.level==1 and room.xp==0,"new room starts at level 1")
	check_input("combat")
	var body = room.player
	body.advance_pose(0.11,true)
	check(body.walking and int(body.stride*10)==1,"walk advances")
	body.advance_pose(0.01,false)
	check(not body.walking and body.stride==0.0,"stop resets stride")
	var facing = load("res://hero/facing.gd")
	var names = ["east","southeast","south","southwest","west","northwest","north","northeast"]
	for i in 8:
		room.controls.steer(room.controls.STICK + Vector2.RIGHT.rotated(i*PI/4)*20)
		room.move_player(1.0/60)
		room.controls.reset()
		room.move_player(1.0/60)
		check(facing.FRAMES[room.player.facing].resource_path=="res://hero/"+names[i]+".png","steer and hold "+names[i])
	check(body.position.is_equal_approx(Vector2(336,193)),"spawn centered on blue rune")
	contact(Vector2(336,193),Vector2(0,-70),"North")
	contact(Vector2(336,330),Vector2(0,37),"South")
	contact(Vector2(623,186),Vector2(0,-27),"East")
	for x in [235,425]:
		contact(Vector2(x,193),Vector2(0,30),"Cliffs")
		contact(Vector2(x,193),Vector2(0,-30),"Cliffs")
	contact(Vector2(336,193),Vector2(-125,0),"")
	contact(Vector2(336,193),Vector2(125,0),"")
	for point in room.SPAWNS + [Vector2(623,186),Vector2(336,340),Vector2(118,205),Vector2(485,342)]:
		var path = room.route_from(point,body.position)
		check(not path.is_empty() and path[-1].distance_to(body.position)<5,"connected spawn "+str(point))
	check(room.enemies.size()==8 and not room.opened,"eight enemies lock room")
	check(room.blocked(Vector2(235,193),Vector2(235,170)),"bridge edge blocks shots")
	for i in 240:
		await physics_frame
	check(room.enemies.all(func(foe): return not foe.alerted and foe.position==foe.home),"blue circle stays safe while idle")
	body.position = Vector2(319,193)
	for i in 12:
		await physics_frame
	check(room.enemies[0].alerted and room.enemies[0].position.x>271,"nearby melee detects player")
	check(room.enemies.slice(1).all(func(foe): return not foe.alerted and foe.position==foe.home),"no group aggro")
	var pursuer = room.enemies[0]
	var first_contact = pursuer.position
	body.position = Vector2(346,193)
	for i in 24:
		await physics_frame
	check(pursuer.alerted and pursuer.position.x>first_contact.x+10 and pursuer.position.distance_to(body.position)>pursuer.MELEE_RANGE,"melee keeps chasing beyond radius")
	check(room.enemies.slice(1).all(func(foe): return not foe.alerted),"pursuit does not wake other guards")
	body.position = Vector2(292,193)
	await physics_frame
	check(room.enemies[1].alerted and not room.enemies[6].alerted,"ranged uses its own attack radius")
	check(room.chain==0 and room.bullets.is_empty() and body.swing_time>1,"idle never attacks")
	attack_touch(true)
	await physics_frame
	check(room.windup>0 and room.bullets.is_empty(),"manual attack has anticipation")
	for i in 65:
		await physics_frame
	check(room.chain==0 and room.recovery<=0 and body.swing_time>0.8,"holding does not repeat and chain expires")
	attack_touch(false)
	check(not room.life_fx.visible,"scanner finishes once")
	# Turn back toward the pursuer before starting the combo.
	room.controls.press(4,room.controls.STICK+Vector2.LEFT*14)
	await physics_frame
	check(room.controls.axis.is_equal_approx(Vector2.LEFT),"steer after attack")
	room.controls.reset()
	room.immune = 0.0
	room.hp = 10
	room.hurt(room.player.position+Vector2.UP)
	room.hurt(room.player.position+Vector2.UP)
	check(room.hp==9,"invulnerability")
	check(room.hit_age==0 and room.hit_material.get_shader_parameter("elapsed")==0,"damage triggers live hit flash")
	room.hit_age = 0.1
	room.hurt(room.player.position+Vector2.RIGHT)
	check(room.hit_age==0.1,"invulnerable hit does not restart flash")
	room.recoil = Vector2.ZERO
	var attacked := false
	var chased := false
	var before = room.enemies[0]
	var sequence := []
	var last := 0
	var contact_stop := false
	for i in 110:
		if i in [0,24,52]:
			attack_touch(true)
			attack_touch(false)
		await physics_frame
		if room.chain != last and room.chain>0:
			sequence.append(body.swing_stage)
		last = room.chain
		if room.stop_time>0 and not room.impacts.is_empty():
			contact_stop = true
		if is_instance_valid(before) and before.position.distance_to(room.SPAWNS[0])>3:
			chased = true
		for b in room.bullets:
			if b.hostile:
				attacked = true
	check(sequence==[0,1,2],"three taps advance combo "+str(sequence))
	check(contact_stop,"contact adds hitstop and sparks")
	check(chased and attacked,"chase and volley")
	check(not room.opened and room.enemies.size()<8,"partial kill keeps gates locked")
	for i in 2400:
		var target = navigation_target()
		if target != null:
			var path = room.route_from(body.position,target.position)
			if body.position.distance_to(target.position)>21 and not path.is_empty():
				room.controls.steer(room.controls.STICK+body.position.direction_to(path[0])*20)
			else:
				room.controls.axis = Vector2.ZERO
		if i%18==0:
			attack_touch(true)
			attack_touch(false)
		await physics_frame
		if room.dead or room.opened:
			print("Time ",i/60.0+2," hp ",room.hp)
			break
	check(room.level>=3 and room.xp<room.XP_PER_LEVEL,"kill XP and pickup XP level up")
	check(room.hit_age>=0.5,"flash expires")
	check(room.opened and room.enemies.is_empty() and room.bullets.all(func(b): return not b.hostile),"clear through live attacks and clean enemy projectiles")
	if not room.opened:
		quit(1)
		return
	contact(Vector2(336,160),Vector2(0,-26),"")
	contact(Vector2(623,186),Vector2(0,-20),"")
	contact(Vector2(336,330),Vector2(0,40),"")
	room.recoil = Vector2.ZERO
	room.controls.reset()
	check_input("cleared")
	room.controls.reset()
	for i in 400:
		await physics_frame
	check(room.level_age>=1.6,"level animation expires")
	room.pickups.clear()
	for k in 3:
		var sheet = room.effects.LOOT[k]
		var expected = room.effects.LOOT_SIZE[k]*Vector2(8,room.effects.LOOT_FRAMES[k]/8)
		check(sheet.get_size()==expected,"loot atlas layout "+str(k))
	var previous_gold = room.gold
	room.hp = 10
	room.pickups.append({"kind":1,"pos":body.position,"age":0.0})
	room.pickups.append({"kind":2,"pos":body.position,"age":0.0})
	room.tick_drops(0.1)
	check(room.pickups.size()==2 and room.gold==previous_gold,"melee drops visible before attraction")
	room.tick_drops(0.21)
	check(room.gold==previous_gold+1 and room.pickups.size()==1,"coin collected and full health leaves heart")
	room.tick_drops(4.0)
	check(room.pickups[0].age>4 and room.pickups[0].pos==body.position,"heart continues looping at full health")
	room.hp = 9
	room.tick_drops(0.016)
	check(room.hp==10 and room.pickups.is_empty() and room.gold==previous_gold+1,"heart heals up to cap without repeat collection")
	room.xp = room.XP_PER_LEVEL-1
	var previous_level = room.level
	room.pickups.append({"kind":0,"pos":room.player.position,"age":room.DROP_REVEAL})
	room.tick_drops(0.016)
	check(room.level==previous_level+1 and room.xp==0 and room.level_age==0,"XP pickup triggers level feedback")
	room.player.position = Vector2(310,193)
	body.face(Vector2.RIGHT)
	for i in 3:
		attack_touch(true)
		attack_touch(false)
		for tick in (24 if i<2 else 14):
			await physics_frame
		if i<2:
			check(room.bullets.is_empty() and body.position==Vector2(310,193),"melee only stage "+str(i+1))
	check(room.bullets.size()==1 and room.bullets[0].velocity.x>0,"third tap releases one wave")
	check(body.position.is_equal_approx(Vector2(334,193)) and room.trail_age<room.TRAIL_DURATION,"third tap moves 24 pixels with trail")
	check(room.get_node("Landscape").show_behind_parent,"landscape renders behind the haste trail")
	check(room.trail_start==Vector2(310,193) and room.trail_delta==Vector2(24,0),"haste records actual takeoff and travel")
	check(room.trail_count()==4,"full dash leaves four evenly spaced silhouettes")
	var first_alpha: float = room.trail_alpha(0.0)
	check(first_alpha>0 and first_alpha<room.trail_alpha(0.5) and room.trail_alpha(0.5)<room.trail_alpha(1.0),"older silhouettes are fainter along the path")
	room.controls.axis = Vector2.RIGHT
	for tick in 4:
		await physics_frame
	room.controls.reset()
	check(body.position.x>334 and room.trail_start==Vector2(310,193) and room.trail_age<room.TRAIL_DURATION,"movement leaves haste at takeoff")
	check(room.trail_alpha(0.0)<first_alpha,"takeoff silhouette fades over time")
	for tick in 4:
		await physics_frame
	check(room.trail_alpha(0.0)==0 and room.trail_alpha(1.0)>0,"trail fades from takeoff toward landing")
	# Allow the wave to cross the remaining map from the shorter dash endpoint.
	for i in 100:
		await physics_frame
		if room.bullets.is_empty():
			break
	check(room.bullets.is_empty(),"waves recycle")
	check(room.trail_age>=room.TRAIL_DURATION,"haste fades after blink")
	check(room.trail_alpha(1.0)==0,"final silhouette is fully transparent")
	check(room.opened and room.enemies.is_empty() and room.gates.all(func(g): return not g.visible),"practice never relocks")
	await passage(Vector2(336,193),Vector2.LEFT,Vector2(250,193))
	await passage(Vector2(336,193),Vector2.DOWN,Vector2(336,266))
	await passage(Vector2(336,193),Vector2.UP,Vector2(336,133))
	current_scene = room
	room.controls.press(9,Vector2(221,12))
	await process_frame
	await process_frame
	await physics_frame
	room = current_scene
	check(room != null and room.hp==10 and room.enemies.size()==8 and not room.opened,"victory restart")
	check(room.life_fx.visible and room.life_fx.texture==room.SCANNER,"scanner on victory retry")
	room.controls.press(1,Vector2(56,184))
	room._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(room.paused and room.controls.axis==Vector2.ZERO,"pause clears movement")
	room.controls.press(9,Vector2(222,154))
	check(not room.paused,"resume")
	room.hp = 1
	room.hurt(Vector2.ZERO)
	await physics_frame
	check(room.dead and not room.opened,"death keeps gates locked")
	check(room.life_fx.texture==room.SOUL and room.life_fx.visible and not room.controls.visible,"soul replaces scanner before panel")
	room.controls.press(9,Vector2(222,154))
	check(not room.restarting,"invisible retry cannot trigger")
	var death_point = room.player.position
	for i in 48:
		await physics_frame
	check(room.life_fx.frame>=23 and room.player.modulate.a==0 and room.player.position==death_point,"soul rises while combat frozen")
	for i in 50:
		await physics_frame
	check(not room.life_fx.visible and room.controls.visible,"defeat panel after soul")
	room.controls.press(9,Vector2(222,154))
	await process_frame
	await process_frame
	await physics_frame
	check(current_scene != null and not current_scene.dead and current_scene.enemies.size()==8,"defeat restart")
	room = current_scene
	check(room.life_fx.visible and room.life_fx.texture==room.SCANNER and room.player.modulate.a==1,"scanner after death retry")
	check(room.level==1 and room.xp==0 and room.level_age>=1.6,"retry clears level progress")
	check(room.enemies.map(func(foe): return foe.species)!=kinds,"retry rerolls monsters")
	check(room.enemies.all(func(foe): return not foe.alerted),"restart clears every pursuit")
	var shooter = room.enemies[1]
	room.player.position = Vector2(336,148)
	shooter.position = Vector2(303,174)
	shooter.advance(room,1.0/60)
	check(not shooter.alerted and room.bullets.is_empty(),"cliff blocks detection inside radius")
	room.player.position = Vector2(336,193)
	shooter.position = Vector2(426,193)
	shooter.advance(room,1.0/60)
	check(shooter.alerted,"visible player alerts shooter")
	room.player.position = Vector2(303,174)
	shooter.cooldown = 0
	for i in 30:
		shooter.advance(room,1.0/60)
	check(shooter.alerted and shooter.position.x<418 and room.bullets.is_empty(),"ranged pursues beyond range without firing")
	shooter.position = Vector2(303,174)
	room.player.position = Vector2(336,148)
	for i in 12:
		shooter.advance(room,1.0/60)
	check(shooter.alerted and shooter.position.x>304 and room.bullets.is_empty(),"pursuer rounds cliff without firing through it")
	for i in 120:
		shooter.advance(room,1.0/60)
		if not room.bullets.is_empty():
			break
	check(not room.bullets.is_empty() and not room.blocked(shooter.position,room.player.position),"ranged resumes fire after rounding corner")
	room.bullets.clear()
	room.player.position = Vector2(336,193)
	shooter.position = Vector2(426,193)
	for n in 16:
		shooter.cooldown = 0
		shooter.advance(room,1.0/60)
		if room.bullets.is_empty():
			check(false,"alerted shooter must fire")
			break
		if not room.bullets.all(func(b):return b.projectile==shooter.projectile):
			check(false,"shooter changed skill across volleys")
		room.bullets.clear()
	room.player.position = Vector2(336,165)
	room.heading = Vector2.UP
	room.stage = 2
	room.windup = 0.1
	room.blink_pending = true
	room.tick_attack(0.02)
	check(room.player.position.y>=145,"closed gate stops blink")
	check(room.gate_stunned and room.windup==0 and room.bullets.is_empty(),"gate interrupts finisher before wave")
	room.advance_life_fx(0.4)
	check(not room.gate_stunned and room.player.visible,"glitch releases after 400ms")
	room.player.position = Vector2(235,193)
	var foe = room.enemies[0]
	foe.position = Vector2(235,170)
	room.heading = Vector2.UP
	room.blink()
	check(room.player.position.y>=191 and not room.gate_stunned,"bridge edge stops dash without stun")
	room.stage = 2
	room.strike()
	check(foe.hp==9 and room.stop_time==0 and room.bullets.size()==1,"bridge edge prevents melee and hit feedback")
	room.tick_shots(0.05)
	check(room.bullets.is_empty() and foe.hp==9,"bridge edge also absorbs sword wave")
	room.player.position = Vector2(310,193)
	room.heading = Vector2.RIGHT
	for stage in 2:
		room.stage = stage
		room.player.swing(room.heading,stage,0.16)
		check(room.player.blade_offset==Vector2(5,0),"slash effect shifted "+str(stage+1))
		var reach = [37,39][stage]
		foe.position = room.player.position+Vector2.RIGHT*(reach+1)
		room.strike()
		check(foe.hp==9,"outside shifted arc "+str(stage+1))
		foe.position.x -= 1
		room.strike()
		check(foe.hp==[6,7][stage],"forward edge hits "+str(stage+1))
		foe.hp = 9
		foe.position = room.player.position+Vector2.RIGHT*3
		room.strike()
		check(foe.hp==[6,7][stage],"close contact preserved "+str(stage+1))
		foe.hp = 9
		room.follow = 0.0
		room.stop_time = 0.0
	room.player.swing(room.heading,2,0.16)
	check(room.player.blade_offset==Vector2.ZERO,"finisher melee stays centered after blink")
	# The bright leading edge at (14, 4) in the centered cleave tile must clear the torso.
	for row in 8:
		var direction := Vector2.RIGHT.rotated(row*PI/4)
		var edge: Vector2 = room.player.cleave_transform(row)*Vector2(14,4)
		check((edge-Vector2(0,-10)).dot(direction)>20,"cleave clears torso "+str(row))
	room.heading = Vector2.UP
	room.player.position = Vector2(336,202)
	foe.position = Vector2(336,182)
	room.stage = 1
	room.strike()
	check(foe.hp==7 and room.follow>0 and room.bullets.is_empty(),"double cut begins without extra shot")
	room.tick_attack(0.09)
	check(foe.hp==5 and room.follow==0,"double cut second contact")
	room.stage = 2
	room.strike()
	check(room.bullets.size()==1 and foe.get_instance_id() in room.bullets[0].excluded,"finisher wave excludes melee target")
	room.bullets.clear()
	check(foe.hp==0 and room.stop_time>=0.1 and foe.recoil.length()>15,"finisher damage, stop and recoil")
	room.player.position = Vector2(306,184)
	var wing = room.enemies[1]
	wing.position = Vector2(341,196)
	room.fire(room.player.position,Vector2.RIGHT,false)
	for i in 14:
		room.tick_shots(1.0/60)
	check(wing.hp==7,"outer blade hits off-axis target")
	room.bullets.clear()
	room.player.position = Vector2(310,193)
	wing.position = Vector2(344,193)
	room.heading = Vector2.RIGHT
	room.blink()
	check(room.player.position.is_equal_approx(Vector2(329,193)),"blink stops 15 pixels before monster")
	check(room.trail_start==Vector2(310,193) and room.trail_delta==Vector2(19,0),"haste shortens with collision")
	room.trail_age = room.TRAIL_DURATION
	room.blink()
	check(room.player.position.is_equal_approx(Vector2(329,193)),"point-blank finisher stays in place")
	check(room.trail_age==room.TRAIL_DURATION,"stationary finisher does not emit afterimages")
	wing.hp = 9
	room.strike()
	for i in 7:
		room.tick_shots(1.0/60)
	check(wing.hp==4,"wave passes melee victim without a second hit")
	room.queue_free()
	await process_frame
	await check_projectiles()
	await check_level_immunity()
	await check_grid()
	await check_targeting()
	quit(failures)

func check_targeting():
	var scene = load("res://chapel/room.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	var hero = scene.player
	var pad = scene.controls
	var center: Vector2 = hero.position
	var near = scene.enemies[3]
	for row in 8:
		var forward := Vector2.RIGHT.rotated(row*PI/4)
		pad.steer(pad.STICK+forward*18)
		scene.move_player(1.0/60)
		hero.position = center
		for foe in scene.enemies:
			foe.position = center-forward*9
		scene.enemies[0].position = center+forward*28
		scene.enemies[1].position = center+forward.rotated(PI/2)*10
		scene.enemies[2].position = center+forward.rotated(deg_to_rad(23))*12
		near.position = center+forward.rotated(deg_to_rad(-22))*19
		check(scene.nearest_ahead()==near,"nearest in stick sector beats closer side and rear foes "+str(row))
		pad.release_stick()
		check(scene.nearest_ahead()==near,"release preserves the last movement sector "+str(row))
	var expected: Vector2 = center.direction_to(near.position)
	pad.press(1,pad.ATTACK)
	scene.tick_attack(1.0/60)
	check(scene.heading.is_equal_approx(expected),"attack aims precisely at nearest forward foe")
	pad.steer(pad.STICK+Vector2.LEFT*18)
	scene.move_player(1.0/60)
	scene.tick_attack(1.0/60)
	check(scene.heading.is_equal_approx(expected),"turning during windup does not redirect this swing")
	hero.position = Vector2(235,193)
	hero.face(Vector2.UP)
	for foe in scene.enemies:
		foe.position = hero.position+Vector2.DOWN*10
	near.position = Vector2(235,170)
	check(scene.nearest_ahead()==null,"a cliff blocks target acquisition")
	near.position = hero.position
	check(scene.nearest_ahead()==null,"no target behind or directly under the player")
	pad.reset()
	scene.recovery = 0
	scene.windup = 0
	scene.chain = 2
	scene.chain_left = 0.5
	pad.press(1,pad.ATTACK)
	scene.tick_attack(1.0/60)
	check(scene.stage==2 and scene.heading.is_equal_approx(Vector2.UP),"finisher keeps facing when the forward sector is empty")
	scene.queue_free()

func check_projectiles():
	var scene = load("res://chapel/room.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	var assignments := {}
	var offsets := {}
	for foe in scene.enemies:
		var kind = foe.species
		if not assignments.has(kind):
			assignments[kind] = foe.projectile
		foe.fire_volley(scene,scene.player.position)
		var source = foe.position+foe.muzzle_offset()
		check(scene.bullets.all(func(b):return b.projectile==assignments[kind] and b.pos==source),"shared species skill and muzzle "+str(kind))
		scene.bullets.clear()
		foe.age = 0.0
		var resting = foe.muzzle_offset()
		offsets[kind] = resting
		foe.age = foe.PERIOD[kind]*0.625
		check(foe.muzzle_offset()!=resting and resting.y<0,"muzzle follows pose "+str(kind))
	check(assignments.size()==4 and assignments.values().count(0)==2 and assignments.values().count(1)==2,"two species per attack")
	check(offsets[2].y<offsets[3].y and offsets[3].y<offsets[0].y,"flying attacks start higher than slime")
	for kind in 2:
		var center := Vector2(336,193)
		var aim := Vector2.RIGHT.rotated(kind*PI/4)
		scene.immune = 0.0
		scene.hp = 10
		scene.player.position = center-aim*15
		scene.fire(center,aim,true,0,[],kind)
		scene.tick_shots(1.0/60)
		check(scene.hp==10 and scene.bullets.size()==1,"no body behind fresh muzzle "+str(kind))
		scene.player.position = center+aim*5+aim.orthogonal()*12
		for i in 18:
			scene.tick_shots(1.0/60)
		check(scene.hp==10 and scene.bullets.size()==1,"near miss outside width "+str(kind))
		scene.player.position = center+aim*5
		scene.tick_shots(1.0/60)
		check(scene.hp==9 and scene.bullets.is_empty(),"crossing middle after head passes deals damage "+str(kind))
		scene.immune = 0.0
		scene.player.position = center-aim*(scene.effects.CORE_LENGTH[kind]+10)
		scene.fire(center,aim,true,0,[],kind)
		scene.bullets[0].time = 0.8
		scene.tick_shots(1.0/60)
		check(scene.hp==9 and scene.bullets.size()==1,"detached sparks cannot hurt "+str(kind))
		scene.bullets.clear()
	scene.player.position = Vector2(270,193)
	scene.fire(Vector2(220,171),Vector2(50,22).normalized(),true,0,[],1,Vector2(0,22),Vector2(50,22).length())
	for i in 56:
		scene.tick_shots(1.0/60)
	check(scene.hp==8,"raised shot can travel down a narrow bridge")
	scene.immune = 0.0
	scene.player.position = Vector2(336,129)
	scene.fire(Vector2(336,160),Vector2.UP,true)
	for i in 33:
		scene.tick_shots(1.0/60)
	check(scene.hp==8 and scene.bullets.is_empty(),"sealed door still stops hostile shots")
	scene.queue_free()
	await process_frame

func check_level_immunity():
	var scene = load("res://chapel/room.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	var origin = scene.player.position+Vector2.LEFT*5
	for i in scene.XP_PER_LEVEL-1:
		scene.gain_xp()
	check(scene.immune==0,"ordinary XP does not grant immunity")
	scene.hit(scene.enemies[0],9)
	scene.hurt(origin)
	check(scene.immune==0.5 and scene.hp==10 and scene.recoil==Vector2.ZERO,"kill level-up blocks same-frame damage and recoil")
	scene.paused = true
	scene._physics_process(1.0)
	scene.resume()
	check(scene.immune==0.5,"pause preserves level immunity")
	for i in 29:
		scene._physics_process(1.0/60)
	scene.fire(origin,Vector2.RIGHT,true)
	scene.tick_shots(1.0/60)
	check(scene.hp==10 and scene.bullets.is_empty(),"bullet blocked just before half second")
	scene._physics_process(1.0/60)
	scene.hurt(origin)
	check(scene.hp==9 and scene.immune==0.8,"damage resumes after 30 physics ticks")
	scene.xp = scene.XP_PER_LEVEL-1
	scene.gain_xp()
	check(scene.immune==0.8,"level preserves longer hit immunity without stacking")
	scene.immune = 0.1
	scene.xp = scene.XP_PER_LEVEL-1
	scene.pickups.append({"kind":0,"pos":scene.player.position,"age":scene.DROP_REVEAL})
	scene.tick_drops(1.0/60)
	check(scene.immune==0.5,"crystal level-up refreshes short immunity")
	scene.queue_free()
	await process_frame

func check_grid():
	var scene = load("res://chapel/room.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	var dt := 1.0/60
	for gate in scene.gates:
		var toward := Vector2.DOWN if gate.name=="South" else Vector2.UP
		scene.player.position = gate.position-toward*10
		scene.controls.axis = toward
		for i in 3:
			scene._physics_process(dt)
		check(scene.gate_stunned and scene.gate_contact==gate and not scene.player.visible,"grid collision "+gate.name)
		var at = scene.player.position
		scene.controls.axis = -toward
		scene.controls.press(1,scene.controls.ATTACK)
		for i in 12:
			scene._physics_process(dt)
		check(scene.player.position==at and scene.life_fx.frame>0 and scene.chain==0 and scene.controls.attack_buffer==0,"glitch freezes input "+gate.name)
		scene.controls.axis = toward
		for i in 20:
			scene._physics_process(dt)
		check(scene.player.visible and not scene.gate_stunned and scene.hp==10,"holding against gate does not restun "+gate.name)
		scene.controls.axis = -toward
		for i in 3:
			scene._physics_process(dt)
		scene.controls.axis = toward
		for i in 5:
			scene._physics_process(dt)
		check(scene.gate_stunned,"touch again after leaving "+gate.name)
		scene.advance_life_fx(0.4)
		scene.controls.axis = -toward
		for i in 3:
			scene._physics_process(dt)
	scene.controls.axis = Vector2.DOWN
	for i in 5:
		scene._physics_process(dt)
	check(scene.gate_stunned,"player is stunned before unlock")
	scene.paused = true
	var frozen = scene.life_time
	scene._physics_process(0.5)
	check(scene.gate_stunned and scene.life_time==frozen,"pause freezes glitch timer")
	scene.paused = false
	scene.unlock()
	check(scene.player.visible and not scene.gate_stunned and not scene.life_fx.visible,"unlock removes active glitch")
	for i in 9:
		scene.move_player(dt)
	check(scene.player.position.y>360 and not scene.gate_stunned,"unlocked grid allows passage")
	scene.queue_free()
	await process_frame
	var last = load("res://chapel/room.tscn").instantiate()
	root.add_child(last)
	last.set_physics_process(false)
	await physics_frame
	last.player.position = Vector2(336,165)
	last.heading = Vector2.UP
	last.blink()
	check(last.gate_stunned,"blink triggers glitch before lethal hit")
	last.hp = 1
	last.hurt(Vector2.ZERO)
	check(last.dead and not last.gate_stunned and last.player.visible and last.life_fx.texture==last.SOUL,"death takes priority over glitch")
	check(last.trail_age>=last.TRAIL_DURATION,"death clears haste")
	last.queue_free()
