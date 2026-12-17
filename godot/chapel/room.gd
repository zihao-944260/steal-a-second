extends Node2D

const Facing = preload("res://hero/facing.gd")
const Foe = preload("res://chapel/foe.gd")
const Controls = preload("res://chapel/controls.gd")
const Effects = preload("res://chapel/effects.gd")
const STEP = 4
const WORLD := Vector2(672,378)
const SPAWNS = [Vector2(271,193),Vector2(211,193),Vector2(401,193),Vector2(460,193),
	Vector2(336,260),Vector2(333,314),Vector2(191,192),Vector2(504,195)]
@onready var player: CharacterBody2D = $Actors/Player
@onready var gates := [$Actors/North,$Actors/East,$Actors/South]
var ray := PhysicsRayQueryParameters2D.create(Vector2.ZERO,Vector2.ZERO,1)
var grid := AStarGrid2D.new()
var controls := Controls.new()
var effects := Effects.new()
var enemies := []
var bullets := []
var spare := []
const DROP_REVEAL := 0.30
var pickups := []
var sparks := []
var opened := false
var paused := false
var dead := false
const SCANNER = preload("res://fx/scanner.png")
const SOUL = preload("res://fx/soul-rise.png")
const GLITCH = preload("res://fx/glitch.png")
const GLITCH_NORTH = preload("res://fx/glitch-north.png")
const GLITCH_FRAMES := 12
var gate_contact: StaticBody2D
var gate_time := 0.0
var gate_stunned := false
const LIFE_FRAMES = 48
const LIFE_FPS = 30.0
var life_fx := Sprite2D.new()
var life_time := 0.0
var restarting := false
const MAX_HP := 10
var hp := MAX_HP
var hp_after_hit := MAX_HP
var gold := 0
const XP_PER_LEVEL := 4
const LEVEL_IMMUNITY := 0.5
var xp := 0
var level := 1
var level_age := 1.6
var hit_age := 0.5
var hit_side := 1.0
var hit_material := ShaderMaterial.new()
var immune := 0.0
var recoil := Vector2.ZERO
const INTERVAL = [0.32,0.36,0.52]
const STARTUP = [0.10,0.10,0.18]
const REACH = [32,34,40]
var chain := 0
var stage := 0
var chain_left := 0.0
var recovery := 0.0
var windup := 0.0
var follow := 0.0
const HASTE = preload("res://hero/haste.png")
const DASH_RANGE = 24.0
const TRAIL_SPACING := 6.0
const TRAIL_DURATION = 0.34
const TRAIL_STAGGER := 0.12
var blink_pending := false
var trail_age := TRAIL_DURATION
var trail_start := Vector2.ZERO
var trail_delta := Vector2.ZERO
var trail_row := 0
var heading := Vector2.DOWN
var stop_time := 0.0
var shake := 0.0
var kick := Vector2.ZERO
var impacts := []
var glow := 0.0
var view := Transform2D.IDENTITY

func _ready():
	# Keep the HUD and touch input in the original 444 x 250 canvas.
	$Landscape.scale = WORLD / $Landscape.texture.get_size()
	view = Transform2D.IDENTITY.scaled(get_viewport_rect().size / WORLD)
	get_viewport().canvas_transform = view
	ray.hit_from_inside = true
	grid.region = Rect2i(Vector2i.ZERO,Vector2i((WORLD / STEP).ceil()))
	grid.cell_size = Vector2.ONE * STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	rebuild()
	hit_material.shader = preload("res://chapel/hit_flash.gdshader")
	player.material = hit_material
	var kinds := range(Foe.CREATURES.size())
	while kinds.size()<SPAWNS.size():
		kinds.append(randi_range(0,Foe.CREATURES.size()-1))
	kinds.shuffle()
	# Assign each species one skill for the room, keeping both attacks in play.
	var skills := [0,0,1,1]
	skills.shuffle()
	for index in SPAWNS.size():
		var enemy := Foe.new()
		enemy.spawn(index,SPAWNS[index],kinds[index],skills[kinds[index]])
		$Actors.add_child(enemy)
		enemies.append(enemy)
	effects.world = self
	add_child(effects)
	var hud := CanvasLayer.new()
	add_child(hud)
	controls.world = self
	hud.add_child(controls)
	life_fx.centered = false
	life_fx.hframes = 8
	life_fx.z_index = 3
	add_child(life_fx)
	play_life_fx()
	effects.z_index = 2
	controls.z_index = 3
	print("ROOM 01 | LOCKED | ",enemies.size())

