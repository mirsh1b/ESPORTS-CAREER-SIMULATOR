// V1: pure no-op proof for the numeric prefix of PlayerAttributes.ensure
// during an ordinary daily age sync. No cached player state, canonicalizing
// writes, conversions of unexpected Variants, RNG, snapshots or skipped days.
namespace age_noop {
constexpr auto ARR=GDEXTENSION_VARIANT_TYPE_ARRAY;
constexpr auto BOOL=GDEXTENSION_VARIANT_TYPE_BOOL;
using Var=GDExtensionConstVariantPtr;
enum Key { Development,Skill,Day,Life,Birth,Attrs,Maps,Caps,Potential,Consistency,
    Age,TalentVer,AgeModel,AgeVer,IsPlayer,AgeDay,Sessions,Units,StartDay,PeakAge,
    PeakOvr,PeakReached,StartCap,Exact,History,HistoryVer,ProXP,ProVer,
    Mirage,Inferno,Ancient,Nuke,Anubis,Count };
constexpr const char* names[]={"development","skill","day","career_life","birth_day",
    "attributes","maps","attribute_caps","potential","consistency","age","talent_version",
    "age_model_v1","age_model_version","is_player","age_day","training_sessions",
    "training_units","training_start_day","peak_age","peak_ovr","peak_reached_age",
    "start_ceiling","age_exact","history_v1","history_version","pro_game_xp",
    "pro_distribution_version","MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"};
static_assert(sizeof(names)/sizeof(names[0])==Count);
Storage keys[Count];int loaded=0;
GDExtensionVariantGetInternalPtrFunc as_dict,as_array,as_float,as_int,as_bool;
GDExtensionPtrBuiltInMethod dict_size,arr_size,readonly_dict,readonly_array,typed_dict;
bool setup(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin){
    auto internal=proc<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
    if(!internal)return false;
    as_dict=internal(DICT);as_array=internal(ARR);as_float=internal(FLOAT);as_int=internal(INT);as_bool=internal(BOOL);
    Name len("size"),ro("is_read_only"),typed("is_typed");
    dict_size=builtin(DICT,len.ptr(),3173160232);arr_size=builtin(ARR,len.ptr(),3173160232);
    readonly_dict=builtin(DICT,ro.ptr(),3918633141);readonly_array=builtin(ARR,ro.ptr(),3918633141);
    typed_dict=builtin(DICT,typed.ptr(),3918633141);
    if(!(as_dict&&as_array&&as_float&&as_int&&as_bool&&dict_size&&arr_size&&readonly_dict&&readonly_array&&typed_dict))return false;
    for(const char* key:names){
        Storage name;str_new(name.ptr(),key);from_type(STR)(keys[loaded++].ptr(),name.ptr());dtor(STR)(name.ptr());
    }
    return true;
}
void release(){while(loaded)destroy(keys[--loaded].ptr());}
void* intern(Var v,GDExtensionVariantGetInternalPtrFunc getter){return getter(const_cast<void*>(v));}
Var lookup(void* dict,void* key){return has(dict,key)?dict_index(dict,key):nullptr;}
Var field(void* dict,Key i){return lookup(dict,keys[i].ptr());}
bool flag_value(void* v,GDExtensionPtrBuiltInMethod method){GDExtensionBool result=0;method(v,nullptr,&result,0);return result!=0;}
int64_t length(void* v,GDExtensionPtrBuiltInMethod method){int64_t n=0;method(v,nullptr,&n,0);return n;}
void* mutable_dict(Var v){
    if(!v||type(v)!=DICT)return nullptr;
    auto d=intern(v,as_dict);
    return flag_value(d,readonly_dict)||flag_value(d,typed_dict)?nullptr:d;
}
bool flag(Var v,bool expected){return v && type(v)==BOOL && (*static_cast<const GDExtensionBool*>(intern(v,as_bool))!=0)==expected;}
bool bounded(Var v,double lo,double hi,bool integral=false){
    if(!v)return false;
    const auto t=type(v);
    if(t==INT){
        // All integral bounds here are small enough to be exactly representable.
        auto x=*static_cast<const int64_t*>(intern(v,as_int));return x>=lo && x<=hi;
    }
    if(t!=FLOAT)return false;
    double x=*static_cast<const double*>(intern(v,as_float));
    return std::isfinite(x) && x>=lo && x<=hi && (!integral||std::trunc(x)==x);
}
// The stock attribute/map loops always store a float. Reject equal-looking
// integers (observable serialization type) and signed zero (clamp tie).
bool canonical_float(Var v,double hi){
    if(!v||type(v)!=FLOAT)return false;
    double x=*static_cast<const double*>(intern(v,as_float));
    return std::isfinite(x) && !std::signbit(x) && x<=hi;
}
bool proof(Var profile,int64_t day){
    if(day<1||day>1000000||loaded!=Count||initialized_keys!=10)return false;
    auto p=mutable_dict(profile);if(!p)return false;
    auto d=mutable_dict(field(p,Development));if(!d)return false;
    // The fallback value is evaluated even for a complete normalized profile.
    // In particular, Godot cannot float() an object/array/dictionary.
    if(!bounded(field(p,Skill),0,100))return false;
    auto stamped=field(p,Day);
    if(stamped && !bounded(stamped,1,1000000,true))return false;
    auto life=mutable_dict(field(p,Life));
    if(!life||!bounded(field(life,Birth),-1000000,day,true))return false;
    if(!flag(field(d,AgeModel),true)||!flag(field(d,IsPlayer),false))return false;
    // Current JSON checkpoints legitimately store 3.0. The calling script
    // preserves the original _age_schema int version write in *both* paths.
    if(!bounded(field(d,AgeVer),3,3)||
       !bounded(field(d,TalentVer),4,4)||!bounded(field(d,AgeDay),std::max<int64_t>(1,day-1),day,true))return false;
    if(!bounded(field(d,Potential),0,100)||!bounded(field(d,Consistency),0,100)||!bounded(field(d,Age),0,150,true)||
       !bounded(field(d,Birth),-1000000,day,true)||!bounded(field(d,Sessions),0,1e12,true)||!bounded(field(d,Units),0,1e12)||
       !bounded(field(d,StartDay),-1000000,day,true)||!bounded(field(d,PeakAge),0,150,true)||!bounded(field(d,PeakOvr),0,100)||
       !bounded(field(d,PeakReached),-1,150,true)||!bounded(field(d,StartCap),0,100)||!bounded(field(d,Exact),0,150)||
       !bounded(field(d,HistoryVer),1,1)||!bounded(field(d,ProVer),3,3)||!canonical_float(field(d,ProXP),1200))return false;
    auto hv=field(d,History);
    if(!hv||type(hv)!=ARR)return false;
    auto h=intern(hv,as_array);
    if(flag_value(h,readonly_array)||length(h,arr_size)<1)return false;
    auto a=mutable_dict(field(d,Attrs)),m=mutable_dict(field(d,Maps)),c=mutable_dict(field(d,Caps));
    if(!a||!m||!c||length(a,dict_size)!=10||length(c,dict_size)!=10||length(m,dict_size)!=5)return false;
    for(int i=0;i<10;++i){
        auto key=attribute_keys[i].ptr();
        if(!canonical_float(lookup(a,key),100)||!bounded(lookup(c,key),1,100))return false;
    }
    for(int i=Mirage;i<Count;++i)if(!canonical_float(field(m,static_cast<Key>(i)),100))return false;
    return true;
}
void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr* args,GDExtensionInt argc,
          GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    GDExtensionBool ok=argc==2 && type(args[0])==DICT && type(args[1])==INT &&
        proof(args[0],*static_cast<const int64_t*>(intern(args[1],as_int)));
    destroy(ret);from_type(BOOL)(ret,&ok);
}
}
