extends Node2D

const STICK = Vector2(46,192)
const STICK_RADIUS = 33
# Positions are in HUD coordinates, independent of world zoom and device DPR.
const LEFT_ZONE := Rect2(0,0,222,250)
const MAX_FOLLOW := 96.0
const THUMB_TRAVEL := 17.0
const DEAD_ZONE := 5.0
const STICK_MIN := Vector2(34,78)
const STICK_MAX := Vector2(188,216)
const ATTACK = Vector2(398,199)
const ATTACK_RADIUS = 32
const REPLAY = Rect2(174,143,96,23)
const FONT = {
	"0":"75557","1":"26227","2":"71747","3":"71717","4":"55711",
	"5":"74717","6":"74757","7":"71111","8":"75757","9":"75717",
	"A":"25755","C":"74447","D":"65556","E":"74647","F":"74644",
	"G":"74557","H":"55755","I":"72227","K":"55655","L":"44447",
	"M":"57755","N":"57775","O":"75557","P":"75744","R":"75655",
	"S":"74717","T":"72222","U":"55557","V":"55552","X":"55255",
	"Y":"55222","/":"11244"," ":"00000"
}

# Native 444 × 250 HUD. The atlas contains the fixed art, digit masks,
# the four combo states, then a 4 × 4 sheet of jade fragments.
const HIT_FPS := 30
const HIT_END := 15
const HUD = preload("res://chapel/hud.png")
const CREAM = Color("fff6d5")
const FADED = Color(1,1,1,0.28)
const HEALTH_CELL = Rect2(112,48,10,7)
const GLINT_CELL = Rect2(112,57,10,7)
const XP_CELL = Rect2(128,48,9,4)
const PORTRAIT = Rect2(208,45,42,41)
const PENNANT = Rect2(202,0,40,38)
const STICK_BASE = Rect2(0,48,69,69)
const STICK_CAP = Rect2(72,52,33,33)

var finger := -1
var stick_center := STICK
var thumb := Vector2.ZERO
var stick_anchor := STICK
var stick_start := STICK
var axis := Vector2.ZERO
var world
var attack_buffer := 0.0
var last_display := []

# Fade only the control under the player, keeping the status readable.
var stick_covered := false
var attack_covered := false

func _process(_delta):
	var foot: Vector2 = world.player.get_global_transform_with_canvas().origin
	var left := foot.distance_to(stick_center)<44
	var right := foot.distance_to(ATTACK)<44
	if left != stick_covered or right != attack_covered:
		stick_covered = left
		attack_covered = right
		queue_redraw()

func refresh():
	var display := [axis,stick_center,thumb,world.hp,world.level,world.xp,world.gold,world.enemies.size(),world.chain,
		world.paused,world.dead,world.opened,world.recovery,world.windup>0,attack_buffer>0,
		int(world.hit_age*HIT_FPS),world.hp_after_hit]
	if display != last_display:
		last_display = display
		queue_redraw()

func reset():
	attack_buffer = 0.0
	release_stick()
	queue_redraw()

func release_stick():
	finger = -1
	axis = Vector2.ZERO
	thumb = Vector2.ZERO
	stick_center = STICK
	stick_anchor = STICK
	stick_start = STICK

func steer(point: Vector2):
	var diff := point-stick_anchor
	thumb = diff.limit_length(THUMB_TRAVEL)
	axis = Vector2.ZERO if diff.length()<DEAD_ZONE else Vector2.RIGHT.rotated(snappedf(diff.angle(),PI/4))
	if finger != -1:
		# Track the unclamped finger separately so a reversal works even at a screen edge.
		stick_anchor = point-thumb
		stick_center = stick_start+(stick_anchor.clamp(STICK_MIN,STICK_MAX)-stick_start).limit_length(MAX_FOLLOW)
	queue_redraw()

func press(id: int,point: Vector2):
	if not visible:
		return
	if world.paused:
		world.resume()
		return
	if world.dead or world.opened:
		if (world.dead and REPLAY.has_point(point)) or (world.opened and point.y<24 and abs(point.x-222)<52):
			world.restart()
			return
		if world.dead:
			return
	if LEFT_ZONE.has_point(point):
		if finger==-1:
			finger = id
			# A touch outside the visible stick starts neutral until the finger slides.
			if point.distance_to(stick_center)>STICK_RADIUS:
				stick_anchor = point
				stick_start = point.clamp(STICK_MIN,STICK_MAX)
			steer(point)
		return
	if world.gate_stunned:
		return
	if point.distance_to(ATTACK)<=ATTACK_RADIUS:
		attack_buffer = 0.18