func play_life_fx():
	life_fx.vframes = 6
	life_time = 0.0
	life_fx.texture = SOUL if dead else SCANNER
	life_fx.offset = -Vector2(48,126) if dead else -Vector2(42,58)
	life_fx.position = player.position.round()
	life_fx.frame = 0
	life_fx.show()

func release_gate():
	gate_contact = null
	if gate_stunned:
		gate_stunned = false
		player.show()
		life_fx.hide()

func touch_gate(hit: KinematicCollision2D):
	if opened or hit == null or gate_stunned:
		return
	var gate := hit.get_collider()
	if gate not in gates or gate == gate_contact:
		return
	gate_contact = gate
	gate_stunned = true
	player.velocity = Vector2.ZERO
	recoil = Vector2.ZERO
	chain = 0
	chain_left = 0.0
	windup = 0.0
	follow = 0.0
	blink_pending = false
	controls.attack_buffer = 0.0
	player.walking = false
	player.swing_time = 1.0
	# Glitch already contains the swordsman. Replace the live pose for this burst.
	player.hide()
	life_time = 0.0
	life_fx.frame = 0
	life_fx.vframes = 2
	life_fx.texture = GLITCH_NORTH if player.position.y>gate_contact.position.y else GLITCH
	life_fx.offset = -Vector2(44,54)
	life_fx.position = player.position.round()
	life_fx.show()

func advance_life_fx(delta: float):
	if not life_fx.visible:
		return
	life_time += delta
	life_fx.position = player.position.round()
	var index := int(life_time*LIFE_FPS + 0.0001)
	if dead:
		player.modulate.a = 1.0-smoothstep(0.18,0.62,life_time)
	if gate_stunned and index >= GLITCH_FRAMES:
		gate_stunned = false
		player.show()
		life_fx.hide()
		return
	if index < LIFE_FRAMES:
		life_fx.frame = index
	else:
		life_fx.hide()
		if dead:
			controls.show()
			controls.queue_redraw()

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and is_node_ready():
		controls.reset()
		paused = not dead
		controls.queue_redraw()

func resume():
	paused = false
	controls.reset()
	controls.queue_redraw()

func restart():
	if not restarting:
		restarting = true
		get_tree().call_deferred("reload_current_scene")

func rebuild():
	grid.fill_solid_region(grid.region,true)
	# Rasterize the same cliff outlines as the foot collider, with room for its radius.
	for edge in $Cliffs.get_children():
		var hole: bool = edge != $Cliffs/Rim
		for polygon in Geometry2D.offset_polygon(edge.polygon,5.1 if hole else -5.1):
			for row in grid.region.size.y:
				var y := row * STEP
				var cuts := PackedFloat32Array()
				var a: Vector2 = polygon[-1]
				for b: Vector2 in polygon:
					if (a.y>y) != (b.y>y):
						cuts.append(a.x+(y-a.y)*(b.x-a.x)/(b.y-a.y))
					a = b
				cuts.sort()
				for i in range(0,cuts.size(),2):
					var left := ceili(cuts[i]/STEP)
					var right := floori(cuts[i+1]/STEP)
					if right>=left:
						grid.fill_solid_region(Rect2i(left,row,right-left+1,1),hole)
	for body in gates:
		var hit: CollisionShape2D = body.get_node("CollisionShape2D")
		if hit.disabled:
			continue
		var size: Vector2 = hit.shape.size
		var rect := Rect2(hit.global_position-size/2,size).grow(5.5)
		var start := Vector2i((rect.position/STEP).ceil())
		var end := Vector2i((rect.end/STEP).floor())
		grid.fill_solid_region(Rect2i(start,end-start+Vector2i.ONE),true)

