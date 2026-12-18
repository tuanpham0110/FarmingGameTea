extends SceneTree
const Farm = preload("res://scripts/farm.gd")
const Saves = preload("res://scripts/saves.gd")
var bad = 0
func check(ok):
	if not ok:
		bad += 1
		push_error("Legacy")
func _init():
	for name in ["busy","order","tray"]:
		var s = Saves.new("user://v2_"+name+".sav")
		var data = FileAccess.get_file_as_bytes("res://tests/fixtures/v2_"+name+".sav")
		var old = bytes_to_var(data.slice(32))
		var copy = FileAccess.open(s.path,FileAccess.WRITE)
		copy.store_buffer(data)
		copy.close()
		var f = Farm.new()
		check(old.version==2 and s.restore(f) and f.d.version==3 and f.ops.held()==0)
		for key in old:
			if key!="version": check(f.d[key]==old[key])
		check(s.save(f) and FileAccess.get_file_as_bytes(s.path+".v2-"+data.slice(0,32).hex_encode().left(16))==data)
		if name=="busy":
			check(is_equal_approx(f.remaining(),25))
			f.advance(26)
		if name!="order":
			check(f.collect()=="ok" and f.collect()!="ok")
		else:
			check(f.d.fair.quest.paid and not f.deliver())
	print("Legacy errors ",bad)
	quit(bad)
