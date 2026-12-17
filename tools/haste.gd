extends SceneTree
# Adapted from PixelFX status/haste (Patch / Hugo Duprez, MIT).
# Capture the raised sword immediately before the third swing blinks.
# The same imported texture, pose scale and foot pivot are used in Facing.pose.
const COLORS = ["4c25ab","773ae4","5b6cff","5eb0ff","a3dcff","ccf6ff","ffffff"]

func _initialize():
	var base := OS.get_cmdline_user_args()[0]
	var raw: Image = load("res://hero/cleave.png").get_image()
	var atlas := Image.create(768,384,false,Image.FORMAT_RGBA8)
	for row in 8:
		var sprite := raw.get_region(Rect2i(96,row*72,96,72))
		sprite.resize(54,41,Image.INTERPOLATE_NEAREST)
		for y in range(1,40):
			for x in range(1,53):
				var p := sprite.get_pixel(x,y)
				var outline := false
				if p.a<0.45:
					for off in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
						if sprite.get_pixel(x+off.x,y+off.y).a>=0.45:
							outline = true
					if not outline:
						continue
				for ghost in 3:
					for phase in 4:
						var idx := 4-ghost
						var alpha := 1.0
						if outline:
							if ghost==2 and (x+y)%2==1: continue
							idx += 1
						else:
							if ghost==2: continue
							if (y+phase)%(3+ghost)!=0:
								idx -= 2
								alpha = 0.56 if ghost==0 else 0.25
							idx += -1 if p.get_luminance()<0.24 else (1 if p.get_luminance()>0.66 else 0)
						atlas.set_pixel((ghost*4+phase)*64+x,row*48+y,Color(Color(COLORS[idx]),alpha))
	quit(atlas.save_png(base+"/haste.png"))