# A foot touching a cliff can round onto a solid cell. Avoid a full partial-path search.
func walkable_cell(point: Vector2) -> Vector2i:
	var center := Vector2i((point/STEP).round()).clamp(Vector2i.ZERO,grid.region.end-Vector2i.ONE)
	if not grid.is_point_solid(center):
		return center
	var nearest := INF
	var best := center
	for x in range(center.x-2,center.x+3):
		for y in range(center.y-2,center.y+3):
			var cell := Vector2i(x,y)
			var distance := point.distance_squared_to(Vector2(cell)*STEP)
			if distance < nearest and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
				nearest = distance
				best = cell
	return best

func route_from(origin: Vector2,point: Vector2):
	var start := walkable_cell(origin)
	var end := walkable_cell(point)
	var route := grid.get_point_path(start,end,true)
	if route.size()>1 and origin.distance_to(route[0])<2.9:
		route.remove_at(0)
	return route

func blocked(a:Vector2,b:Vector2) -> bool:
	ray.from = a
	ray.to = b
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func nearest_ahead():
	# Facing follows the eight-way stick and survives release and knockback.
	var result = null
	var best := INF
	for foe in enemies:
		var offset: Vector2 = foe.position-player.position
		var d := offset.length_squared()
		if d>=best or offset.is_zero_approx() or Facing.index(offset)!=player.facing:
			continue
		if blocked(player.position,foe.position):
			continue
		result = foe
		best = d
	return result

const SHOT_SPEED := 64.0

func fire(pos: Vector2,aim: Vector2,hostile: bool, stroke := 0, excluded := [], projectile := 0,
		ground_offset := Vector2.ZERO, aim_distance := 0.0):
	if bullets.size()>=180:
		return
	if hostile and bullets.size()>=150 and bullets.filter(func(b): return b.hostile).size()>=150:
		return
	var shot: Dictionary = {} if spare.is_empty() else spare.pop_back()
	shot.pos = pos
	shot.velocity = aim*(SHOT_SPEED if hostile else 222)
	shot.direction = aim
	shot.ground_offset = ground_offset
	shot.ground_pos = pos+ground_offset
	shot.aim_distance = aim_distance
	shot.hostile = hostile
	shot.stroke = stroke
	shot.excluded = excluded
	shot.angle = aim.angle()
	shot.projectile = projectile
	shot.time = 0.0
	bullets.append(shot)

func hurt(origin:Vector2):
	if immune>0 or dead or opened:
		return
	hp -= 1
	hp_after_hit = hp
	if hp>0:
		hit_age = 0.0
		hit_side = -1.0 if origin.x < player.position.x else 1.0
		hit_material.set_shader_parameter("elapsed",hit_age)
	immune = 0.8
	recoil = origin.direction_to(player.position)*24
	if hp<=0:
		dead = true
		release_gate()
		controls.reset()
		controls.hide()
		effects.hide()
		trail_age = TRAIL_DURATION
		queue_redraw()
		get_viewport().canvas_transform = view
		player.rest_for_soul()
		play_life_fx()
		print("DEFEAT")

func gain_xp():
	xp += 1
	if xp >= XP_PER_LEVEL:
		xp -= XP_PER_LEVEL
		level += 1
		level_age = 0.0
		immune = maxf(immune,LEVEL_IMMUNITY)

func hit(foe,damage:int):
	foe.hp -= damage
	foe.flash = 0.1
	if foe.hp<=0:
		gain_xp()
		pickups.append({"pos":foe.position,"kind":randi_range(0,2),"age":0.0})
		enemies.erase(foe)
		foe.queue_free()

