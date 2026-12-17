extends SceneTree

# Original sheet foot positions, measured in source pixels. Keep the lunge in the attack.
const POSES = {
	"rising": [[132,413,671,957],[260,530,801,1075,1355],220.0,[0,280,542,818,1094,1380]],
	"cleave": [[136,402,665,950],[275,555,830,1100,1374],225.0,[0,287,567,844,1109,1395]],
	"walk": [[157,428,696,965],[255,535,815,1095,1370],230.0],
	"attack": [[140,418,684,953],[252,522,791,1063,1340],209.0],
	"cast": [[150,420,688,956],[254,534,811,1087,1365],224.0],
}
const ROWS = [2,1,0,1,2,3,4,3]
const CELL = Vector2i(128,96)
const FOOT = Vector2i(64,84)

func _initialize():
	var base := OS.get_cmdline_user_args()[0]
	for action in POSES:
		if OS.get_cmdline_user_args().size()>1 and not action in OS.get_cmdline_user_args():
			continue
		var raw := Image.load_from_file(base+"/source/"+action+".png")
		var spec = POSES[action]
		var atlas := Image.create(512,768,false,Image.FORMAT_RGBA8)
		for d in 8:
			var row: int = ROWS[d]
			for f in 4:
				var center: int = spec[0][f]
				var floor_y: int = spec[1][row]
				var left := f*280
				var right := left+280
				if action=="attack":
					left = [0,280,560,861][f]
					right = [280,560,861,1122][f]
				var region := Rect2i(left,floor_y-244,right-left,262)
				if spec.size()>3:
					var cuts = spec[3]
					region = Rect2i(left,cuts[row],right-left,cuts[row+1]-cuts[row])
				var frame := raw.get_region(region)
				var zoom: float = 66.0/spec[2]
				frame.resize(roundi(region.size.x*zoom),roundi(region.size.y*zoom),Image.INTERPOLATE_LANCZOS)
				# Alpha scissor for low-opacity bleed across adjacent source cells.
				for y in frame.get_height():
					for x in frame.get_width():
						var pixel := frame.get_pixel(x,y)
						if pixel.a < 0.38:
							frame.set_pixel(x,y,Color(0,0,0,0))
				var offset := Vector2i(roundi((center-left)*zoom),roundi((floor_y-region.position.y)*zoom))
				if d in [3,4,5]:
					frame.flip_x()
					offset.x = frame.get_width()-offset.x
				var pos := FOOT-offset
				assert(pos.x>=0 and pos.y>=0 and pos.x+frame.get_width()<=128 and pos.y+frame.get_height()<=96)
				atlas.blit_rect(frame,Rect2i(Vector2i.ZERO,frame.get_size()),Vector2i(f*128,d*96)+pos)
		assert(atlas.get_pixel(42,9).a == 0.0)
		for cell in 32:
			var used := atlas.get_region(Rect2i(Vector2i(cell%4,cell/4)*CELL,CELL)).get_used_rect()
			assert(used.size.y > 45 and used.end.y <= 93)
		var err := atlas.save_png(base+"/"+action+".png")
		assert(err==OK)
		print(action," ",atlas.get_size())
	quit()
