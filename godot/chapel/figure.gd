@tool
extends PhysicsBody2D

const Facing = preload("res://hero/facing.gd")
# Cleave anchors in world pixels relative to the feet, including the pose lean.
# Rows run clockwise from east. The raised blade and descending edge are distinct.
const RAISED_BLADE = [
	Vector2(-6,-30), Vector2(-6,-32), Vector2(-1,-33), Vector2(6,-32),
	Vector2(6,-30), Vector2(7,-27), Vector2(-1,-28), Vector2(-7,-27)
]
const CLEAVE_EDGE = [
	Vector2(20,-4), Vector2(13,0), Vector2(-6,3), Vector2(-13,0),
	Vector2(-20,-4), Vector2(-19,-6), Vector2(-3,-19), Vector2(19,-6)
]
const CLEAVE_DEGREES = [-15,15,90,-15,15,30,90,-30]
var facing := Facing.SOUTH

# Advance on the room physics clock so pause and defeat freeze all action frames.
var stride := 0.0
var walking := false
var swing_row := Facing.SOUTH
var swing_stage := 0
var blade_offset := Vector2.ZERO
var swing_time := 1.0

func advance_pose(dt: float, moving: bool):
	walking = moving
	stride = fmod(stride+dt,0.4) if walking else 0.0
	swing_time += dt
	queue_redraw()

func swing(direction: Vector2, stage: int, time: float):
	swing_row = Facing.index(direction)
	swing_stage = stage
	blade_offset = Facing.slash_offset(direction,stage)
	swing_time = time
	queue_redraw()

func rest_for_soul():
	# Match the silhouette used to bake Soul rise, even if killed mid-swing.
	facing = Facing.SOUTH
	walking = false
	swing_time = 1.0
	modulate = Color.WHITE
	queue_redraw()

func draw_hero():
	if swing_time < [0.36,0.38,0.47][swing_stage]:
		var recovery_at: float = [0.26,0.29,0.35][swing_stage]
		var col := 0 if swing_time<0.06 else (1 if swing_time<0.16 else (2 if swing_time<recovery_at else 3))
		# Visual weight transfer only: the foot collider remains under joystick control.
		var axis := Vector2.RIGHT.rotated(swing_row*PI/4)
		var reach := 4 if swing_stage==2 else 3
		var lean := axis*float([0,-2,reach,1][col])
		Facing.pose(self,Facing.STRIKES[swing_stage],swing_row,col,lean.round())
	elif walking:
		Facing.pose(self,Facing.WALK,facing,int(stride*10)%4)
	else:
		Facing.pose(self,Facing.ATTACK,facing,0)
	var fx_frame := int(swing_time*25+0.0001)
	if fx_frame >= 12:
		return
	var src := Rect2(fx_frame*80,swing_stage*80,80,80)
	if swing_stage==2:
		draw_cleave(src,fx_frame)
	else:
		draw_set_transform(Vector2(0,-10)+blade_offset,swing_row*PI/4)
		draw_texture_rect_region(Facing.COMBO,Rect2(-40,-40,80,80),src)
	draw_set_transform(Vector2.ZERO)

func draw_cleave(src: Rect2, frame_index: int):
	# The first two samples are residual sparks from the preceding strike.
	if frame_index<2:
		return
	if frame_index<4:
		var spark := Vector2(34,31) if frame_index==2 else Vector2(37,30)
		draw_texture_rect_region(Facing.COMBO,Rect2(RAISED_BLADE[swing_row]-spark,src.size),src)
		return
	draw_set_transform_matrix(cleave_transform(swing_row))
	draw_texture_rect_region(Facing.COMBO,Rect2(-40,-40,80,80),src)

static func cleave_transform(row: int) -> Transform2D:
	# Mirror the west and north poses so the arc follows the sword hand.
	var scale_x := -1 if row>=3 and row<=6 else 1
	return Transform2D(deg_to_rad(CLEAVE_DEGREES[row]),Vector2(scale_x,1),0,CLEAVE_EDGE[row])

func face(direction: Vector2):
	if direction.is_zero_approx():
		return
	var next := Facing.index(direction)
	if next != facing:
		facing = next
		queue_redraw()

@export var kind := ""
var frame := 0

const GRID = preload("res://fx/laser-grid.png")

func advance_grid(time: float):
	var next := int(time*40/3.0)%40
	if next != frame:
		frame = next
		queue_redraw()

func b(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))

func _draw():
	match kind:
		"seal":
			# The posts are 48 texture pixels apart after import. Match the 40-unit collider.
			var src := Rect2(frame%8*64,frame/8*42,64,42)
			draw_texture_rect_region(GRID,Rect2(Vector2(-32,-38)*5/6,Vector2(64,42)*5/6),src)
		"hero":
			b(-8,-2,16,5,"111126aa")
			draw_hero()