func unlock():
	opened = true
	release_gate()
	glow = 0.6
	for gate in gates:
		gate.hide()
		gate.get_node("CollisionShape2D").disabled = true
	rebuild()
	for i in range(bullets.size()-1,-1,-1):
		if bullets[i].hostile:
			spare.append(bullets.pop_at(i))
	print("ROOM 01 | CLEARED")

func tick_shots(dt):
	for i in range(bullets.size()-1,-1,-1):
		var shot = bullets[i]
		var a: Vector2 = shot.pos
		var b: Vector2 = a+shot.velocity*dt
		shot.time += dt
		var spent: bool = shot.time>=5 or shot.velocity.length()*shot.time>=1000
		if not spent and shot.hostile:
			# Terrain uses the ground projection. A flying monster's muzzle may be
			# above the bridge rail even when the entire firing lane is clear.
			var travel: float = SHOT_SPEED*shot.time
			var ground := b
			if travel<shot.aim_distance:
				ground += shot.ground_offset*(1.0-travel/shot.aim_distance)
			spent = blocked(shot.ground_pos,ground)
			shot.ground_pos = ground
			if not spent:
				# Sweep the visible core, including its previous tip. Never hit behind the muzzle.
				var length_px := minf(Effects.CORE_LENGTH[shot.projectile],maxf(0,travel-SHOT_SPEED*dt))
				var tail: Vector2 = a-shot.direction*length_px
				var closest := Geometry2D.get_closest_point_to_segment(player.position,tail,b)
				if closest.distance_squared_to(player.position)<=49:
					hurt(player.position-shot.direction*7)
					b = closest
					spent = true
		elif not spent:
			spent = blocked(a,b)
		if not spent and not shot.hostile:
			var forward: Vector2 = shot.velocity.normalized()
			var side := forward.orthogonal()
			for actor in enemies:
				if actor.get_instance_id() in shot.excluded:
					continue
				var lateral := clampf(side.dot(actor.position-a),-15,15)
				var shift := side*lateral-forward*14*pow(lateral/17.0,2)
				var contact := Geometry2D.get_closest_point_to_segment(actor.position,a+shift,b+shift)
				if contact.distance_squared_to(actor.position)<=49 and not blocked(a,actor.position):
					impact(actor,forward,shot.stroke,2,0.6)
					spent = true
					break
		if spent:
			sparks.append({"pos":b,"age":0.0})
			spare.append(bullets.pop_at(i))
		else:
			shot.pos = b
		if dead or (not opened and enemies.is_empty()):
			return

func tick_drops(dt):
	for drop in pickups.duplicate():
		drop.age += dt
		# Give point-blank drops a few visible frames before collection.
		if drop.age<DROP_REVEAL or (drop.kind==2 and hp>=MAX_HP):
			continue
		if drop.pos.distance_to(player.position)<120:
			drop.pos = drop.pos.move_toward(player.position,135*dt)
		elif drop.age>=6:
			var dest = gates[0].position
			for gate in gates:
				if drop.pos.distance_to(gate.position)<drop.pos.distance_to(dest):
					dest = gate.position
			drop.pos = drop.pos.move_toward(dest,10*dt)
		if drop.pos.distance_to(player.position)<7:
			match drop.kind:
				0: gain_xp()
				1: gold += 1
				2: hp = mini(MAX_HP,hp+2)
			pickups.erase(drop)

