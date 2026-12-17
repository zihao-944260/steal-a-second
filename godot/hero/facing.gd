@tool
extends RefCounted

# Screen-space directions, clockwise from +X. All eight sources share a foot pivot.
const FRAMES = [
	preload("res://hero/east.png"),
	preload("res://hero/southeast.png"),
	preload("res://hero/south.png"),
	preload("res://hero/southwest.png"),
	preload("res://hero/west.png"),
	preload("res://hero/northwest.png"),
	preload("res://hero/north.png"),
	preload("res://hero/northeast.png")
]
const SOUTH = 2

# Melee hit offset. Only the first two swings also use it for the visual arc.
static func slash_offset(direction: Vector2, stage: int) -> Vector2:
	return direction*5.0 if stage<2 else Vector2.ZERO

static func index(direction: Vector2) -> int:
	return posmod(roundi(direction.angle() / (PI/4)), 8)

static func paint(canvas: CanvasItem, facing: int, feet: Vector2, size: int):
	var pivot := Vector2(size/2.0, size*0.9).round()
	canvas.draw_texture_rect(FRAMES[facing], Rect2(feet-pivot,Vector2.ONE*size),false)

const WALK = preload("res://hero/walk.png")
const ATTACK = preload("res://hero/attack.png")
const STRIKES = [ATTACK,preload("res://hero/rising.png"),preload("res://hero/cleave.png")]
const COMBO = preload("res://fx/sword-combo.png")

static func pose(canvas: CanvasItem, sheet: Texture2D, row: int, col: int, feet := Vector2.ZERO, scale := 0.425):
	var src := Rect2(col*96,row*72,96,72)
	var dst := Rect2(feet-Vector2(64,84)*scale,Vector2(128,96)*scale)
	canvas.draw_texture_rect_region(sheet,dst,src)
