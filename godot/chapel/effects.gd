extends Node2D

var world
const WAVE = preload("res://fx/sword-wave.png")
const LEVEL_UP = preload("res://fx/level-up.png")
const HIT_FLASH = preload("res://fx/hit-flash.png")
const SHOTS = [preload("res://fx/plasma-shot.png"),preload("res://fx/laser-bolt.png")]
const SHOT_SIZE = [Vector2(144,60),Vector2(128,32)]
# PixelFX continuous streaks are 63 and 40 source pixels at half horizontal scale.
const CORE_LENGTH = [31.5,20.0]
const SHOT_PIVOT = [Vector2(108,30),Vector2(108,16)]

func draw_feedback(foot: Vector2):
	if world.level_age < 1.6:
		var frame := int(world.level_age*20)
		var size := Vector2(176,138)
		var src := Rect2(Vector2(frame%8,frame/8)*size,size)
		draw_texture_rect_region(LEVEL_UP,Rect2(foot-Vector2(88,114),size),src)
	if world.hit_age < 0.5:
		var frame := int(world.hit_age*30)
		var size := Vector2(80,64)
		var src := Rect2(Vector2(frame%8,frame/8)*size,size)
		draw_set_transform(foot,0,Vector2(world.hit_side,1))
		draw_texture_rect_region(HIT_FLASH,Rect2(-Vector2(40,54),size),src)
		draw_set_transform(Vector2.ZERO)

# Loot kind order matches room.tick_drops: XP, gold, health. Anchors sit on the floor.
const LOOT = [preload("res://fx/crystal-shard.png"),preload("res://fx/coin-spin.png"),
	preload("res://fx/heart-pickup.png")]
const LOOT_SIZE = [Vector2(64,76),Vector2(56,56),Vector2(56,60)]
const LOOT_PIVOT = [Vector2(32,68),Vector2(28,48),Vector2(28,52)]
const LOOT_SCALE = [0.56,0.85,0.85]
const LOOT_FRAMES = [48,24,24]
const LOOT_FPS = [15,15,20]

func draw_loot(drop: Dictionary):
	var k: int = drop.kind
	var frame := int(drop.age*LOOT_FPS[k])%int(LOOT_FRAMES[k])
	var size: Vector2 = LOOT_SIZE[k]
	var src := Rect2(Vector2(frame%8,frame/8)*size,size)
	var dst := Rect2(drop.pos.round()-LOOT_PIVOT[k]*LOOT_SCALE[k],size*LOOT_SCALE[k])
	draw_texture_rect_region(LOOT[k],dst,src)

func _draw():
	for drop in world.pickups:
		draw_loot(drop)
	# Keep each projectile texture contiguous for canvas batching even when volleys overlap.
	for kind in 2:
		var size: Vector2 = SHOT_SIZE[kind]
		for shot in world.bullets:
			if not shot.hostile or shot.projectile != kind:
				continue
			var frame := int(shot.time*(15 if kind==0 else 16))%(12 if kind==0 else 8)
			var src := Rect2(Vector2(frame%8,frame/8)*size,size)
			# Reveal only the distance travelled from the animated muzzle.
			var trim := maxf(0,SHOT_PIVOT[kind].x-shot.time*world.SHOT_SPEED*2.0)
			src.position.x += trim
			src.size.x -= trim
			var offset: Vector2 = Vector2(trim,0)-SHOT_PIVOT[kind]
			draw_set_transform(shot.pos.round(),shot.angle,Vector2(0.50,0.70))
			draw_texture_rect_region(SHOTS[kind],Rect2(offset,src.size),src)
	for shot in world.bullets:
		if not shot.hostile:
			var frame := int(shot.time*24)%8
			var src := Rect2(frame*64,0,64,64)
			draw_set_transform(shot.pos.round(),shot.angle)
			draw_texture_rect_region(WAVE,Rect2(-32,-32,64,64),src)
	draw_set_transform(Vector2.ZERO)
	for s in world.sparks:
		for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_rect(Rect2(s.pos+v*s.age*45,Vector2(2,2)),Color("ffec9a"))
	var foot: Vector2 = world.player.position.round()
	draw_circle(foot,4,Color("171328"))
	draw_circle(foot,2,Color("fff8ba"))
	if world.glow>0:
		for gate in world.gates:
			draw_arc(gate.position,24-world.glow*30,0,TAU,24,Color(0.6,1,0.9,world.glow),2)
	for burst in world.impacts:
		var u: float = burst.age/0.18
		var center: Vector2 = burst.pos
		var power: float = burst.power
		if u<0.3:
			draw_circle(center,5*power*(1-u),Color("fff5cc"))
		for i in 9:
			var v: Vector2 = burst.direction.rotated(TAU*i/9)
			var d: float = (11+i%3*5)*power
			var a := center+v*d*u
			var end := a+v*d*0.6*(1-u)
			draw_line(a,end,Color("ffbc54") if i%2 else Color("fff8d9"),2 if u<0.5 else 1)
	draw_feedback(foot)
