extends SceneTree

# Sample the imported south-facing idle pose at its gameplay size and pivot.
func _initialize():
	var row := 6 if "--north" in OS.get_cmdline_user_args() else 2
	var image: Image = load("res://hero/attack.png").get_image().get_region(Rect2i(0,row*72,96,72))
	image.resize(54,41,Image.INTERPOLATE_NEAREST)
	for y in 41:
		for x in 54:
			if image.get_pixel(x,y).a < 0.45:
				image.set_pixel(x,y,Color.TRANSPARENT)
	var rect := image.get_used_rect()
	var pixels := []
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var color := image.get_pixel(x,y)
			pixels.append("#"+color.to_html(false) if color.a>0 else "")
	print(JSON.stringify({"w":rect.size.x,"h":rect.size.y,"x":rect.position.x-27,
		"y":rect.position.y-36,"pixels":pixels}))
	quit()
