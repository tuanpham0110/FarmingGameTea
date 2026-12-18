extends RefCounted

# Beds start ripe on the first morning. Each paid crop supplies the next picking.
static func setup(f):
	var dawn = (f.d.day-1)*f.c.day_seconds
	for id in f.rules.homes:
		var spec = f.rules.homes[id]
		var h = {"id":id,"cash":25000 if id=="binh" else 35000,"stock":[],"ledger":[],"beds":[],"sale":dawn+spec.close,
			"revision":0,"last":-1.0,"water":0}
		for i in int(spec.beds):
			h.beds.append({"id":id+"-"+str(i+1),"due":dawn+spec.start,"picks":0})
		f.d.fair.homes[id] = h
	tick(f,f.d.time)

static func amount(h) -> int:
	var total = 0
	for l in h.stock:
		total += l.qty
	return total

static func floor_price(f,id:String) -> int:
	if id=="binh" and f.d.fair.homes[id].cash<14000:
		return 12000
	return int(f.rules.homes[id].min)

static func entry(h,time,what,delta,details):
	h.cash += delta
	h.revision += 1
	h.ledger.append({"id":h.id+"-"+str(h.revision),"at":time,"action":what,
		"delta":delta,"balance":h.cash,"details":details})

static func harvest(f,h,spec,bed,at):
	var m = f.rules.methods[int(spec.method)]
	var v = f.rules.varieties[spec.variety]
	var grams = int(v.grams*m.percent/100)
	bed.picks += 1
	h.last = at
	var lot = {"id":bed.id+"-V"+str(bed.picks),"origin":bed.id,"kind":"fresh","qty":grams,"at":at,
		"variety":spec.variety,"method":m.name,"by":spec.name,"skill":int(m.skill),
		"health":100 if h.id=="lanh" else 80,"tender":100}
	h.stock.append(lot)
	entry(h,at,"Hái",0,{"lot":lot.id,"grams":grams})
	# Pay for watering and supplies only once. A second crop is ready at the afternoon session.
	bed.due = -1.0
	sow(f,h,spec,bed,at)

static func sow(f,h,spec,bed,at):
	var cost = int(spec.cost/spec.beds)
	if h.cash<cost:
		return
	var dawn = floor(at/f.c.day_seconds)*f.c.day_seconds
	var session = dawn+450 if at<dawn+450 else dawn+f.c.day_seconds+spec.start
	bed.due = maxf(session,at+f.rules.varieties[spec.variety].seconds)
	h.water += 1 if h.id=="binh" or f.weather()=="Mưa" else 2
	entry(h,at,"Chăm luống",-cost,{"bed":bed.id})

static func withdraw(h,qty:int) -> Array:
	var result = []
	for lot in h.stock:
		if qty<=0:
			break
		var part = lot.duplicate()
		part.qty = mini(qty,lot.qty)
		lot.qty -= part.qty
		qty -= part.qty
		result.append(part)
	h.stock = h.stock.filter(func(l): return l.qty>0)
	return result

static func tick(f,until:float):
	# Process equal timestamps in bed order, regardless of the frame size.
	until = minf(until,f.d.day*f.c.day_seconds-0.000001)
	for id in f.d.fair.homes:
		var h = f.d.fair.homes[id]
		var spec = f.rules.homes[id]
		while true:
			var next = INF
			for bed in h.beds:
				if bed.due>=0:
					next = minf(next,bed.due)
			if next>until or next>=h.sale:
				break
			for bed in h.beds:
				if bed.due==next:
					harvest(f,h,spec,bed,next)
		if h.sale<=until:
			var keep = 800 if id=="lanh" and not f.d.fair.quest.paid else 0
			var qty = amount(h)-keep
			if qty>0:
				var lots = withdraw(h,qty)
				entry(h,h.sale,"Thương lái",int(qty*spec.min/1000),{"lots":lots})
			for bed in h.beds:
				if bed.due<0:
					sow(f,h,spec,bed,h.sale)
			h.sale += f.c.day_seconds

static func reason(f,id:String,n:int,price:int) -> String:
	if not f.d.fair.homes.has(id):
		return "Hộ chưa tham gia."
	var h = f.d.fair.homes[id]
	var spec = f.rules.homes[id]
	if n<=0 or price<=0 or price>999999:
		return "Nhập gam và giá mỗi kg bằng số nguyên dương."
	if n<spec.qty:
		return "Anh gom sọt lớn, lấy từ 2 kg để anh giao một chuyến nhé."
	if n>amount(h):
		return "Nhà tôi không còn đủ chè. Ghé lại sau lượt hái nhé."
	if price<floor_price(f,id):
		match id:
			"lanh": return "Bà hái chọn Ngọc Sương, bà đợi từ 16.000 đ/kg."
			"phuc": return "Anh giao nhanh, nhưng dưới 11.000 đ/kg thì không đủ công xe."
			_: return "Chú còn đủ tiền vật tư, giá này chú chờ phiên sau nhé." if h.cash>=14000 else "Chú cần tiền vật tư nên giảm còn 12.000 đ/kg thôi."
	if f.weight()+n>f.c.basket_g:
		return "Gùi không đủ chỗ."
	if ceili(price*n/1000.0)>f.available():
		return "Bạn chưa đủ tiền mặt."
	return "ok"

static func buy(f,id:String,n:int,price:int,revision:int) -> String:
	var check = reason(f,id,n,price)
	if check!="ok":
		return check
	var h = f.d.fair.homes[id]
	if h.revision!=revision:
		return "Kho đã thay đổi. Hỏi giá lại nhé."
	var cost = ceili(price*n/1000.0)
	var lots = withdraw(h,n)
	for lot in lots:
		lot.source_id = lot.id
		lot.id = f.uid("L")
		lot.paid_per_kg = price
		f.d.bag.append(lot)
	f.record("Mua của "+f.rules.homes[id].name,-cost,{"supply":true,"lots":lots.duplicate(true)})
	entry(h,f.d.time,"Bán tại vườn",cost,{"transaction":f.d.ledger.back().id,"grams":n})
	return "ok"
