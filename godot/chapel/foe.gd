extends CharacterBody2D

const CREATURES = [preload("res://fx/slime.png"),preload("res://fx/ghost.png"),
	preload("res://fx/eyeball.png"),preload("res://fx/flying-skull.png")]
const PIVOT = [Vector2(28,36),Vector2(24,45),Vector2(24,50),Vector2(24,60)]
const PERIOD = [1.8,2.4,3.2,2.4]
const BAR_Y = [-27,-30,-34,-38]
const SIZE_SCALE = [1.08,1.02,0.92,0.94]
enum Species { SLIME, GHOST, EYEBALL, SKULL }
var species := 0
var projectile := 0
var frame := 0
var ranged := false
const MELEE_RANGE := 52.0
const RANGED_RANGE := 96.0
var alerted := false
var home := Vector2.ZERO
const MAX_HP = 9
var hp := MAX_HP
var cooldown := 0.0
var recoil := Vector2.ZERO
var route := PackedVector2Array()
var repath := 0.0
var stun := 0.0
var flash := 0.0
var last_display := -1
var age := 0.0

func spawn(index: int, point: Vector2, kind: int, skill: int):
	position = point
	home = point
	species = kind
	projectile = skill
	age = randf()*PERIOD[kind]
	refresh()
	ranged = index%2 == 1
	cooldown = 0.8 + (index%4)*0.12
	alerted = false
	collision_layer = 4
	collision_mask = 1
	motion_mode = MOTION_MODE_FLOATING
	var hit := CollisionShape2D.new()
	hit.shape = CircleShape2D.new()
	hit.shape.radius = 5
	add_child(hit)

func advance(world, dt: float):
	age += dt
	flash = maxf(0,flash-dt)
	var target: Vector2 = world.player.position
	var radius := RANGED_RANGE if ranged else MELEE_RANGE
	var distance := position.distance_to(target)
	# Range and sight gate first contact only. Each foe keeps its own lock.
	var can_attack: bool = distance <= radius and not world.blocked(position,target)
	if can_attack:
		alerted = true
	var direction := Vector2.ZERO
	if alerted:
		if not can_attack or distance > (76 if ranged else 14):
			direction = chase_direction(world,target,dt)
		for other in world.enemies:
			if other != self and other.alerted:
				var away: Vector2 = position-other.position
				direction += away.normalized()*maxf(0,1-away.length()/20.0)*1.7
	velocity = direction.limit_length() * (21 if ranged else 30)
	stun = maxf(0,stun-dt)
	if stun>0:
		velocity = Vector2.ZERO
	if recoil.length_squared()>0.001:
		velocity = recoil.limit_length(175*dt)/dt
		recoil -= velocity*dt
	if not velocity.is_zero_approx():
		move_and_slide()
	if stun>0 or not alerted:
		refresh()
		return
	# Reserve the warning window until the target is visible and in range again.
	cooldown = maxf(0.0 if can_attack else 0.48,cooldown-dt)
	if can_attack and cooldown<=0 and position.distance_to(target)<=radius and not world.blocked(position,target):
		fire_volley(world,target)
		cooldown = 3.2 if ranged else 2.65
	if can_attack and distance<=10:
		world.hurt(position)
	refresh()

func muzzle_offset() -> Vector2:
	# Match the baked 24-frame PixelFX poses, before the half-size texture import.
	var phase := float(int(age*24.0/PERIOD[species])%24)/24.0
	var angle := phase*TAU
	var origin := Vector2.ZERO
	match species:
		Species.SLIME:
			var jump := clampf((phase*1.8-0.90)/0.54,0.0,1.0)
			origin.y = -8.0-24.0*4.0*jump*(1.0-jump)
		Species.GHOST:
			origin = Vector2(4*sin(angle),-28-3*sin(2*angle+0.8))
		Species.EYEBALL:
			origin = Vector2(1.5*sin(angle),-48-3*sin(2*angle+0.4))
		Species.SKULL:
			origin = Vector2(3*sin(angle),-32+3*sin(2*angle+0.5))
	return origin*(0.5*SIZE_SCALE[species])

func fire_volley(world, target: Vector2):
	var muzzle := position+muzzle_offset()
	var aim := muzzle.direction_to(target)
	if aim.is_zero_approx():
		aim = position.direction_to(target)
	for i in range(-2,3) if ranged else range(-1,2):
		var direction := aim.rotated(i*(0.21 if ranged else 0.38))
		world.fire(muzzle,direction,true,0,[],projectile,position-muzzle,muzzle.distance_to(target))

func chase_direction(world, target: Vector2, dt: float) -> Vector2:
	# A clear ray alone doesn't guarantee the feet will fit past bridge corners.
	if not test_move(global_transform,target-position):
		repath = 0.0
		return position.direction_to(target)
	repath -= dt
	if repath<=0:
		route = world.route_from(position,target)
		repath = 0.28
	while not route.is_empty() and position.distance_to(route[0])<2:
		route.remove_at(0)
	return Vector2.ZERO if route.is_empty() else position.direction_to(route[0])

func refresh():
	frame = int(age*24.0/PERIOD[species])%24
	var display := hp*256 + frame*4 + int(flash>0) + 2*int(alerted and cooldown<0.48)
	if display != last_display:
		last_display = display
		queue_redraw()

func _draw():
	var texture: Texture2D = CREATURES[species]
	var size := texture.get_size()/Vector2(8,3)
	var src := Rect2(Vector2(frame%8,frame/8)*size,size)
	var tint := Color.WHITE
	if flash>0:
		tint = Color(3.0,1.8,1.6)
	var scale_factor: float = SIZE_SCALE[species]
	draw_rect(Rect2(-7,-2,14,4),Color("10152790"))
	draw_texture_rect_region(texture,Rect2(-PIVOT[species]*scale_factor,size*scale_factor),src,tint)
	var y: int = BAR_Y[species]
	draw_rect(Rect2(-8,y,16,2),Color("251a35"))
	draw_rect(Rect2(-8,y,ceil(16.0*hp/MAX_HP),2),Color("ff735e"))
	if alerted and cooldown<0.48:
		draw_arc(Vector2.ZERO,10,-PI,PI,20,Color("ff9447"))
		draw_rect(Rect2(-1,y-6,2,4),Color("ffd576"))
