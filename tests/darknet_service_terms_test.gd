extends SceneTree
const Terms=preload("res://scripts/darknet_service_terms.gd")
func _initialize()->void:
	for row in [[650,750,3,4],[1000,1100,4,5],[1500,1600,7,9],[2000,2100,10,12],[2500,2600,16,19],[3000,3100,27,32],[3500,3600,45,52],[950,1050,4,5]]:
		assert(Terms.quote(row[0],row[1],Terms.LEGACY_TARIFF_VERSION)==row[2])
		assert(Terms.quote(row[1],row[0],Terms.LEGACY_TARIFF_VERSION)==row[2])
		assert(Terms.quote(row[0],row[1],Terms.PREVIOUS_TARIFF_VERSION)==row[3])
		assert(Terms.quote(row[1],row[0],Terms.PREVIOUS_TARIFF_VERSION)==row[3])
	assert(Terms.quote(650,1650,Terms.PREVIOUS_TARIFF_VERSION)==48)
	for row in [[650,750,5],[1000,1100,6],[1500,1600,10],[2000,2100,25],[2500,2600,40],[3000,3100,65],[3500,3600,100],[950,1050,6],[1950,2050,18]]:
		assert(Terms.quote(row[0],row[1],Terms.WHOLE_DOLLAR_TARIFF_VERSION)==row[2])
	assert(not Terms.valid_new_order(650,657) and not Terms.valid_new_order(650,699))
	assert(Terms.valid_new_order(650,700) and Terms.valid_new_order(4000,5000))
	assert(not Terms.valid_new_order(4951,5000) and not Terms.valid_new_order(650,1651))
	assert(Terms.fee(10,3)==0 and Terms.fee(11,3)==1 and Terms.fee(40,3)==2)
	assert(Terms.fee(10,4)==2 and Terms.fee(40,4)==8 and Terms.fee(1,4)==1)
	assert(Terms.fee(10)==1 and Terms.fee(40)==3 and Terms.fee(1)==1)
	assert(Terms.quote(650,750,4)==120 and Terms.quote(1200,1300,4)==160)
	assert(Terms.quote(650,750,5)==8 and Terms.quote(1200,1300,5)==10)
	assert(Terms.quote(3000,3100,5)==150 and Terms.quote(3500,3600,5)==250)
	assert(Terms.quote(4000,4100,5)==400 and Terms.quote(4500,4600,5)==800)
	assert(Terms.quote(650,750)==8 and Terms.quote(1200,1300)==10)
	assert(Terms.quote(2400,2600)==95 and Terms.quote(2750,2850)==100)
	assert(Terms.quote(3000,3100)==100 and Terms.quote(3500,3600)==140)
	assert(Terms.quote(4000,4100)==220 and Terms.quote(4500,4600)==350)
	var cross: Dictionary={"start":2400,"target":2600,"escrow":95,"tariff_version":Terms.TARIFF_VERSION}
	assert(Terms.settlement(cross,100,false)["gross"]==30)
	assert(Terms.fee(11,Terms.PREVIOUS_TARIFF_VERSION)==0)
	var old_v4: Dictionary={"start":650,"target":750,"escrow":15,"tariff_version":4}
	assert(Terms.settlement(old_v4,100,true)["paid"]==12)
	var old_v5: Dictionary={"start":650,"target":750,"escrow":15,"tariff_version":5}
	assert(Terms.settlement(old_v5,100,true)["paid"]==14)
	var current: Dictionary={"start":650,"target":750,"escrow":15,"tariff_version":Terms.TARIFF_VERSION}
	assert(Terms.settlement(current,100,true)["paid"]==14)
	assert(Terms.settlement(current,50,false)["gross"]==8 and Terms.settlement(current,50,false)["fee"]==1)
	assert(Terms.quote(650,1650,Terms.LEGACY_TARIFF_VERSION)==41)
	assert(Terms.quote(650,650)==0 and Terms.quote(399,650)==0)
	var a:={"start":2000,"target":2100,"escrow":10,"deadline":21,"net_match_delta":0,"completed_maps":0}
	assert(Terms.achieved(a,2100,3)==0)
	assert(Terms.record(a,"1",25,2025,1))
	assert(not Terms.record(a,"1",25,2050,1))
	assert(Terms.record(a,"2",-25,2000,1))
	assert(Terms.achieved(a,2000,2)==0)
	assert(Terms.record(a,"3",50,2050,2))
	assert(Terms.achieved(a,2050,3)==50)
	var part:=Terms.settlement(a,50,false)
	assert(part["paid"]==5 and part["fee"]==0 and part["refund"]==5)
	assert(Terms.record(a,"4",50,2100,21))
	assert(a["ready_day"]==21)
	assert(not Terms.record(a,"5",25,2125,21))
	assert(not Terms.record(a,"6",25,2125,22))
	var paid:=Terms.settlement(a,100,true)
	assert(paid["paid"]==10 and paid["fee"]==0 and paid["refund"]==0)
	assert(Terms.settlement(a,100,true,true)["refund"]==10)
	var legacy:={"start":650,"target":750,"escrow":36}
	assert(Terms.settlement(legacy,50,false)["refund"]==18)
	# Extension is only for real progress close to the deadline, once.
	var extension: Dictionary={"start":650,"target":750,"escrow":10,"deadline":14,"net_match_delta":50,"completed_maps":3}
	assert(not Terms.can_extend(extension,700,8))
	assert(Terms.can_extend(extension,700,9))
	assert(not Terms.can_extend(extension,699,12))
	assert(not Terms.can_extend(extension,700,15))
	assert(Terms.extend(extension,700,12))
	assert(extension["deadline"]==21 and extension["escrow"]==10 and extension["target"]==750)
	assert(not Terms.extend(extension,700,19))
	var failed: Dictionary={"start":650,"target":750,"status":"EXPIRED","maps":0,"final_elo":650,"net_match_delta":0}
	assert(Terms.failure_reason(failed)=="NO_MATCHES")
	failed["maps"]=2
	assert(Terms.failure_reason(failed)=="NO_NET_ELO")
	failed["maps"]=3
	assert(Terms.failure_reason(failed)=="NO_NET_ELO")
	failed["final_elo"]=700
	failed["net_match_delta"]=50
	assert(Terms.failure_reason(failed)=="TARGET_NOT_REACHED")
	failed["status"]="BANNED"
	assert(Terms.failure_reason(failed)=="BANNED")
	assert(Terms.failure_reason({"status":"UNASSIGNED","unassigned_reason":"ACCOUNT_CHANGED"})=="ACCOUNT_CHANGED")
	assert(Terms.failure_reason({"status":"UNASSIGNED"})=="UNASSIGNED")
	# Completion depends on earned Elo, not the number of receipts.
	var quick: Dictionary={"start":650,"target":700,"escrow":5,"accepted":1,"deadline":7,"net_match_delta":0,"completed_maps":0}
	assert(Terms.achieved(quick,700,0)==0)
	assert(Terms.record(quick,"first",50,700,1))
	assert(quick["ready_day"]==1 and quick["completed_maps"]==1)
	assert(not Terms.record(quick,"extra",25,725,2))
	var two: Dictionary={"start":650,"target":700,"accepted":1,"deadline":7,"net_match_delta":0,"completed_maps":0}
	assert(Terms.record(two,"a",25,675,1))
	assert(int(two.get("ready_day",0))==0)
	assert(Terms.record(two,"b",25,700,7))
	assert(two["ready_day"]==7 and two["completed_maps"]==2)
	var late: Dictionary={"start":650,"target":700,"accepted":1,"deadline":7,"net_match_delta":0,"completed_maps":0}
	assert(not Terms.record(late,"late",50,700,8))
	assert(int(late.get("ready_day",0))==0)
	var long_job: Dictionary={"start":650,"target":700,"accepted":1,"deadline":70,"net_match_delta":0,"completed_maps":0}
	for i in range(40):
		assert(Terms.record(long_job,str(i),0,650,1))
	assert(Terms.record(long_job,"last",50,700,2))
	assert(long_job["completed_maps"]==41 and long_job["ready_day"]==2)
	var feed: Dictionary={"start":650,"target":1650,"deadline":70,"net_match_delta":0,"completed_maps":0}
	for i in range(30):
		assert(Terms.record(feed,str(i),1,651+i,1+i))
		assert(not Terms.record(feed,str(i),1,651+i,1+i))
	assert(feed["recent_results"].size()==12 and int(feed["recent_results"][0]["elo"])==680)
	assert(int(feed["recent_results"][-1]["elo"])==669 and int(feed["completed_maps"])==30)
	# Every possible partial progress preserves escrow exactly.
	for cost in range(1,201):
		for n in range(101):
			var x:=Terms.settlement({"start":650,"target":750,"escrow":cost},n,false)
			assert(x["paid"]+x["fee"]+x["refund"]==cost)
			assert(int(x["fee"])*20<=int(x["gross"]))
	print("PASS: seven tariffs, cross-tier/deboost, match-only progress, duplicate result guard, deadline, partial/legacy settlement, 20200 escrow checks")
	quit()
