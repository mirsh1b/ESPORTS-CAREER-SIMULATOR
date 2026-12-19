#include "gdextension_interface.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <string>
#include <vector>
#include "cpu_dispatch.inc"
#ifdef NR_CUDA_BRIDGE
#include "../cuda_core/hybrid_scheduler.h"
#endif

namespace {
using V=GDExtensionVariantType;
constexpr auto F64=GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY;
constexpr auto INT=GDEXTENSION_VARIANT_TYPE_INT;
constexpr auto SN=GDEXTENSION_VARIANT_TYPE_STRING_NAME;
constexpr auto STR=GDEXTENSION_VARIANT_TYPE_STRING;
// Godot 4.8, 64-bit standard-precision ABI. No persistent mutable game data.
struct alignas(16) Storage { unsigned char bytes[64]{}; void *ptr(){return bytes;} };
GDExtensionInterfaceGetProcAddress api;
GDExtensionClassLibraryPtr library;
GDExtensionInterfaceVariantGetType type;
GDExtensionInterfaceGetVariantToTypeConstructor to_type;
GDExtensionInterfaceGetVariantFromTypeConstructor from_type;
GDExtensionInterfaceVariantGetPtrConstructor ctor;
GDExtensionInterfaceVariantGetPtrDestructor dtor;
GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
GDExtensionInterfaceStringNewWithUtf8Chars str_new;
GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst f_index;
GDExtensionInterfacePackedFloat64ArrayOperatorIndex f_write;
GDExtensionInterfaceVariantDestroy destroy;
GDExtensionPtrBuiltInMethod f_size,f_resize;
Storage class_name;
bool registered=false;
template<class T>T proc(const char *n){return reinterpret_cast<T>(api(n));}
struct Name {Storage s;explicit Name(const char*n){name_new(s.ptr(),n,false);}~Name(){dtor(SN)(s.ptr());}void*ptr(){return s.ptr();}};
struct Value {Storage s;V t;explicit Value(V k):t(k){ctor(k,0)(s.ptr(),nullptr);}Value(V k,GDExtensionConstVariantPtr v):t(k){to_type(k)(s.ptr(),const_cast<void*>(v));}~Value(){dtor(t)(s.ptr());}void*ptr(){return s.ptr();}};
int64_t size(void*p){int64_t n=0;f_size(p,nullptr,&n,0);return n;}
bool resize(void*p,int64_t n){GDExtensionConstTypePtr a[]={&n};int64_t err=0;f_resize(p,a,&err,1);return err==0&&size(p)==n;}
bool integer(double v,double lo,double hi){return std::isfinite(v)&&v>=lo&&v<=hi&&std::trunc(v)==v;}
bool flag(double v){return v==0||v==1;}
GDExtensionInterfaceObjectMethodBindPtrcall ptrcall;
GDExtensionInterfaceObjectCastTo cast;
GDExtensionInterfaceVariantGetObjectInstanceId object_id;
GDExtensionInterfaceObjectGetInstanceFromId object_from_id;
GDExtensionMethodBindPtr randf_bind,range_bind;
void *rng_tag;
constexpr auto OBJ=GDEXTENSION_VARIANT_TYPE_OBJECT;
// Native round loop. All stochastic choices use the owning Godot RNG.
// Header: model, CT, tactics 0/1/2, emergency, decider, cohesion 0/1,
// morale 0/1, meta, chemistry, then directed chemistry factors (100).
// Captain quality follows chemistry. Each participant: 22 live/static scalars
// plus three phases of 19 exact power terms and one contact weight.
constexpr int HEADER=114, STRIDE=82;
constexpr int ROUND_TIMER_START_KILLS=6;
constexpr double ROUND_TIMER_EXPIRE_CHANCE=0.25;
constexpr int MAX_PLANT_STEP=9;
constexpr int ROUND_TRACE_MAX_VALUES=384;
struct Side {
    int a[5],n=5;
    bool has(int v) const {for(int i=0;i<n;++i)if(a[i]==v)return true;return false;}
    void remove(int v){for(int i=0;i<n;++i)if(a[i]==v){for(int j=i+1;j<n;++j)a[j-1]=a[j];--n;return;}}
};
// output: winner, reason, planted, clutch0, clutch1, plant_step; seven fields per event:
// kind, actor, victim, helper, flags (utility=1,flash=2,HS=4,trade=8), damage, traded victim.
enum Event {KILL=1,PLANT=2,DEFUSE=3,EXPLODE=4,SAVE=5,SAVED_EXPLODE=6,TIME=7,HIT=8,MISS=9};
enum Reason {ELIMINATION=0,DEFUSED=1,BOMBED=2,EXPIRED=3};
struct RoundRng {
    void *obj;
    double f() const {double v=0;ptrcall(randf_bind,obj,nullptr,&v);return v;}
    int range(int lo,int hi) const {int64_t a=lo,b=hi,r=0;GDExtensionConstTypePtr args[]={&a,&b};ptrcall(range_bind,obj,args,&r);return int(r);}
};
bool approx_one(double x){return x==1.0||std::abs(x-1.0)<std::max(0.00001,0.00001*std::abs(x));}
int pick(const Side &s,const double *w,const RoundRng&r){double total=0;for(int j=0;j<s.n;++j)total+=w[s.a[j]];double roll=r.f()*total;for(int j=0;j<s.n;++j){roll-=w[s.a[j]];if(roll<=0.0)return s.a[j];}return s.a[s.n-1];}
double duel(double a,double b,int numbers,int model){
    double x=model==1?(a-b)/30.0+double(numbers)*0.10:(a-b)/39.0+double(numbers)*0.065;
    return std::clamp(1.0/(1.0+std::exp(-std::clamp(x,-8.0,8.0))),0.04,0.96);
}
double power(const double *p,const double *t,int util,int phase,bool ct,int tactic,double morale,double cohesion,bool meta,int model){
    double v=t[0]+p[4]+p[5]+p[6]+t[1]+morale+cohesion*5.0;
    v+=t[2];v+=p[2]?5.0:0.0;v+=double(util)*2.0;
    v+=t[3];v+=t[4];v+=t[5];v+=t[6];v+=util>0?t[7]:0.0;v+=t[8];
    if(ct){v+=t[9];v+=t[10];}v+=t[11];
    if(meta){if(ct)v+=t[12];if(tactic==0)v+=t[13];else if(tactic==1&&phase==0)v+=t[14];else if(tactic==2&&phase!=0)v+=t[15];}
    if(tactic==1)v+=phase==0?5.0:-4.0;else if(tactic==2)v+=phase==0?-2.0:4.0;
    if(model>=4)v+=t[18];
    return std::max(8.0,v*t[16]+t[17]);
}
bool round_input(const double*p,int64_t n){
    if(n!=HEADER+10*STRIDE)return false;
    if(!nr_cpu::bounded(p,static_cast<size_t>(n),1e9))return false;
    if(!integer(p[0],1,7)||!flag(p[1])||!integer(p[2],0,2)||!integer(p[3],0,2)||!flag(p[4])||!integer(p[5],-1,1)||(p[4]&&p[5]<0)||!flag(p[10])||!flag(p[11]))return false;
    for(int i=12;i<112;++i)if(p[i]<=0||p[i]>2)return false;
    for(int i=0;i<10;++i){const double*q=p+HEADER+i*STRIDE;
      if(!integer(q[0],0,3)||!flag(q[1])||!flag(q[2])||!integer(q[3],0,7)||!flag(q[11])||q[12]<0||q[12]>1||q[13]<=0||q[14]<=0||q[15]<0||q[15]>1||q[16]<0||q[16]>1||q[17]<0||q[17]>1)return false;
      for(int phase=0;phase<3;++phase)if(q[22+phase*20+19]<=0)return false;
    }return true;
}
// Each duel resolves one elimination. Reserve room for the complete ordered
// kill ledger plus objective events in the checked trace ABI.
struct RoundTrace {
    std::array<double,ROUND_TRACE_MAX_VALUES> data;
    size_t length=6;
    bool complete=true;
    void event(int kind,int a,int b,int helper,int flags,int damage,int prev) {
        if(length+7>data.size()){complete=false;return;}
        const double values[]={double(kind),double(a),double(b),double(helper),double(flags),double(damage),double(prev)};
        std::copy_n(values,7,data.data()+length);length+=7;
    }
};
void simulate(const double*p,const RoundRng&r,RoundTrace&out){
    int model=int(p[0]),ct=int(p[1]),tt=1-ct,tactics[]={int(p[2]),int(p[3])};
    bool emergency=p[4]!=0,meta=p[10]!=0,chem=p[11]!=0;
    int decider=int(p[5]);const double*coh=p+6,*mor=p+8,*pairs=p+12,*captain=p+112;
    auto factor=[&](int a,int b){return chem&&a>=0&&b>=0?pairs[a*10+b]:1.0;};
    Side alive[2]={{{0,1,2,3,4},5},{{5,6,7,8,9},5}};
    const double*rows[10];int util[10];for(int i=0;i<10;++i){rows[i]=p+HEADER+i*STRIDE;util[i]=int(rows[i][3]);}
    int clutch[2]={-1,-1},winner=-1,reason=ELIMINATION,step=0,plant_step=-1,last_killer=-1,last_loser=-1,last_victim=-1;
    bool planted=false;double powers[10]{},contacts[10]{},weights[10]{},cached[10]{};
    int keys[10];std::fill_n(keys,10,-1);
    auto event=[&](int kind,int a=-1,int b=-1,int helper=-1,int flags=0,int damage=0,int prev=-1){out.event(kind,a,b,helper,flags,damage,prev);};
    while(winner<0){
        if(!alive[0].n||!alive[1].n){
            if(!alive[ct].n){winner=tt;reason=ELIMINATION;}
            else if(planted){int d=alive[ct].a[0];
                if(model>=4){double best=-std::numeric_limits<double>::infinity();for(int j=0;j<alive[ct].n;++j){int m=alive[ct].a[j];if(rows[m][21]>best){best=rows[m][21];d=m;}}}
                else for(int j=0;j<alive[ct].n;++j)if(rows[alive[ct].a[j]][1]){d=alive[ct].a[j];break;}
                if(step-plant_step<=(rows[d][1]?4:3)){winner=ct;reason=DEFUSED;event(DEFUSE,d);}else{winner=tt;reason=BOMBED;event(EXPLODE);}}
            else{winner=ct;reason=ELIMINATION;}break;
        }
        // Plant probability has no observable effect before eligibility, after
        // planting, or in emergency rounds. Skip pure work, never RNG draws.
        if(!emergency&&!planted&&step>=(model>=4?3:2)){
            const double base=tactics[tt]==1?0.42:(tactics[tt]==2?0.28:0.34);
            double plant_chance;
            if(model>=4){int count=0;for(int j=0;j<alive[tt].n;++j)count+=util[alive[tt].a[j]];
                plant_chance=std::clamp(base+0.065*double(alive[tt].n-alive[ct].n)+0.05*(captain[tt]-captain[ct])+0.008*double(std::min(count,5)),0.08,0.75);
                double cover=0;for(int j=0;j<alive[ct].n;++j)cover+=rows[alive[ct].a[j]][19];
                plant_chance=std::clamp(plant_chance+std::clamp((2.3-cover)*0.025,-0.04,0.06),0.08,0.75);
            }else plant_chance=std::clamp(base+0.065*double(alive[tt].n-alive[ct].n),0.08,0.75);
            if(r.f()<plant_chance){int planter=alive[tt].a[alive[tt].n-1];
                if(model>=4){double best=-std::numeric_limits<double>::infinity();for(int j=0;j<alive[tt].n;++j){int m=alive[tt].a[j];if(rows[m][20]>best){best=rows[m][20];planter=m;}}}
                planted=true;plant_step=step;event(PLANT,planter);}
        }
        if(planted&&step-plant_step>=4){winner=tt;reason=BOMBED;event(EXPLODE);break;}
        if(!emergency&&planted&&alive[ct].n<=2&&alive[tt].n>=alive[ct].n+2&&step-plant_step>=2){bool valuable=false;for(int j=0;j<alive[ct].n;++j)if(rows[alive[ct].a[j]][0]>=2)valuable=true;
            if(valuable){
                double save=0.65;if(model>=4){bool kit=false;for(int j=0;j<alive[ct].n;++j)kit=kit||rows[alive[ct].a[j]][1];save=std::clamp(0.65+0.06*double(alive[tt].n-alive[ct].n-2)-0.20*(captain[ct]-0.5)-(kit?0.08:0.0),0.35,0.85);}
                if(r.f()<save){for(int j=0;j<alive[ct].n;++j)event(SAVE,alive[ct].a[j]);winner=tt;reason=BOMBED;event(SAVED_EXPLODE);break;}
            }}
        if(!emergency&&!planted&&step>=ROUND_TIMER_START_KILLS&&r.f()<ROUND_TIMER_EXPIRE_CHANCE){winner=ct;reason=EXPIRED;event(TIME);break;}
        for(int side=0;side<2;++side)if(alive[side].n==1&&alive[1-side].n>=2)clutch[side]=alive[side].a[0];
        int phase=step<3?0:(step<4?1:2);
        // Only utility and phase change combat power inside a round. Clutch
        // is deliberately applied after the cached base, on every encounter.
        for(int side=0;side<2;++side)for(int j=0;j<alive[side].n;++j){
            int i=alive[side].a[j];auto q=rows[i];auto t=q+22+phase*20;
            const int key=phase*8+util[i];
            if(keys[i]!=key){keys[i]=key;cached[i]=power(q,t,util[i],phase,side==ct,tactics[side],mor[side],coh[side],meta,model);contacts[i]=t[19];}
            powers[i]=cached[i];if(alive[side].n==1)powers[i]+=q[7];
        }
        int first=pick(alive[0],contacts,r),second=pick(alive[1],contacts,r);
        int killer=r.f()<duel(powers[first],powers[second],alive[0].n-alive[1].n,model)?first:second,victim=killer==first?second:first;
        bool trade=false;
        if(last_killer>=0&&last_loser>=0&&alive[last_loser].n&&alive[1-last_loser].has(last_killer)){
            auto &mates=alive[last_loser];double tf=1.0;if(chem&&last_victim>=0){double sum=0;for(int j=0;j<mates.n;++j)sum+=factor(last_victim,mates.a[j]);tf=sum/double(mates.n);}
            double tc=std::clamp((0.07+coh[last_loser]*0.17+rows[mates.a[0]][8]*0.0015)*std::min(1.0,double(mates.n)/3.0),0.03,0.42);
            if(r.f()<tc*tf){int trader;if(chem){for(int j=0;j<mates.n;++j){int m=mates.a[j];weights[m]=contacts[m]*factor(last_victim,m);}trader=pick(mates,weights,r);}else trader=pick(mates,contacts,r);
                double retaliation=duel(powers[trader],powers[last_killer],mates.n-alive[1-last_loser].n,model);
                if(r.f()<std::clamp(retaliation*rows[last_killer][9]*(model>=4?rows[last_killer][18]:1.0),0.03,0.97)){killer=trader;victim=last_killer;trade=true;}}}
        if(emergency){killer=decider==0?first:second;victim=decider==0?second:first;trade=false;}
        int att=killer/5,def=1-att,helper=-1;bool utility=false,flash=false;
        Side candidates=alive[att];candidates.remove(killer);
        if(model>=3){int count=candidates.n;double quality=0;for(int j=0;j<count;++j)quality+=rows[candidates.a[j]][12];
            if(count&&r.f()<std::clamp(0.20+0.12*(quality/double(count))+0.035*double(count-1)+0.04*coh[att]+(trade?0.02:0.0),0.0,0.46)){
                for(int j=0;j<count;++j){int m=candidates.a[j];weights[m]=rows[m][util[m]>0?14:13]*factor(killer,m);}helper=pick(candidates,weights,r);
                utility=util[helper]>0&&r.f()<rows[helper][15];if(utility){--util[helper];flash=r.f()<rows[helper][16];}}}
        else{
            for(int j=0;j<alive[att].n;++j){int m=alive[att].a[j];if(m!=killer&&util[m]>0&&r.f()<rows[m][10]*factor(killer,m)){helper=m;--util[m];utility=true;flash=rows[m][11]||r.f()<0.35;break;}}
            if(helper<0&&alive[att].n>1&&r.f()<0.31){bool weighted=false;if(chem){for(int j=0;j<candidates.n;++j){int m=candidates.a[j];weights[m]=factor(killer,m);weighted=weighted||!approx_one(weights[m]);}}
                helper=weighted?pick(candidates,weights,r):candidates.a[r.range(0,candidates.n-1)];}}
        int damage=helper<0||flash?0:r.range(model>=3?41:22,model>=3?65:38);
        bool hs=r.f()<rows[killer][17];
        event(KILL,killer,victim,helper,int(utility)|int(flash)*2|int(hs)*4|int(trade)*8,damage,trade?last_victim:-1);
        alive[def].remove(victim);last_killer=killer;last_loser=def;last_victim=victim;++step;
    }
    out.data[0]=winner;out.data[1]=reason;out.data[2]=planted;out.data[3]=clutch[0];out.data[4]=clutch[1];out.data[5]=plant_step;
}
#include "trace_validation.inc"
#include "terminal_trace.inc"
int terminal_contract_marker;
void call_round(void* checked,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;Value result(F64);
    auto finish=[&](){destroy(ret);from_type(F64)(ret,result.ptr());};
    if(argc!=2||type(args[0])!=F64||type(args[1])!=OBJ){finish();return;}
    Value data(F64,args[0]);auto n=size(data.ptr());auto rng=object_from_id(object_id(args[1]));
    if(!rng||!cast(rng,rng_tag)||n!=HEADER+10*STRIDE){finish();return;}
    const double*p=f_index(data.ptr(),0);if(!p||!round_input(p,n)){finish();return;}
    RoundTrace out;simulate(p,RoundRng{rng},out);
    const auto length=int64_t(out.length);
    const bool valid=out.complete&&(checked==&terminal_contract_marker
        ?terminal_trace_valid(out.data.data(),length,int(p[1]),int(p[0]),p[4]!=0,int(p[5]))
        :(!checked||trace_valid(out.data.data(),length)));
    if(valid&&resize(result.ptr(),length)){
        if(auto* dest=f_write(result.ptr(),0)){std::copy_n(out.data.data(),out.length,dest);finish();return;}
    }
    // Never return a partially allocated trace after a failed resize/write.
    // The GDScript owner restores its RNG and uses the ordinary engine.
    Value empty(F64);destroy(ret);from_type(F64)(ret,empty.ptr());
}
#include "dm_combat.inc"
#include "cuda_bridge.inc"
void init(void*,GDExtensionInitializationLevel level){
    if(level!=GDEXTENSION_INITIALIZATION_SCENE)return;
#define LOAD(var,T,key) var=proc<T>(key);if(!var)return
    LOAD(type,GDExtensionInterfaceVariantGetType,"variant_get_type");
    LOAD(to_type,GDExtensionInterfaceGetVariantToTypeConstructor,"get_variant_to_type_constructor");
    LOAD(from_type,GDExtensionInterfaceGetVariantFromTypeConstructor,"get_variant_from_type_constructor");
    LOAD(ctor,GDExtensionInterfaceVariantGetPtrConstructor,"variant_get_ptr_constructor");
    LOAD(dtor,GDExtensionInterfaceVariantGetPtrDestructor,"variant_get_ptr_destructor");
    LOAD(name_new,GDExtensionInterfaceStringNameNewWithLatin1Chars,"string_name_new_with_latin1_chars");
    LOAD(str_new,GDExtensionInterfaceStringNewWithUtf8Chars,"string_new_with_utf8_chars");
    LOAD(f_index,GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst,"packed_float64_array_operator_index_const");
    LOAD(f_write,GDExtensionInterfacePackedFloat64ArrayOperatorIndex,"packed_float64_array_operator_index");
    LOAD(destroy,GDExtensionInterfaceVariantDestroy,"variant_destroy");
    LOAD(ptrcall,GDExtensionInterfaceObjectMethodBindPtrcall,"object_method_bind_ptrcall");
    LOAD(cast,GDExtensionInterfaceObjectCastTo,"object_cast_to");
    LOAD(object_id,GDExtensionInterfaceVariantGetObjectInstanceId,"variant_get_object_instance_id");
    LOAD(object_from_id,GDExtensionInterfaceObjectGetInstanceFromId,"object_get_instance_from_id");
#undef LOAD
    auto builtin=proc<GDExtensionInterfaceVariantGetPtrBuiltinMethod>("variant_get_ptr_builtin_method");
    auto register_class=proc<GDExtensionInterfaceClassdbRegisterExtensionClass6>("classdb_register_extension_class6");
    auto register_method=proc<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method");
    if(!builtin||!register_class||!register_method)return;
    Name size_name("size"),resize_name("resize"),parent("RefCounted"),method("combat"),empty(""),out("result"),a0("inputs"),a1("rng"),rng_class("RandomNumberGenerator"),randf("randf"),range("randi_range");
    auto bind=proc<GDExtensionInterfaceClassdbGetMethodBind>("classdb_get_method_bind");
    randf_bind=bind(rng_class.ptr(),randf.ptr(),191475506);range_bind=bind(rng_class.ptr(),range.ptr(),50157827);
    rng_tag=proc<GDExtensionInterfaceClassdbGetClassTag>("classdb_get_class_tag")(rng_class.ptr());
    if(!randf_bind||!range_bind||!rng_tag)return;
    f_size=builtin(F64,size_name.ptr(),3173160232);f_resize=builtin(F64,resize_name.ptr(),848867239);
    if(!f_size||!f_resize)return;
    name_new(class_name.ptr(),"NRNativeRoundV1",false);
    GDExtensionClassCreationInfo6 info{};info.is_abstract=true;info.is_exposed=true;info.free_instance_func=[](void*,GDExtensionClassInstancePtr){};
    register_class(library,class_name.ptr(),parent.ptr(),&info);registered=true;
    Storage hint;str_new(hint.ptr(),"");
    auto prop=[&](V t,Name&n){return GDExtensionPropertyInfo{t,n.ptr(),empty.ptr(),0,hint.ptr(),6};};
    GDExtensionPropertyInfo r=prop(F64,out),args[]={prop(F64,a0),prop(OBJ,a1)};args[1].class_name=rng_class.ptr();
    GDExtensionClassMethodArgumentMetadata meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
    GDExtensionClassMethodInfo mi{};mi.name=method.ptr();mi.call_func=call_round;mi.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;mi.has_return_value=true;mi.return_value_info=&r;mi.argument_count=2;mi.arguments_info=args;mi.arguments_metadata=meta;
    register_method(library,class_name.ptr(),&mi);
    // New capability: validation occurs before the trace crosses into GDScript.
    // Keep the original entry point for existing payload consumers.
    Name checked_method("combat_checked"),v2_method("combat_v2"),validate_method("validate_trace"),
        terminal_method("combat_terminal_v1"),validate_terminal_method("validate_terminal_v1");
    mi.name=checked_method.ptr();mi.method_userdata=&registered;
    register_method(library,class_name.ptr(),&mi);
    mi.name=v2_method.ptr();mi.method_userdata=&registered;mi.call_func=call_round;
    register_method(library,class_name.ptr(),&mi);
    mi.name=terminal_method.ptr();mi.method_userdata=&terminal_contract_marker;
    register_method(library,class_name.ptr(),&mi);
    GDExtensionPropertyInfo validation_result=prop(INT,out);
    mi.name=validate_method.ptr();mi.method_userdata=nullptr;mi.call_func=call_validate;
    mi.return_value_info=&validation_result;mi.argument_count=1;
    register_method(library,class_name.ptr(),&mi);
    mi.name=validate_terminal_method.ptr();mi.call_func=call_validate_terminal;
    register_method(library,class_name.ptr(),&mi);
    Name dm_method("dm_slice_v1");
    mi.name=dm_method.ptr();mi.method_userdata=nullptr;mi.call_func=call_dm_slice;
    mi.return_value_info=&r;mi.argument_count=2;mi.arguments_info=args;mi.arguments_metadata=meta;
    register_method(library,class_name.ptr(),&mi);
#ifdef NR_CUDA_BRIDGE
    const char* cuda_names[]={"cuda_mode","cuda_offer","cuda_observe","cuda_pressure","cuda_metrics","cuda_offer_wave","cuda_observe_wave","cuda_reject","cuda_available","cuda_wave_capacity"};
    mi.call_func=call_cuda;mi.argument_count=1;mi.return_value_info=&r;
    static_assert(sizeof(cuda_names)/sizeof(cuda_names[0])==sizeof(cuda_ops)/sizeof(cuda_ops[0]),"CUDA registration mismatch");
    for(size_t i=0;i<sizeof(cuda_names)/sizeof(cuda_names[0]);++i){
        Name cuda_name(cuda_names[i]);mi.name=cuda_name.ptr();mi.method_userdata=&cuda_ops[i];
        register_method(library,class_name.ptr(),&mi);
    }
#endif
    dtor(STR)(hint.ptr());
}
void deinit(void*,GDExtensionInitializationLevel level){
    if(level==GDEXTENSION_INITIALIZATION_SCENE&&registered){
#ifdef NR_CUDA_BRIDGE
        nr_hybrid_shutdown();
#endif
        proc<GDExtensionInterfaceClassdbUnregisterExtensionClass>("classdb_unregister_extension_class")(library,class_name.ptr());
        dtor(SN)(class_name.ptr());registered=false;
    }
}
}
#ifdef _WIN32
#define EXPORT __declspec(dllexport)
#else
#define EXPORT __attribute__((visibility("default")))
#endif
extern "C" EXPORT GDExtensionBool nr_native_round_init(GDExtensionInterfaceGetProcAddress p,GDExtensionClassLibraryPtr lib,GDExtensionInitialization*i){api=p;library=lib;i->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE;i->userdata=nullptr;i->initialize=init;i->deinitialize=deinit;return true;}
