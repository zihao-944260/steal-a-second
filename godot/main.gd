extends Node2D

# Five-bit rows keep the boot screen independent of host fonts.
const GLYPHS = {
	"S":[31,16,16,31,1,1,31], "T":[31,4,4,4,4,4,4],
	"E":[31,16,16,30,16,16,31], "A":[14,17,17,31,17,17,17],
	"L":[16,16,16,16,16,16,31], "C":[15,16,16,16,16,16,15],
	"O":[14,17,17,17,17,17,14], "N":[17,25,25,21,19,19,17],
	"D":[30,17,17,17,17,17,30], "R":[30,17,17,30,20,18,17],
	"U":[17,17,17,17,17,17,14], "M":[17,27,21,21,17,17,17],
	"0":[14,17,19,21,25,17,14], "1":[4,12,4,4,4,4,14]
}
var tick := 0
const MOUNTAIN = preload("res://chapel/room.tscn")
const LANDSCAPE = preload("res://pass/mountain.jpg")


func _ready() -> void:
	print("STEAL READY ", get_viewport_rect().size)

func _process(_delta: float) -> void:
	var frame := Time.get_ticks_msec() / 100
	if frame != tick:
		tick = frame
		queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if not event.pressed:
			return
		get_tree().change_scene_to_packed(MOUNTAIN)

func box(x, y, w, h, shade):
	draw_rect(Rect2(x,y,w,h), Color(shade))

func title(word: String, y: int, scale_px: int, shade: String):
	var x := 222 - (word.length() * 6 - 1) * scale_px / 2
	for letter in word:
		if GLYPHS.has(letter):
			for row in 7:
				for col in 5:
					if GLYPHS[letter][row] & (16 >> col):
						box(x+col*scale_px,y+row*scale_px,scale_px,scale_px,shade)
		x += 6*scale_px

func _draw() -> void:
	draw_texture_rect(LANDSCAPE,Rect2(0,0,444,250),false)
	box(0,0,444,250,"07132822")
	box(0,0,444,67,"091123a8")
	title("STEAL A SECOND",27,4,"904140")
	title("STEAL A SECOND",24,4,"ffe3a0")
	box(0,185,444,65,"09112380")
	box(151,194,142,34,"924244")
	box(151,191,142,33,"ffb754" if tick%14<10 else "ffcf73")
	title("START",201,2,"291d38")
