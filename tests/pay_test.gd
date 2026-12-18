extends "res://tests/network_test.gd"
func run():
	setup()
	base()
	var id = op.objects("store")[0].id
	check(op.Crew.contract(op,"Lan","Cả ngày",[0,1,2],1,id)=="ok","book")
	check(op.held()==24000 and f.available()==70000 and not op.upgrade(id),"escrow")
	f.advance(840)
	var sh = op.s.shifts[0]
	check(f.d.cash==70000 and not op.held() and not op.Crew.settle(op,sh),"paid once")
	check(op.Crew.contract(op,"Tâm","Chiều",[2],1,id)=="ok" and op.held()==9000,"half")
	check(op.Crew.settle(op,op.s.shifts.back(),true) and f.available()==70000,"cancel")
	setup()
	base()
	f.record("Phí thử",-70000)
	op.Crew.contract(op,"Lan","Cả ngày",[0],1,op.objects("store")[0].id,{"repeat":true,"budget":48000})
	f.advance(840)
	check(f.d.cash==0 and op.s.shifts.size()==1 and op.s.shifts[0].reason.contains("Thiếu"),"repeat stopped")
	finish()
