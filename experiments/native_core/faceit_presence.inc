// Conservative read-only fast path for a physical NPC. A false result
// requests normal GDScript processing, including migrations and rest.
// All keys are immutable after extension registration.
namespace presence {
constexpr auto BOOL=GDEXTENSION_VARIANT_TYPE_BOOL;
constexpr auto ARRAY=GDEXTENSION_VARIANT_TYPE_ARRAY;
enum Key {
    Days,Weeks,Calendar,Until,CupCheck,AimStart,AimEnd,CupStart,CupEnd,
    TrainingDay,TrainingMinute,StartedDay,LastEnd,SleepDay,SleepStart,SleepEnd,
    Injury,History,Schema,Strain,Form,Fatigue,Confidence,Trend,Steps,Debt,Minutes,Count
};
constexpr const char* names[]={
    "days","weeks","calendar_dec_2026","until","cup_checkin","aim_start","aim_until",
    "aim_cup_start","aim_cup_until","training_plan_day","training_plan_minute",
    "training_started_day","last_end","sleep_plan_day","sleep_plan_start","sleep_plan_end",
    "injury","history","history_schema_version","strain","form","fatigue","confidence",
    "trend","steps","sleep_debt","sleep_debt_minutes"
};
static_assert(sizeof(names)/sizeof(names[0])==Count);
Storage keys[Count];
void initialize(){
    for(int i=0;i<Count;++i){
        Storage name;
        str_new(name.ptr(),names[i]);
        from_type(STR)(keys[i].ptr(),name.ptr());
        dtor(STR)(name.ptr());
    }
}
void release(){ for(auto& k:keys) destroy(k.ptr()); }
struct Fields {
    void* dict;
    GDExtensionConstVariantPtr get(Key field) const {
        auto key=keys[field].ptr();
        return has(dict,key)?dict_index(dict,key):nullptr;
    }
    bool typed(Key field,V kind) const {
        auto value=get(field);
        return value && type(value)==kind;
    }
    bool time(Key field,int64_t& value,int64_t fallback=-2147483648LL) const {
        auto v=get(field);
        if(!v){value=fallback;return true;}
        double number;
        if(!get_number(v,number)||!integer(number,-2147483648.0,2147483647.0))return false;
        value=static_cast<int64_t>(number);
        return true;
    }
};

bool canonical_ledger(Fields activity){
    if(!activity.typed(Days,DICT) || !activity.typed(Weeks,DICT))return false;
    auto canonical=activity.get(Calendar);
    if(!canonical || type(canonical)!=BOOL)return false;
    GDExtensionBool yes=0;
    to_type(BOOL)(&yes,const_cast<void*>(canonical));
    return yes!=0;
}

bool canonical_form(Fields state,bool require_rest=false){
    int64_t date;
    if(state.get(Injury)||!state.typed(History,ARRAY)||!state.time(Schema,date)||date!=1)return false;
    double strain;
    auto raw=state.get(Strain);
    if(!raw||type(raw)!=FLOAT||!get_number(raw,strain)||strain<0||strain>60)return false;
    for(int i=Form;i<Count;++i){
        double value;
        if(!get_number(state.get(static_cast<Key>(i)),value)||(require_rest && i==Fatigue && value>=60))return false;
    }
    return true;
}

bool clear(Fields activity,Fields state,int64_t day,int64_t now){
    const int64_t origin=(day-1)*1440;
    if(now<origin || now>=origin+1440 || !canonical_ledger(activity))return false;
    int64_t start,end,date;
    if(!activity.time(Until,end,2147483648LL)||end>now)return false;
    if(!activity.time(CupCheck,start)||(now<=start && now+90>=start))return false;
    if(!activity.time(CupEnd,end)||!activity.time(CupStart,start)||(now<end && now+90>start))return false;
    if(!activity.time(AimEnd,end,-1)||!activity.time(AimStart,start,-1)||(now>=start && now<end))return false;
    if(!activity.time(StartedDay,date) || (date==day && (!activity.time(LastEnd,end)||end==now)))return false;
    if(!activity.time(TrainingDay,date))return false;
    if(date==day && (!activity.time(TrainingMinute,start,0) || (now-origin>=start && now-origin<start+30)))return false;
    if(!activity.time(SleepDay,date))return false;
    if(date==day && (!activity.time(SleepStart,start,origin)||!activity.time(SleepEnd,end,origin)||(now>=start && now<end)))return false;
    return canonical_form(state,true);
}

void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr* args,
          GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    GDExtensionBool result=0;
    if(argc==4 && type(args[0])==DICT && type(args[1])==DICT && type(args[2])==INT && type(args[3])==INT){
        int64_t day,now;
        to_type(INT)(&day,const_cast<void*>(args[2]));
        to_type(INT)(&now,const_cast<void*>(args[3]));
        if(day>=1 && day<=1000000){
            Value activity(DICT,args[0]),state(DICT,args[1]);
            result=clear({activity.ptr()},{state.ptr()},day,now);
        }
    }
    destroy(ret);
    from_type(BOOL)(ret,&result);
}
}
