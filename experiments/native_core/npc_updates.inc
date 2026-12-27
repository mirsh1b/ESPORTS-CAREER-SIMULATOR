// No live dictionary is modified. A nonstandard schema returns to the
// script at the same point in the transaction, before publishing any write.
GDExtensionInterfaceDictionaryOperatorIndex put;
bool roster(void* servers,void* output){
    Key rows("rows"),id("id"),you("you");
    if(!servers||length(servers)>256)return false;
    for(int i=0;i<length(servers);++i){
        auto members=array(rows.get(dict(array_at(servers,i))));
        if(!members||length(members)>1024)return false;
        for(int j=0;j<length(members);++j){
            auto who=id.get(dict(array_at(members,j)));
            if(!who||type(who)!=STR)return false;
            if(nr_calendar::equal(who,you.key.ptr()))continue;
            auto cell=put(output,const_cast<void*>(who));
            GDExtensionBool yes=1;
            destroy(cell);from_type(BOOL)(cell,&yes);
        }
    }
    return true;
}
void roster_call(void*,GDExtensionClassInstancePtr,const Ptr* args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    Value result(DICT);
    destroy(ret);
    if(argc==1&&roster(array(args[0]),result.ptr()))from_type(DICT)(ret,result.ptr());
    else proc<GDExtensionInterfaceVariantNewNil>("variant_new_nil")(ret);
}

// Only reject fresh arrivals with an unconditional sleep reservation.
// Legacy records, commitments, active queues and shifts stay in script.
struct SleepGate {
    static inline DispatchKey personal{"npc_activity"},date{"sleep_plan_day"},start{"sleep_plan_start"},end{"sleep_plan_end"},
        days{"days"},weeks{"weeks"},calendar{"calendar_dec_2026"},until{"until"},intervals{"life_intervals"};
    bool blocked(void* row,void* id,void* pending,int64_t day,int64_t at){
        if(!pending||day<1||day>10000000)return false;
        auto p=dict(personal.get(row));
        int64_t d,l,r;
        if(!number(date.get(p),d)||d!=day||!number(start.get(p),l)||!number(end.get(p),r)||at<l||at>=r)return false;
        auto flag=calendar.get(p),list=intervals.get(row);
        double value;
        if(!flag||type(flag)!=BOOL||!dict(days.get(p))||!dict(weeks.get(p))||!get_number(until.get(p),value)
           ||has(pending,id))return false;
        // A mature career normally has past activities. As in
        // sleep_blocks_arrival, only a simultaneous commitment can
        // supersede sleep. Unknown formats still need the script.
        if(list){
            auto spans=array(list);
            if(!spans || nr_calendar::key_count!=4 ||
               nr_calendar::query(spans,length(spans),nr_calendar::OCCUPIED,at,0,0)!=-1)return false;
        }
        GDExtensionBool ok=0;to_type(BOOL)(&ok,const_cast<void*>(flag));return ok;
    }
};

// Immutable engine keys are constructed once per extension lifetime.
std::unique_ptr<Key> stat_keys[12];
void init_stats(){
    const char* names[]={"matches","wins","rounds","round_wins","overtimes","kills","deaths","assists","damage","headshots","multi","kas"};
    for(int i=0;i<12;++i)stat_keys[i]=std::make_unique<Key>(names[i]);
}
void release_stats(){for(auto& key:stat_keys)key.reset();}

// Account and map counters. Rating records must still observe old values.
bool ranked_totals(void* rows,void* args,Result& out){
    if(length(rows)!=3||length(args)!=4)return false;
    auto first=dict(array_at(rows,0)),second=dict(array_at(rows,1)),row=dict(array_at(rows,2));
    if(!first||!second||!row)return false;
    int64_t add[12]={1};
    if(!number(array_at(args,1),add[1])||!number(array_at(args,2),add[3])||!number(array_at(args,3),add[4]))return false;
    out.reserve(24);
    for(int i=0;i<12;++i){
        auto& key=*stat_keys[i];
        if(i==2||i>=5){
            auto val=key.get(row);
            if(!val&&(i==2||i==5||i==6||i==8))return false;
            if(val&&!number(val,add[i]))return false;
            // Keep the same per-round bounds as DetailStats._valid_row.
            int64_t limit=i==2?1000000:i==8?1000000000:i==9?add[5]:(i==5||i==7)?5*add[2]:add[2];
            if(add[i]<(i==2?1:0)||add[i]>limit)return false;
        }
        for(auto bucket:{first,second}){
            int64_t old=0;auto v=key.get(bucket);
            if(v&&!number(v,old))return false;
            out.push_back(double(old+add[i]));
        }
    }
    return true;
}