func _input(e):
	if not visible:
		return
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
		var id = e.index if e is InputEventScreenTouch else -2
		if e.pressed:
			press(id,e.position)
		elif id==finger:
			release_stick()
			queue_redraw()
	elif e is InputEventScreenDrag and e.index==finger:
		steer(e.position)
	elif e is InputEventMouseMotion and finger==-2:
		steer(e.position)
	elif e is InputEventKey and not e.echo:
		if e.pressed and world.paused:
			world.resume()
		elif world.gate_stunned:
			return
		elif e.pressed and e.keycode==KEY_SPACE and not world.dead:
			attack_buffer = 0.18
		elif e.pressed and e.keycode==KEY_R and (world.dead or world.opened):
			world.restart()

func label(word:String,x:int,y:int,c="fff1d3",k=1):
	for letter in word:
		for row in 5:
			for bit in 3:
				if int(FONT[letter][row]) & (4>>bit):
					draw_rect(Rect2(x+bit*k,y+row*k,k,k),Color(c))
		x += 4*k

func blit(source: Rect2, at: Vector2, tint := Color.WHITE):
	draw_texture_rect_region(HUD,Rect2(at,source.size),source,tint)

func number(value: int, at: Vector2, color := CREAM, digits := 1):
	for ch in str(value).pad_zeros(digits):
		blit(Rect2(112+int(ch)*8,86,7,9),at-Vector2.ONE,color)
		at.x += 6

func draw_status():
	var hp: int = world.hp
	var hit_frame := int(world.hit_age*HIT_FPS) if hp==world.hp_after_hit and hp>0 else HIT_END
	var dy: int = [1,-1,1][hit_frame] if hit_frame<3 else 0
	blit(Rect2(0,0,166,25),Vector2(0,dy))
	blit(Rect2(0,25,166,14),Vector2(0,25))
	if dy<0:
		blit(Rect2(0,24,166,1),Vector2(0,24))
	for i in hp:
		var shine := hit_frame>=2 and hit_frame<=10 and i==hp+1-hit_frame
		blit(GLINT_CELL if shine else HEALTH_CELL,Vector2(41+8*i,15+dy))
	if hit_frame<HIT_END:
		# The first empty cell is the point of impact. Drain its white mask,
		# then let the remaining fragments finish without covering healed HP.
		var cell := Vector2(41+8*hp,15+dy)
		var remaining := clampi(11-hit_frame,0,7)
		var tint := CREAM if hit_frame<2 else Color("ff9473" if hit_frame<5 else "e0462f")
		blit(Rect2(112+12*remaining,68,10,7),cell,tint)
		var tile := Vector2(hit_frame%4,hit_frame >> 2)*64
		blit(Rect2(tile+Vector2(0,192),Vector2(64,64)),cell-Vector2(27,29))
	var x := 134 if hp>=10 else 135
	number(hp,Vector2(x,17+dy),Color("ff8e6e") if hit_frame<8 else CREAM)
	x += 12 if hp>=10 else 6
	blit(Rect2(197,86,7,9),Vector2(x-1,16+dy))
	number(world.MAX_HP,Vector2(x+6,17+dy),Color("f1d39b"))
	number(world.level,Vector2(58,27))
	for i in world.xp:
		blit(XP_CELL,Vector2(69+i*10,29))
	number(world.gold,Vector2(131,28),Color("edba65"),2)
	blit(PORTRAIT,Vector2(4,4))
	if not world.opened:
		blit(PENNANT,PENNANT.position)
		number(world.enemies.size(),Vector2(223,19))

func draw_attack():
	var active: bool = world.windup>0 or attack_buffer>0
	var center := ATTACK+Vector2.DOWN if active else ATTACK
	var tint := Color(1.3,1.18,1.08) if active else Color.WHITE
	if attack_covered:
		tint.a = FADED.a
	blit(Rect2(world.chain*64,128,64,64),center-Vector2(32,32),tint)
	if world.recovery>0:
		var ready: float = 1.0-world.recovery/world.INTERVAL[world.stage]
		draw_arc(center,29,-PI/2,TAU*ready-PI/2,48,Color(1,0.92,0.65,tint.a),1)

func _draw():
	if not world:
		return
	draw_status()
	if not world.dead:
		var tint := FADED if stick_covered else Color.WHITE
		blit(STICK_BASE,stick_center.round()-Vector2(34,35),tint)
		blit(STICK_CAP,(stick_center+thumb).round()-Vector2(16,16),tint)
		draw_attack()
	if world.dead or world.paused:
		draw_rect(Rect2(0,0,444,250),Color("090924ad"))
		draw_rect(Rect2(151,91,142,85),Color("1b1934"))
		draw_rect(Rect2(151,91,142,85),Color("cd9868"),false,2)
		label("PAUSED" if world.paused else "DEFEAT",187,110,"ffcd88",3)
		draw_rect(REPLAY,Color("ffbf65"))
		label("RESUME" if world.paused else "RETRY",200,150,"2b2037",2)
	elif world.opened:
		draw_rect(Rect2(170,1,104,20),Color("163237"))
		label("CLEAR / RETRY",172,6,"8ffed7",2)
