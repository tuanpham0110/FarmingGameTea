extends RefCounted

const Farm = preload("res://scripts/farm.gd")
var path:String
var recovered := false

func _init(file := "user://may_ngan.sav"):
	path = file

func digest(data:PackedByteArray) -> PackedByteArray:
	var h = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish()

func migrate(v:Dictionary) -> Dictionary:
	var legacy = v.get("version",0)==1
	if v.get("version",0) not in [1,2,Farm.VERSION]:
		return {}
	for key in ["owned","work","player","machine"]:
		if not v.get(key) is Dictionary:
			return {}
	for key in ["rows","ledger","bag","history"]:
		if not v.get(key) is Array:
			return {}
	for key in ["day","serial","cash","water"]:
		if not v.get(key) is int or v[key] < 0:
			return {}
	if not v.get("time") is float or v.day < 1:
		return {}
	var test = Farm.new()
	test.d = v
	var n = test.c.initial_rows + (test.c.land.rows if v.owned.has("land") else 0)
	if v.rows.size() != n or v.water > test.c.can or v.time < (v.day-1)*test.c.day_seconds or v.time > v.day*test.c.day_seconds:
		return {}
	if not v.player.has_all(["id","x","z","yaw","pitch","zoom"]):
		return {}
	if legacy:
		test.init_fair()
		v.version = 2
		for row in v.rows:
			if not row is Dictionary:
				return {}
			v.fair.manual = v.fair.manual or not row.has("picked")
			row.merge({"picked":0,"last":-1.0})
			row.variety = test.c.variety
		v.fair.manual = v.fair.manual or not v.owned.is_empty() or not v.machine.is_empty() or v.day>1
	if not v.get("fair") is Dictionary or not v.fair.has_all(["active","manual","seeds","method","forecast","rng","homes","quest"]):
		return {}
	var fair = v.fair
	if not fair.quest is Dictionary or not fair.quest.has_all(["paid","deadline","retry","ticket","changed","calendar","compared","id"]):
		return {}
	if fair.method not in [0,1,2] or not fair.seeds is Dictionary or not fair.homes is Dictionary or not fair.forecast is Array:
		return {}
	if fair.active:
		if fair.forecast.size()!=2 or fair.forecast[0] not in test.rules.weather or fair.forecast[1] not in test.rules.weather:
			return {}
		if not fair.seeds.has_all(["Ngọc Sương","Đồi Đỏ"]) or not fair.homes.has_all(test.rules.homes.keys()):
			return {}
		for id in fair.homes:
			var h = fair.homes[id]
			if not test.rules.homes.has(id) or not h is Dictionary or not h.has_all(["id","cash","stock","ledger","beds","sale","revision","last","water"]):
				return {}
			if h.beds.size()!=test.rules.homes[id].beds or h.cash<0 or h.revision!=h.ledger.size():
				return {}
	for row in v.rows:
		if not row is Dictionary or not row.has_all(["id","due","picked","last","variety"]) or not test.rules.varieties.has(row.variety):
			return {}
	var ids = {}
	for lot in v.bag:
		if not lot is Dictionary or not lot.has_all(["id","kind","qty","origin","at"]) or lot.qty <= 0 or lot.kind not in ["fresh","packs"]:
			return {}
		if ids.has(lot.id) or not lot.qty is int or (lot.has("skill") and not lot.has_all(["variety","health","tender","method","by"])):
			return {}
		ids[lot.id] = true
	if test.weight() > test.c.basket_g:
		return {}
	if not v.machine.is_empty() and (not v.owned.has("dryer") or not v.machine.has_all(["id","due","sources"])):
		return {}
	var rewards = 0
	var total = int(test.c.capital)
	for entry in v.ledger:
		if not entry is Dictionary or not entry.has_all(["day","at","id","label","value","balance"]):
			return {}
		if entry.get("details",{}).get("order")==fair.quest.id:
			rewards += 1
		total += entry.value
		if total != entry.balance:
			return {}
	if total!=v.cash or rewards!=int(fair.quest.paid):
		return {}
	if v.version==2:
		if legacy:
			var intermediate = var_to_bytes(v)
			var hash = digest(intermediate)
			var archive = path+".v2-"+hash.hex_encode().left(16)
			if not FileAccess.file_exists(archive):
				var backup = FileAccess.open(archive,FileAccess.WRITE)
				if not backup: return {}
				backup.store_buffer(hash)
				backup.store_buffer(intermediate)
				backup.close()
			if FileAccess.get_file_as_bytes(archive)!=hash+intermediate: return {}
		test.ops.initialize()
		v.version = Farm.VERSION
	return v if test.ops.valid() else {}

func read(file:String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var bytes = FileAccess.get_file_as_bytes(file)
	if bytes.size() < 33:
		return {}
	var data = bytes.slice(32)
	if bytes.slice(0,32) != digest(data):
		return {}
	var decoded = bytes_to_var(data)
	if not decoded is Dictionary:
		return {}
	# Keep immutable copies by content, even if the normal .bak rotates later.
	if decoded.get("version") in [1,2]:
		var archive = path+".v%d-" % decoded.version+digest(data).hex_encode().left(16)
		if not FileAccess.file_exists(archive):
			if DirAccess.copy_absolute(ProjectSettings.globalize_path(file),ProjectSettings.globalize_path(archive))!=OK:
				return {}
		if FileAccess.get_file_as_bytes(archive)!=bytes:
			return {}
	return migrate(decoded)

func restore(farm) -> bool:
	recovered = false
	for suffix in ["",".bak",".tmp"]:
		var state = read(path+suffix)
		if not state.is_empty():
			farm.d = state
			farm.ops.rebuild()
			for a in farm.ops.s.staff.values():
				if a.job and a.job.path and a.job.path.all(func(p):return farm.ops.nav.is_in_boundsv(p) and not farm.ops.nav.is_point_solid(p)):
					a.job.rev = farm.ops.revision
			farm.cancel()
			recovered = suffix != ""
			return true
	return false

func save(farm) -> bool:
	if migrate(farm.d).is_empty():
		return false
	var data = var_to_bytes(farm.d)
	var tmp = path+".tmp"
	var file = FileAccess.open(tmp, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(digest(data))
	file.store_buffer(data)
	file.close()
	if read(tmp).is_empty():
		return false
	var dir = DirAccess.open(path.get_base_dir())
	var previous = read(path)
	if previous.is_empty() and FileAccess.file_exists(path):
		var raw = FileAccess.get_file_as_bytes(path)
		if raw.size()>32 and digest(raw.slice(32))==raw.slice(0,32):
			return false
	if not previous.is_empty():
		if dir.rename(path,path+".bak") != OK:
			return false
	elif read(path+".bak").is_empty():
		if dir.copy(tmp,path+".bak") != OK:
			return false
	return dir.rename(tmp,path) == OK