func move_player(dt:float):
	if gate_contact:
		# Require separation, not just a frame with no input, before another shock.
		var shape: RectangleShape2D = gate_contact.get_node("CollisionShape2D").shape
		var offset := player.position-gate_contact.position
		var nearest_point := offset.clamp(-shape.size/2,shape.size/2)
		if offset.distance_to(nearest_point)>$Actors/Player/CollisionShape2D.shape.radius+0.5:
			gate_contact = null
	if not gate_stunned:
		player.velocity = controls.axis * 96
		# Recoil displaces the player without turning the sprite.
		player.face(player.velocity)
		if recoil.length_squared()>0.001:
			var step := recoil.limit_length(160*dt)
			player.velocity = step/dt
			recoil -= step
		player.move_and_slide()
		player.advance_pose(dt,controls.axis != Vector2.ZERO and player.get_position_delta().length_squared()>0.001)
		for i in player.get_slide_collision_count():
			touch_gate(player.get_slide_collision(i))
	immune = maxf(0,immune-dt)
	if is_zero_approx(immune):
		immune = 0.0
	player.modulate = Color(1,1,1,0.7 if immune>0 and hit_age>=0.36 else 1.0)

func impact(foe, direction: Vector2, stroke: int, damage: int, force: float):
	var power: float = [1.0,0.85,1.5][stroke]*force
	impacts.append({"pos":foe.position+Vector2.UP*8,"direction":direction,"age":0.0,"power":power})
	var freeze: float = [0.065,0.045,0.11][stroke]*force
	if freeze > stop_time:
		stop_time = freeze
		shake = freeze+0.055
		kick = direction*power*2
	hit(foe,damage)
	foe.recoil = direction*11*power
	foe.stun = 0.12*power
	foe.refresh()

func strike(second := false):
	var contacts := []
	# Move the outer arc forward while keeping the close hit zone and sight line at the feet.
	var blade_offset := Facing.slash_offset(heading,stage)
	for foe in enemies.duplicate():
		var offset: Vector2 = foe.position-player.position
		if offset.distance_to(blade_offset)>REACH[stage] or (offset.length()>7 and heading.dot(offset.normalized())<0.35):
			continue
		if blocked(player.position,foe.position):
			continue
		contacts.append(foe.get_instance_id())
		impact(foe,heading,stage,[3,2,5][stage],1.0)
	# Only the finisher emits a wave. It passes through targets hit by the blade.
	if stage==2 and not second:
		fire(player.position,heading,false,stage,contacts)
	elif not contacts.is_empty() and stage==1 and not second:
		follow = 0.08

func blink():
	# Sweep the player's actual feet, so even a one-tick shift cannot tunnel.
	var distance := DASH_RANGE
	for foe in enemies:
		var offset: Vector2 = foe.position-player.position
		var along := offset.dot(heading)
		if along>0 and absf(offset.cross(heading))<14:
			distance = minf(distance,maxf(0,along-15))
	var start := player.position
	if distance>0:
		touch_gate(player.move_and_collide(heading*distance))
	# Record the actual sweep, including shortened and non-cardinal blinks.
	# Never reconstruct the origin from a snapped sprite direction.
	if player.position.is_equal_approx(start):
		return
	trail_start = start
	trail_delta = player.position-start
	trail_row = Facing.index(heading)
	trail_age = 0.0
	queue_redraw()

func tick_attack(dt: float):
	recovery = maxf(0,recovery-dt)
	chain_left = maxf(0,chain_left-dt)
	if chain_left<=0:
		chain = 0
	if gate_stunned:
		controls.attack_buffer = 0.0
		return
	if controls.attack_buffer>0 and recovery<=0:
		controls.attack_buffer = 0.0
		stage = chain%3
		chain = stage+1
		recovery = INTERVAL[stage]
		chain_left = recovery+0.52
		windup = STARTUP[stage]
		blink_pending = stage==2
		var target = nearest_ahead()
		heading = Vector2.RIGHT.rotated(player.facing*PI/4)
		if target != null:
			heading = player.position.direction_to(target.position)
		player.swing(heading,stage,0)
	elif windup>0:
		windup = maxf(0,windup-dt)
		if blink_pending and windup<=0.09:
			blink_pending = false
			blink()
			if gate_stunned:
				return
		if windup<0.0001:
			windup = 0.0
			player.swing(heading,stage,0.16)
			strike()
		else:
			player.swing_time = 0.16*(1.0-windup/STARTUP[stage])
	elif follow>0:
		follow = maxf(0,follow-dt)
		if follow<=0:
			strike(true)
	controls.attack_buffer = maxf(0,controls.attack_buffer-dt)

