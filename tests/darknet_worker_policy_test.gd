extends SceneTree
const P=preload("res://scripts/darknet_worker_policy.gd")
func _initialize()->void:
	var counts := {}
	for elo in [1000,1800,2200,3000,3800]:
		var count:=0
		for i in range(1000):
			for week in range(26):
				var roll:=posmod(hash(("npc_%04d"%i)+"/darknet-work/"+str(week)),1000)
				count+=int(roll<P.threshold(elo,0))
		counts[elo]=count
	assert(counts[1000]<counts[1800] and counts[1800]<counts[2200] and counts[2200]<counts[3000])
	var fake:=0
	var premium:=0
	var unchanged:=0
	var discount:=0
	for i in range(1000):
		var id:="npc_%04d"%i
		var claim:=P.advertised(id,1000)
		assert(claim==P.advertised(id,1000))
		if claim>=2500: fake+=1
		var low_rate:=P.tariff(id,1000,0,0)
		assert(low_rate>=60 and low_rate<=85)
		var rate:=P.tariff(id,3000,10,1)
		if rate>100: premium+=1
		elif rate==100: unchanged+=1
		else: discount+=1
		assert(rate<=130)
	assert(fake>600 and fake<900 and premium>0 and unchanged>0 and discount>0)
	assert(P.bid(3000,50,120,"",0,100,100,2000,"BOOST","job","npc_1")<0)
	assert(P.bid(3000,50,120,"",0,130,100,2000,"BOOST","job","npc_1")>=0)
	for base in range(1,501):
		for pct in range(60,131):
			var price:=P.quote(base,pct)
			assert(price>=1 and price<=P.quote(base,130))
	var checked:=0
	for base in [1,3,7,10,27,45,100,200]:
		for percent in range(60,131):
			for term in [7,14,21,28]:
				var job: Dictionary={"term":term,"created":10,"deadline":10+term}
				for day in range(10,11+term):
					var regular:=P.contract_terms(base,percent,job,day)
					assert(regular["quote"]==P.quote(base,percent))
					assert(regular["due"]==day+term)
					var flex:=P.contract_terms(base,percent,job,day,true)
					if not flex.is_empty():
						assert(flex["quote"]<regular["quote"] and flex["quote"]>=1)
						assert(flex["due"]>regular["due"] and flex["due"]<=day+P.MAX_WORK_DAYS)
						assert(flex["extra_days"]<=P.counter_days(term) and flex["tariff"]>=60)
					checked+=1
				assert(P.contract_terms(base,percent,job,11+term,true).is_empty())
				assert(P.contract_terms(base,percent,job,9).is_empty())
	assert(P.estimated_maps({"start":1000,"target":1200,"kind":"BOOST"},1300)>P.estimated_maps({"start":1000,"target":1200,"kind":"BOOST"},3000))
	assert(P.schedule_penalty(20,5)>P.schedule_penalty(20,15) and P.schedule_penalty(20,20)==0)
	assert(P.contract_terms(100,100,{"created":10,"search_deadline":24,"deadline":24,"term":14},24)["due"]==38)
	assert(P.standard_days(50)==14 and P.standard_days(200)==30 and P.standard_days(1000)==70)
	assert(P.work_term({"start":650,"target":1650,"term":336})==70)
	assert(P.planned_map_capacity(180,540)==2 and P.planned_map_capacity(540,540)==6)
	assert(P.planned_map_capacity(540,240)==2)
	assert(P.daily_work_minutes(50)<P.daily_work_minutes(200) and P.daily_work_minutes(200)<P.daily_work_minutes(1000))
	assert(P.bid(3000,50,100,"",0,100,100,2000,"DEBOOST","old","npc_1")<0)
	assert(P.contract_terms(100,100,{"start":1000,"target":900,"kind":"DEBOOST"},1).is_empty())
	var long_checked:=0
	var last_term:=0
	for gap in range(1,1001):
		var expected:=P.standard_days(gap)
		assert(expected>=last_term and expected<=P.MAX_STANDARD_DAYS)
		last_term=expected
		for direction in [-1,1]:
			var job: Dictionary={"start":2000,"target":2000+direction*gap,"term":14,"created":1,"search_deadline":1+P.search_days(gap)}
			for day in [1,int(job["search_deadline"])]:
				var standard:=P.contract_terms(100,100,job,day)
				var counter:=P.contract_terms(100,100,job,day,true)
				assert(standard["due"]==day+expected and standard["quote"]==100)
				assert(counter["due"]==day+expected+P.counter_days(expected) and counter["quote"]==90)
				assert(counter["due"]<=day+P.MAX_WORK_DAYS)
				long_checked+=1
			assert(P.contract_terms(100,100,job,int(job["search_deadline"])+1).is_empty())
	var curve: Array=[0]
	for k in range(29): curve.append(int(curve[-1])+int(k%7!=0))
	assert(P.projected_capacity(curve,0)==0 and P.projected_capacity(curve,29)==int(curve[-1]))
	assert(P.projected_capacity(curve,84)>int(curve[-1]))
	assert(P.projected_capacity([0,0,0,0,0,0,0,0,0],84)==0)
	assert(P.projected_capacity([],84)==-1)
	var gates:=0
	for day in range(1,361):
		for active in range(13):
			for pending in range(7):
				for elapsed in range(9):
					var amount:=P.auto_post_budget(day,day-elapsed,active,pending,12)
					assert(P.can_auto_post(day,day-elapsed,active,pending,12)==(amount>0))
					assert(amount>=0 and amount<=2)
					if amount>0:
						assert(elapsed>=1 and pending+amount<=6 and active+pending+amount<=16)
						if pending>=2: assert(elapsed>=2)
						if active==12: assert(pending+amount<=2 and amount==1)
					if pending==0 and elapsed>=1:
						assert(amount==(2 if active<=8 else 1))
					gates+=1
	assert(P.customer_interest(50,5,45)>P.customer_interest(50,0,0))
	print("PASS: ",long_checked," long contract combinations; ",gates," market admission checks")
	print("PASS: ",checked," negotiated offer combinations")
	print("PASS weekly eligibility: ",counts," fake claims: ",fake," premium/unchanged/discount: ",premium,"/",unchanged,"/",discount,"; 35500 price checks")
	quit()
