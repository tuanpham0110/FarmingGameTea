extends RefCounted

const HELP = {
	"health":"Sức khỏe · Tưới bù khi nắng gắt.",
	"tender":"Độ non · Hái sớm hơn sau khi chín.",
	"skill":"Kỹ thuật · Hái chọn để giữ búp đẹp.",
	"freshness":"Độ tươi · Đưa chè ra cân hoặc nạp máy sớm.",
	"process":"Sao sấy · Máy cố định 80 điểm, ưu tiên lá tươi."
}

static func grade(score:float) -> String:
	if score>=90: return "S"
	if score>=75: return "A"
	if score>=55: return "B"
	return "C"

static func display(score:float) -> String:
	return ("%0.2f" % (floor(score*100)/100)).replace(".",",")+" "+grade(score)

static func fresh(age:float) -> float:
	return clampf(100-(age-90)/6,20,100)

static func assess(lot:Dictionary,t:float) -> Dictionary:
	if lot.has("quality"):
		return lot.quality
	if not lot.has("skill"):
		return {}
	var values = {"health":lot.health,"tender":lot.tender,"skill":lot.skill,"freshness":fresh(t-lot.at)}
	return evaluate(values)

static func evaluate(values:Dictionary) -> Dictionary:
	var score = 0.0
	var loss = 0.0
	var tip = "Búp đẹp · Đưa đi cân sớm để giữ hạng."
	var weights = {"health":25,"tender":25,"skill":20,"freshness":15,"process":15}
	for k in values:
		score += weights[k]*values[k]
		var penalty = weights[k]*(100-values[k])
		if penalty>loss:
			loss = penalty
			tip = HELP[k]
	score /= 100.0 if values.has("process") else 85.0
	return {"score":score,"grade":grade(score),"tip":tip,"values":values}

static func drop_at(lot:Dictionary,t:float) -> float:
	if not lot.has("skill") or lot.kind!="fresh":
		return -1
	var q = assess(lot,t)
	var limit = {"S":90,"A":75,"B":55,"C":0}[q.grade]
	var threshold = q.values.freshness-(q.score-limit)*85/15
	if threshold<=20:
		return -1
	return lot.at+90+(100-threshold)*6

static func batch(parts:Array,t:float,process:int) -> Dictionary:
	var sums = {"health":0.0,"tender":0.0,"skill":0.0,"freshness":0.0}
	var grams = 0
	for part in parts:
		var q = assess(part,t)
		if q.is_empty():
			continue
		part.quality = q
		grams += part.qty
		for key in sums:
			sums[key] += part.qty*q.values[key]
	if not grams:
		return {}
	for key in sums:
		sums[key] /= grams
	sums.process = process
	var result = evaluate(sums)
	result.grams = grams
	return result