func fight(dt:float):
	tick_attack(dt)
	if stop_time<=0 and (opened or not enemies.is_empty()):
		for foe in enemies:
			foe.advance(self,dt)
			if dead:
				return
		tick_shots(dt)
	if not opened and enemies.is_empty():
		unlock()

func _exit_tree():
	get_viewport().canvas_transform = Transform2D.IDENTITY

func _physics_process(delta):
	if paused or restarting:
		return
	if dead:
		advance_life_fx(delta)
		return
	if shake>0:
		shake = maxf(0,shake-delta)
		var shift := kick*minf(1,shake*9)*cos(shake*110)
		get_viewport().canvas_transform = view.translated(shift.round())
	if stop_time>0:
		stop_time = maxf(0,stop_time-delta)
		return
	if not opened:
		gate_time = fmod(gate_time+delta,3.0)
		for gate in gates:
			gate.advance_grid(gate_time)
	for i in range(impacts.size()-1,-1,-1):
		impacts[i].age += delta
		if impacts[i].age>=0.18:
			impacts.remove_at(i)
	if trail_age<TRAIL_DURATION:
		trail_age += delta
		queue_redraw()
	if hit_age < 0.5:
		hit_age = minf(0.5,hit_age+delta)
		hit_material.set_shader_parameter("elapsed",hit_age)
	level_age = minf(1.6,level_age+delta)
	move_player(delta)
	fight(delta)
	if not dead:
		advance_life_fx(delta)
		tick_drops(delta)
	glow = maxf(0,glow-delta)
	for i in range(sparks.size()-1,-1,-1):
		sparks[i].age += delta
		if sparks[i].age>0.15:
			sparks.remove_at(i)
	controls.refresh()
	effects.queue_redraw()

func trail_count() -> int:
	return ceili(minf(trail_delta.length(),DASH_RANGE)/TRAIL_SPACING)

func trail_alpha(t: float) -> float:
	# Blink resolves in one physics tick. Age the takeoff poses first, as if
	# they had been left behind during the sweep. Shorter sweeps age less.
	var lag := (1.0-t)*trail_delta.length()/DASH_RANGE*TRAIL_STAGGER
	return (0.60+0.33*t)*(1.0-smoothstep(0.03,TRAIL_DURATION,trail_age+lag))

func draw_haste():
	var frame := int(trail_age*30)
	var count := trail_count()
	var lean := (Vector2.LEFT.rotated(trail_row*PI/4)*2).round()
	# The player occupies the endpoint. Keep the samples fixed in world space.
	for i in count:
		var t := float(i)/count
		var alpha := trail_alpha(float(i)/(count-1) if count>1 else 1.0)
		if alpha<=0.0:
			continue
		var at := (trail_start+trail_delta*t).round()+lean
		var band := 0 if i==count-1 else 1
		var phase := frame%(3+band)
		var src := Rect2((band*4+phase)*64,trail_row*48,54,41)
		draw_texture_rect_region(HASTE,Rect2(at-Vector2(27,36),src.size),src,Color(1,1,1,alpha))
	var speed_alpha := 1.0-smoothstep(0.04,0.18,trail_age)
	if speed_alpha<=0:
		return
	for i in 7:
		var t := fmod(i*0.37+frame*0.17,1.0)
		var base := trail_start-Vector2(0,4+i*4)
		var head := (base+trail_delta*t).round()
		var tail := (base+trail_delta*maxf(0,t-0.28)).round()
		draw_line(tail,head,Color(0.38,0.69,1,0.8*speed_alpha),1)
		draw_rect(Rect2(head,Vector2(2,1)),Color(0.88,1,1,speed_alpha))

func _draw():
	if trail_age<TRAIL_DURATION:
		draw_haste()
