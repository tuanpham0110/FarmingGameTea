extends SceneTree
const Farm = preload("res://scripts/farm.gd")
const Saves = preload("res://scripts/saves.gd")
var bad := 0
func verify(ok:bool):
	if not ok:
		bad += 1
		push_error("Migration failed")
func _init():
	for name in ["busy","land"]:
		var f = Farm.new()
		var s = Saves.new("user://upgrade_"+name+".sav")
		var original = FileAccess.get_file_as_bytes("res://tests/fixtures/v1_"+name+".sav")
		var old = bytes_to_var(original.slice(32))
		var file = FileAccess.open(s.path,FileAccess.WRITE)
		file.store_buffer(original)
		file.close()
		verify(old.version==1 and s.restore(f))
		verify(FileAccess.get_file_as_bytes(s.path+".v1-"+original.slice(0,32).hex_encode().left(16))==original)
		verify(f.d.version==3 and f.invited() and not f.d.fair.active and f.ops.held()==0)
		for key in ["rows","cash","ledger","time","day","water","bag","owned","machine","player"]:
			verify(f.d[key]==old[key])
		if name=="busy":
			verify(is_equal_approx(f.remaining(),25))
			f.advance(25.1)
			verify(s.save(f) and s.restore(f))
			verify(f.join() and f.collect()=="ok" and f.collect()!="ok" and f.amount("packs")==8)
			verify(f.unit(f.d.bag.back())==10000 and s.save(f))
			var tray = old.duplicate(true)
			tray.time = tray.machine.due
			var data = var_to_bytes(tray)
			var copy = FileAccess.open(s.path,FileAccess.WRITE)
			copy.store_buffer(s.digest(data))
			copy.store_buffer(data)
			copy.close()
			verify(s.restore(f) and f.remaining()==0 and f.collect()=="ok" and f.collect()!="ok")
		else:
			verify(f.d.rows.size()==9 and f.d.cash==8000)
		old.rows[0].erase("picked")
		old.owned = {}
		old.machine = {}
		old.rows.resize(6)
		verify(s.migrate(old).fair.manual)
	print("Migration failures: ",bad)
	quit(bad)
