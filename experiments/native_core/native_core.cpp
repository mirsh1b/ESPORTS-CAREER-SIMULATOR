#include <vector>
#include <string>
#include <unordered_set>
#include <bit>
#include "gdextension_interface.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <memory>
#include <new>
#include <string_view>
#include <initializer_list>
#include <functional>
#include "cpu_dispatch.inc"
#include "cuda_driver_probe.inc"
#if defined(_WIN32)
#include <bcrypt.h>
#include <mutex>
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
uint32_t append_hash(uint32_t h,std::string_view s){for(unsigned char c:s)h=h*33u+c;return h;}
// All callers use nonnegative, validated days/phase indices. Preserve the
// exact decimal ASCII bytes of std::to_string without allocating strings.
uint32_t append_decimal(uint32_t h,uint32_t value){
    char digits[10];char* const end=digits+sizeof(digits);char* at=end;
    do{*--at=static_cast<char>('0'+value%10u);value/=10u;}while(value);
    return append_hash(h,std::string_view(at,static_cast<size_t>(end-at)));
}
uint32_t day_prefix(uint32_t h,int day){return append_decimal(h*33u+'/',static_cast<uint32_t>(day))*33u+'/';}
// DJB2 continuation for a fixed suffix is affine modulo 2^32:
// append(h,s) == h * 33^s.size() + append(0,s).
// Compute immutable salts once, not once per candidate in a ranked batch.
struct HashSuffix {
    uint32_t scale=1,offset=0;
    constexpr uint32_t apply(uint32_t h) const {return h*scale+offset;}
    constexpr HashSuffix then(HashSuffix next) const {
        return {scale*next.scale,offset*next.scale+next.offset};
    }
};
constexpr HashSuffix suffix(std::string_view s){
    HashSuffix result{};
    for(unsigned char c:s){result.scale*=33u;result.offset=result.offset*33u+c;}
    return result;
}
HashSuffix decimal_suffix(uint32_t value){
    const auto offset=append_decimal(0,value);
    return {append_decimal(1,value)-offset,offset};
}
uint32_t mix(uint32_t x){x=(x^(x>>16))*0x45d9f3bu;x=(x^(x>>16))*0x45d9f3bu;return x^(x>>16);}
int roll(uint32_t h,std::string_view s,int mod){return int(mix(append_hash(h,s))%uint32_t(mod));}
// Write directly into the newly allocated Godot result. Never expose a
// partially written array: call_compute publishes only complete results.
struct PackedOutput {
    double* data;
    size_t capacity;
    size_t used=0;
    bool overflow=false;
    void push_back(double value){if(used>=capacity){overflow=true;return;}data[used++]=value;}
    void append(std::initializer_list<double> values){for(double value:values)push_back(value);}
    size_t size() const{return used;}
    bool complete() const{return !overflow&&used==capacity;}
};
// 0: Exact exhaustive 5v5 balancing, preserving original mask traversal and ties.
// Candidate masks are compact, and every candidate adds selected weights in
// the original index order. SIMD lanes are independent candidates, not a
// horizontal sum; therefore floating-point rounding and tie order are kept.
// Consume set bits from least to most significant; the selected-player
// addition order is unchanged, with no branches for unselected players.
double selected_sum(unsigned mask,const double *weights,double sum){
#if defined(__GNUC__) || defined(__clang__)
    while(mask){
        const unsigned j=static_cast<unsigned>(__builtin_ctz(mask));
        sum+=weights[j];mask&=mask-1;
    }
#else
    for(unsigned j=0;mask;++j,mask>>=1)if(mask&1u)sum+=weights[j];
#endif
    return sum;
}
int balance_scalar(const uint16_t *masks,size_t count,const double *weights,double fixed,double total) {
    double best=std::numeric_limits<double>::infinity();int chosen=-1;
    for(size_t i=0;i<count;++i) {
        const unsigned mask=masks[i];
        const double sum=selected_sum(mask,weights,fixed);
        const double gap=std::abs(2.0*sum-total);
        if(gap<best){best=gap;chosen=int(mask);}
    }
    return chosen;
}
#if (defined(__GNUC__) || defined(__clang__)) && defined(__x86_64__)
__attribute__((target("avx2"),noinline))
int balance_avx2(const uint16_t *masks,size_t count,const double *weights,int nr,double fixed,double total) {
    double best=std::numeric_limits<double>::infinity();int chosen=-1;
    const auto zero=_mm256_setzero_si256();
    const auto abs_mask=_mm256_castsi256_pd(_mm256_set1_epi64x(INT64_C(0x7fffffffffffffff)));
    const auto total_v=_mm256_set1_pd(total);
    const auto twice=_mm256_set1_pd(2.0);
    size_t i=0;
    for(;count-i>=4;i+=4) {
        const auto mask=_mm256_set_epi64x(masks[i+3],masks[i+2],masks[i+1],masks[i]);
        auto sum=_mm256_set1_pd(fixed);
        for(int j=0;j<nr;++j) {
            const auto bit=_mm256_set1_epi64x(INT64_C(1)<<j);
            const auto absent=_mm256_cmpeq_epi64(_mm256_and_si256(mask,bit),zero);
            const auto added=_mm256_add_pd(sum,_mm256_set1_pd(weights[j]));
            // Unselected values leave the original accumulator untouched.
            sum=_mm256_blendv_pd(added,sum,_mm256_castsi256_pd(absent));
        }
        const auto gap=_mm256_and_pd(_mm256_sub_pd(_mm256_mul_pd(twice,sum),total_v),abs_mask);
        alignas(32) double gaps[4];
        _mm256_store_pd(gaps,gap);
        for(size_t lane=0;lane<4;++lane)if(gaps[lane]<best){best=gaps[lane];chosen=masks[i+lane];}
    }
    for(;i<count;++i) {
        const unsigned mask=masks[i];
        const double sum=selected_sum(mask,weights,fixed);
        const double gap=std::abs(2.0*sum-total);
        if(gap<best){best=gap;chosen=int(mask);}
    }
    return chosen;
}
#endif
// Six possible fixed-party sizes. The total is C(10,5)+C(9,4)+
// C(8,3)+C(7,2)+C(6,1)+C(5,0)=462. Immutable shared data, no per-lobby
// enumeration or synchronization. Ascending numeric masks retain ties.
struct BalanceMasks {
    std::array<uint16_t,462> masks{};
    std::array<size_t,6> offsets{},counts{};
};
constexpr BalanceMasks make_balance_masks(){
    BalanceMasks result{};size_t at=0;
    for(unsigned nf=0;nf<=5;++nf){
        result.offsets[nf]=at;
        const unsigned end=1u<<(10-nf);
        for(unsigned mask=0;mask<end;++mask){
            unsigned bits=0;for(unsigned v=mask;v;v>>=1)bits+=v&1u;
            if(bits!=5-nf)continue;
            result.masks[at++]=static_cast<uint16_t>(mask);
            ++result.counts[nf];
        }
    }
    return result;
}
constexpr auto BALANCE_MASKS=make_balance_masks();
static_assert(BALANCE_MASKS.counts[0]==252&&BALANCE_MASKS.counts[1]==126&&
              BALANCE_MASKS.counts[2]==56&&BALANCE_MASKS.counts[3]==21&&
              BALANCE_MASKS.counts[4]==6&&BALANCE_MASKS.counts[5]==1&&
              BALANCE_MASKS.offsets[5]+BALANCE_MASKS.counts[5]==BALANCE_MASKS.masks.size(),
              "Invalid exact balance mask table");
bool balance(const double *p,int64_t n,PackedOutput&out){
    if(n!=20)return false;
    int fixed[10],rest[10],nf=0,nr=0;double total=0,fixed_sum=0;
    double weights[10];
    for(int i=0;i<10;++i){
        if(!std::isfinite(p[i])||std::abs(p[i])>1e12||!flag(p[10+i]))return false;
        total+=p[i];
        if(p[10+i]){fixed[nf++]=i;fixed_sum+=p[i];}
        else {rest[nr]=i;weights[nr++]=p[i];}
    }
    if(nf>5)return false;
    const auto* masks=BALANCE_MASKS.masks.data()+BALANCE_MASKS.offsets[nf];
    const size_t count=BALANCE_MASKS.counts[nf];
    int chosen;
#if (defined(__GNUC__) || defined(__clang__)) && defined(__x86_64__)
    static const bool avx2=nr_cpu::avx2_enabled();
    if(avx2&&count>=32)chosen=balance_avx2(masks,count,weights,nr,fixed_sum,total);
    else
#endif
    chosen=balance_scalar(masks,count,weights,fixed_sum,total);
    if(chosen<0)return false;
    for(int j=0;j<nf;++j)out.push_back(fixed[j]);
    for(int j=0;j<nr;++j)if(chosen&(1<<j))out.push_back(rest[j]);
    for(int j=0;j<nr;++j)if(!(chosen&(1<<j)))out.push_back(rest[j]);
    return out.size()==10;
}
// 1: Ranked intent only, not availability. Current category and reactions
// supplied by the caller; no mutation, no persistent snapshots of NPC status.
// Header [day,minute], records [Godot String.hash(),category,marathon,chase].
bool ranked(const double*p,int64_t n,PackedOutput&out){
    if(n<6||(n-2)%4||!integer(p[0],1,10000000)||!integer(p[1],0,1439))return false;
    int day=int(p[0]),minute=int(p[1]);
    const bool weekend=(day%7)>=5; // Tuesday on day 1; Sunday=6, Monday=0.
    const double hour=double(minute)/60.0;
    const double peak=std::exp(-std::pow((hour-19.5)/5.5,2.0));
    constexpr auto origin=suffix("/0/mode/FACEIT");
    constexpr auto weekend_salt=suffix("/weekend-interest");
    const auto date=suffix("/").then(decimal_suffix(static_cast<uint32_t>(day)));
    const auto daily=date.then(suffix("/mode/FACEIT"));
    const auto arrival=date.then(suffix("/ranked-arrival/")).then(decimal_suffix(static_cast<uint32_t>(minute/15)));
    const double bases[]={16,20,25,38,35,28,31,24,22,15}; // T1,T2,T3,GRINDER,TALENT,SEMI_PRO,STREAMER,STUDENT,CASUAL,VETERAN
    for(int64_t i=2;i<n;i+=4){
        if(!integer(p[i],0,4294967295.0)||!integer(p[i+1],0,9)||!flag(p[i+2])||!flag(p[i+3]))return false;
        auto h=uint32_t(p[i]);int kind=int(p[i+1]);
        double interest=0.60+0.004*double(mix(origin.apply(h))%101u)+0.006*double(mix(daily.apply(h))%101u);
        double wi=1.0;if(weekend){double base=kind<3?1.25:((kind==3||kind==4||kind==6)?1.45:1.70);wi=base+double((uint64_t(weekend_salt.apply(h))*1103515245ull+12345ull)%31ull)/100.0;}
        double chance=bases[kind]*(0.50+0.65*peak)*interest*wi;
        if(p[i+2])chance*=1.6;
        if(p[i+3])chance*=1.35;
        out.push_back(int(mix(arrival.apply(h))%100u)<std::clamp(int(std::round(chance)),3,85)?1.0:0.0);
    }
    return true;
}
// 2: Motivation formula only. The live plan flag is supplied each call.
// Header day, records [Godot String.hash(), active plan].
bool motivation(const double*p,int64_t n,PackedOutput&out){
    if(n<3||(n-1)%2||!integer(p[0],1,10000000))return false;
    int day=int(p[0]);
    for(int64_t i=1;i<n;i+=2){
        if(!integer(p[i],0,4294967295.0)||!flag(p[i+1]))return false;
        auto h=uint32_t(p[i]);int phase=(day+roll(h,"/routine-offset",28))/28;
        double base=0.85+double(roll(h,"/discipline",31))/100.0;
        if(mix(append_decimal(append_hash(h,"/routine/"),static_cast<uint32_t>(phase)))%100u<8u)base*=0.30;
        if(p[i+1])base*=base>=0.65?1.35:1.05;
        out.push_back(std::clamp(base,0.20,1.55));
    }
    return true;
}
// 3: Exact cached FACEIT round power combination. Immutable terms 0..17;
// dynamic form, variation, condition, morale, cohesion, armor, utility,
// CT flag, meta flag, tactic (0 other,1 balanced,2 fast,3 default), step.
bool powers(const double*p,int64_t n,PackedOutput&out){
    if(n<29||n%29)return false;
    for(int64_t i=0;i<n;i+=29){const double*t=p+i;
        if(!nr_cpu::bounded(t,29,1e12))return false;
        if(!flag(t[23])||!integer(t[24],0,100)||!flag(t[25])||!flag(t[26])||!integer(t[27],0,3)||!integer(t[28],0,10000))return false;
        double value=t[0]+t[18]+t[19]+t[20]+t[1]+t[21]+t[22]*5.0;
        value+=t[2];value+=t[23]?5.0:0.0;value+=t[24]*2.0;
        value+=t[3];value+=t[4];value+=t[5];value+=t[6];value+=t[24]>0?t[7]:0.0;value+=t[8];
        if(t[25]){value+=t[9];value+=t[10];}value+=t[11];
        if(t[26]){if(t[25])value+=t[12];if(t[27]==1)value+=t[13];else if(t[27]==2&&t[28]<3)value+=t[14];else if(t[27]==3&&t[28]>=3)value+=t[15];}
        if(t[27]==2)value+=t[28]<3?5.0:-4.0;else if(t[27]==3)value+=t[28]<3?-2.0:4.0;
        out.push_back(std::max(8.0,value*t[16]+t[17]));
    }
    return true;
}
// 4: Pure day profile. No availability, injury, quota usage or live career
// state is frozen; caller keys the cache by identity, day, category/reaction.
// [identity hash, day, category, CHASE, starter, special chronotype] ->
// [day type, window start/end, daily quota, day off, errand start/length,
// FACEIT interest, DM interest, weekend interest].
int pos(int x,int m){int r=x%m;return r<0?r+m:r;}
int personal(uint32_t h,std::string_view s,int mod){return int((uint64_t(append_hash(h*33u+'/',s))*1103515245ull+12345ull)%uint64_t(mod));}
int daily_roll(uint32_t prefix,std::string_view s){return int(append_hash(prefix,s)%100u);}
int life(uint32_t prefix,std::string_view s,int mod=100){return roll(prefix,s,mod);}
int nearest_half(int n){return int(std::round(double(n)/2.0));}
int chronotype(uint32_t h,int kind,bool special){
    if(special)return 1;
    if(kind<3)return 0;
    int r=int(append_hash(h,"/chronotype-v1")%100u);
    int share=(kind==3||kind==6)?40:(kind==4?25:(kind==9?10:20));
    return r<share?1:(r<share+25?2:3); // PRO=0,NIGHT=1,MORNING=2,DAY=3
}
bool daily_profile(const double*p,int64_t n,PackedOutput&out){
    if(n<6||n%6)return false;
    for(int64_t at=0;at<n;at+=6){auto q=p+at;
        if(!integer(q[0],0,4294967295.0)||!integer(q[1],1,10000000)||!integer(q[2],0,9)||!flag(q[3])||!flag(q[4])||!flag(q[5]))return false;
        uint32_t h=uint32_t(q[0]);int day=int(q[1]),kind=int(q[2]);bool weekend=day%7>=5,starter=day==1&&q[4],pro=kind<3;
        const auto today=day_prefix(h,day),origin=day_prefix(h,0);
        int type=0;int chance=daily_roll(today,"exception-v2");
        if(!starter){if(q[3])type=1;else if(pro){type=chance<4?1:(chance<9?2:0);}else if(kind==8&&!weekend&&chance<3)type=3;else if(weekend&&(kind==8||kind==7||kind==3||kind==6||kind==4||kind==5)&&chance<18)type=4;else if(chance<12)type=2;}
        int start=0,stop=0;
        if(starter&&!pro){start=480;stop=1320;}
        else if(type==3||type==4){start=420+personal(h,"marathon-start",61);stop=1410;}
        else if(type==1){start=1200+personal(h,"night-start",46);stop=270+personal(h,"night-end",61);}
        else{
            int mode=chronotype(h,kind,q[5]);
            int offset=personal(h,"queue-offset-v2",121)-60;
            int variation=day==1?daily_roll(today,"queue-jitter-v2")-50:life(today,"queue-jitter-v3",151)-75;
            int drift=offset+variation;if(type==2)drift+=(daily_roll(today,"flex-shift")-50)*3;
            int shift=day==1?personal(h,"queue-shift-v1",3):life(origin,"queue-shift-v3",3),free_time=weekend?60+personal(h,"weekend-free-time",121):0;
            if(mode==0){start=std::clamp(1020+drift-free_time,weekend?720:900,1140);stop=std::clamp(1320+nearest_half(offset)+nearest_half(variation),1200,1410);}
            else if(mode==1){start=std::clamp((19+shift)*60+drift-free_time,weekend?900:1020,1380);stop=std::clamp((4+shift)*60+nearest_half(drift),180,420);}
            else if(mode==2){start=std::clamp((5+shift)*60+drift,240,480);stop=std::clamp((15+shift)*60+nearest_half(drift)+free_time,780,weekend?1260:1080);}
            else{start=std::clamp((10+personal(h,"day-start",7))*60+drift-free_time,480,1080);stop=std::clamp((kind==8||kind==9?1320:1350)+nearest_half(offset)+nearest_half(variation),1200,1410);}
        }
        const int caps[]={2,3,4,6,5,4,5,3,3,2},off_chance[]={3,3,4,4,4,5,5,8,12,14};
        int quota=0;if(type==3||type==4)quota=8+daily_roll(today,"marathon-quota")%3;else if(type==1)quota=1+daily_roll(today,"night-quota")%2;else{
            int cap=weekend?std::min(10,caps[kind]*2):caps[kind],off=(kind==0||kind==9)?35:((kind==1||kind==8)?20:10);if(weekend)off=std::max(4,off/2);
            int r=daily_roll(today,"quota");quota=r<off?int(starter):1+int(std::floor(double((r-off)*cap)/double(100-off)));}
        bool dayoff=day!=1&&type==0&&life(today,"real-life-day-off")<off_chance[kind];
        int errand=-1,length=0,span=pos(stop-start,1440);
        if(day!=1&&type==0&&life(today,"real-life-errand")<38&&span>=240){errand=pos(start+60+life(today,"errand-start",std::max(1,span-180)),1440);length=30+15*life(today,"errand-length",7);}
        auto interest=[&](std::string_view mode){return 0.60+0.004*double(life(origin,mode,101))+0.006*double(life(today,mode,101));};
        double wi=weekend?(pro?1.25:((kind==3||kind==4||kind==6)?1.45:1.70))+double(personal(h,"weekend-interest",31))/100.0:1.0;
        out.append({double(type),double(start),double(stop),double(quota),double(dayoff),double(errand),double(length),interest("mode/FACEIT"),interest("mode/DM"),wi});
    }return true;
}
// 5: Shared player/NPC attribute growth. Credit, ceilings, fatigue quality,
// learning and weights are taken from the unchanged GDScript ledger.
bool growth(const double*p,int64_t n,PackedOutput&out){
    if(n<8||(n-5)%3)return false;
    if(!nr_cpu::bounded(p,static_cast<size_t>(n),1e9))return false;
    if(p[0]<=0||p[1]<0||p[2]<0||p[3]<0||p[4]<0)return false;
    for(int64_t i=5;i<n;i+=3){double old=p[i],ceiling=p[i+1],weight=p[i+2];
        if(weight<=0){out.push_back(old);continue;}
        double speed=0.27*std::pow(std::clamp((p[0]-old)/65.0,0.0,1.0),0.75)+0.015;speed*=p[1];
        double value=std::min(std::max(old,ceiling),old+speed*p[2]*weight*p[3]*p[4]);
        out.push_back(std::floor(value/0.001+0.5)*0.001);
    }return true;
}
// 6: Rating V2 in field-major FP64 layout. No RNG or mutable engine state.
bool rating_batch(const double*p,int64_t n,PackedOutput&out){
    if(n<8||(n-1)%7||!integer(p[0],1,1000000))return false;
    const int64_t rows=(n-1)/7;const double r=p[0];const double* a=p+1;
    if(!nr_cpu::bounded(a,static_cast<size_t>(n-1),1e9))return false;
    for(int64_t i=0;i<rows;++i){
        for(int k=0;k<7;++k)if(a[k*rows+i]<0)return false;
        const double kpr=a[i]/r,dpr=a[rows+i]/r,adr=a[2*rows+i]/r;
        const double kast=std::clamp(a[3*rows+i]/r,0.0,1.0),impact=a[4*rows+i]/r,team=a[5*rows+i]/r,objective=a[6*rows+i]/r;
        double total=0.0;
        total+=0.25*kpr/0.68;total+=0.20*adr/68.0;
        total+=0.15*std::clamp(1.0-dpr,0.0,1.0)/0.32;
        total+=0.10*kast/0.63;total+=0.15*impact/0.71;
        total+=0.10*team/0.23;total+=0.20*objective/(objective+0.12);
        out.push_back(std::floor(std::max(0.0,total)/0.01+0.5)*0.01);
    }
    return true;
}
// 7: Independent prepared attribute growth, field-major across profiles.
// 8 parameter fields, 10 old-value fields, 10 ceiling fields. Return
// the existing grow_attributes ABI per profile (old/new pairs).
bool growth_batch(const double*p,int64_t n,PackedOutput&out){
    if(n<28||n%28||!nr_cpu::bounded(p,static_cast<size_t>(n),1e9))return false;
    const int64_t rows=n/28;
    for(int64_t i=0;i<rows;++i){
        auto v=[&](int k){return p[k*rows+i];};
        if(v(0)<=0||v(1)<0||v(2)<0||v(3)<0||v(4)<0||!integer(v(7),0,1023))return false;
        const int mask=int(v(7));
        for(int k=0;k<10;++k){
            const double old=v(8+k),ceiling=std::min(v(18+k),v(5)),weight=(mask&(1<<k))?1.0:v(6);
            if(old<0||old>100||v(18+k)<1||v(18+k)>100)return false;
            if(weight<=0){out.append({-1.0,0.0});continue;}
            double speed=0.27*std::pow(std::clamp((v(0)-old)/65.0,0.0,1.0),0.75)+0.015;speed*=v(1);
            const double proposed=old+speed*v(2)*weight*v(3)*v(4);
            out.append({old,std::clamp(std::floor(proposed/0.001+0.5)*0.001,old,std::max(old,ceiling))});
        }
    }
    return true;
}
// 8: one hour of clock-only rolls for an ordered roster. No mutable
// eligibility or RNG state crosses this boundary. Inputs: day, hour, ID hashes.
// Each output row is AIM minute, four ranked rolls, four monthly rolls.
bool arrival_hour(const double* p,int64_t n,PackedOutput& out){
    if(!integer(p[0],1,10000000)||!integer(p[1],0,23))return false;
    const auto day=static_cast<int>(p[0]);
    const auto hour=static_cast<uint32_t>(p[1]);
    const auto aim=suffix("aim-minute/").then(decimal_suffix(hour));
    std::array<HashSuffix,4> ranked{},monthly{};
    for(uint32_t q=0;q<4;++q){
        const auto tick=decimal_suffix(hour*4+q);
        ranked[q]=suffix("ranked-arrival/").then(tick);
        monthly[q]=suffix("monthly-ladder/").then(tick);
    }
    for(int64_t i=2;i<n;++i){
        if(!integer(p[i],0,4294967295.0))return false;
        const auto id=static_cast<uint32_t>(p[i]);
        const auto prefix=day_prefix(id,day);
        const uint64_t interest=suffix("/ladder-interest").apply(id);
        const bool eligible_roll=(interest*1103515245ULL+12345ULL)%100<65;
        out.push_back(mix(aim.apply(prefix))%60);
        for(auto salt:ranked)out.push_back(mix(salt.apply(prefix))%10000);
        for(auto salt:monthly)out.push_back(eligible_roll?mix(salt.apply(prefix))%100:100);
    }
    return true;
}

#include "live_phase_bank.inc"
void call_compute(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;Value result(F64);
    auto finish=[&](){destroy(ret);from_type(F64)(ret,result.ptr());};
    if(argc!=2||type(args[0])!=INT||type(args[1])!=F64){finish();return;}
    int64_t op=0;to_type(INT)(&op,const_cast<void*>(args[0]));Value data(F64,args[1]);auto n=size(data.ptr());
    if(n<=0||n>1000000||op<0||(op>8&&op!=nr_live_phase::op)){finish();return;}
    // Validate shape before allocating. Every valid operation has an exact
    // result length; allocate once and write the final packed array in place.
    int64_t capacity=0;
    switch(op){
        case 0: if(n==20)capacity=10;break;
        case 1: if(n>=6&&(n-2)%4==0)capacity=(n-2)/4;break;
        case 2: if(n>=3&&(n-1)%2==0)capacity=(n-1)/2;break;
        case 3: if(n>=29&&n%29==0)capacity=n/29;break;
        case 4: if(n>=6&&n%6==0)capacity=(n/6)*10;break;
        case 5: if(n>=8&&(n-5)%3==0)capacity=(n-5)/3;break;
        case 6: if(n>=8&&(n-1)%7==0)capacity=(n-1)/7;break;
        case 7: if(n>=28&&n%28==0)capacity=(n/28)*20;break;
        case 8: if(n>=3&&n<=65538)capacity=(n-2)*9;break;
        case nr_live_phase::op: if(n==nr_live_phase::input_words)capacity=nr_live_phase::output_words;break;
        default: break;
    }
    if(capacity<=0){finish();return;}
    auto reject=[&](){Value empty(F64);destroy(ret);from_type(F64)(ret,empty.ptr());};
    if(!resize(result.ptr(),capacity)){reject();return;}
    const double* p=f_index(data.ptr(),0);
    double* dest=f_write(result.ptr(),0);
    if(!p||!dest){reject();return;}
    PackedOutput out{dest,static_cast<size_t>(capacity)};
    bool ok=op==nr_live_phase::op?nr_live_phase::compute(p,n,out):op==0?balance(p,n,out):op==1?ranked(p,n,out):op==2?motivation(p,n,out):op==3?powers(p,n,out):op==4?daily_profile(p,n,out):op==5?growth(p,n,out):op==6?rating_batch(p,n,out):op==7?growth_batch(p,n,out):arrival_hour(p,n,out);
    if(!ok||!out.complete()){reject();return;}
    finish();
}
// Read normalized attributes directly through the stable GDExtension ABI.
// This avoids packing every value in GDScript. No dictionary is mutated here.
constexpr auto DICT=GDEXTENSION_VARIANT_TYPE_DICTIONARY;
constexpr auto FLOAT=GDEXTENSION_VARIANT_TYPE_FLOAT;
GDExtensionInterfaceDictionaryOperatorIndexConst dict_index;
GDExtensionPtrBuiltInMethod dict_has;
Storage attribute_keys[10];
int initialized_keys=0;
GDExtensionVariantGetInternalPtrFunc read_integer=nullptr, read_float=nullptr;
bool get_number(GDExtensionConstVariantPtr v,double &number){
    if(!v)return false;
    auto kind=type(v);
    auto arg=const_cast<void*>(v);
    if(kind==FLOAT){
        if(read_float)number=*static_cast<const double*>(read_float(arg));
        else to_type(FLOAT)(&number,arg);
        return std::isfinite(number);
    }
    if(kind==INT){
        int64_t raw;
        if(read_integer)raw=*static_cast<const int64_t*>(read_integer(arg));
        else to_type(INT)(&raw,arg);
        number=double(raw);return true;
    }
    return false;
}
bool has(void *dict,void *key){GDExtensionBool found=0;GDExtensionConstTypePtr args[]={key};dict_has(dict,args,&found,1);return found!=0;}
#include "calendar_intervals.inc"
#include "faceit_presence.inc"
#include "simulation_batches.inc"
#include "faceit_growth.inc"
#include "faceit_ranks.inc"
#include "faceit_queue.inc"
#include "faceit_diaries.inc"
#include "history_changes.inc"
void call_growth_dict(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;Value result(F64);
    auto finish=[&](){destroy(ret);from_type(F64)(ret,result.ptr());};
    if(argc!=3||type(args[0])!=DICT||type(args[1])!=DICT||type(args[2])!=F64||initialized_keys!=10){finish();return;}
    Value attrs(DICT,args[0]),caps(DICT,args[1]),params(F64,args[2]);
    if(size(params.ptr())!=8){finish();return;}
    auto p=f_index(params.ptr(),0);
    if(!p||!nr_cpu::bounded(p,8,1e9)){finish();return;}
    if(p[0]<=0||p[1]<0||p[2]<0||p[3]<0||p[4]<0||!integer(p[7],0,1023)){finish();return;}
    int mask=int(p[7]);std::array<double,20> out{};
    for(int i=0;i<10;++i){double weight=(mask&(1<<i))?1.0:p[6];if(weight<=0){out[2*i]=-1.0;continue;}
        auto key=attribute_keys[i].ptr();double old=0;
        if(!has(attrs.ptr(),key)||!get_number(dict_index(attrs.ptr(),key),old)||old<0||old>100){finish();return;}
        double cap=p[0],value=0;
        if(has(caps.ptr(),key)&&get_number(dict_index(caps.ptr(),key),value))cap=std::clamp(value,1.0,100.0);
        double ceiling=std::min(cap,p[5]);
        double speed=0.27*std::pow(std::clamp((p[0]-old)/65.0,0.0,1.0),0.75)+0.015;speed*=p[1];
        // Match GDScript _bounded_growth: snap the proposed gain before clamping.
        // Pre-clamping to a fractional age/attribute ceiling can round it down.
        value=old+speed*p[2]*weight*p[3]*p[4];
        out[2*i]=old;out[2*i+1]=std::clamp(std::floor(value/0.001+0.5)*0.001,old,std::max(old,ceiling));
    }
    if(resize(result.ptr(),20)){
        if(auto* dest=f_write(result.ptr(),0)){std::copy(out.begin(),out.end(),dest);finish();return;}
    }
    Value empty(F64);destroy(ret);from_type(F64)(ret,empty.ptr());
}
#include "dm_scope_frontier.inc"
#include "official_maps.inc"
#include "archive_cold_section.inc"
#if defined(_WIN32)
#include "career_digest.inc"
#endif
#include "career_json.inc"
#include "career_tables.inc"
#include "age_noop.inc"
#ifdef _WIN32
// Godot 4.8 reports the total commit limit as "available" on Windows.
// The process can run out of commit even with many free physical pages.
void call_commit_free(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*,GDExtensionInt,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;
    MEMORYSTATUSEX status{};
    status.dwLength=sizeof(status);
    int64_t bytes=GlobalMemoryStatusEx(&status)?static_cast<int64_t>(status.ullAvailPageFile):-1;
    destroy(ret);from_type(INT)(ret,&bytes);
}

// Like .NET MemoryFailPoint, give Windows a chance to back the next batch
// within its existing paging policy. Do not touch the pages or retain them.
// The loader rechecks actual headroom before proceeding.
void call_commit_probe(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*,GDExtensionInt,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;
    constexpr SIZE_T window=3ULL*1024*1024*1024;
    auto block=VirtualAlloc(nullptr,window,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);
    GDExtensionBool released=block && VirtualFree(block,0,MEM_RELEASE);
    destroy(ret);from_type(GDEXTENSION_VARIANT_TYPE_BOOL)(ret,&released);
}
#endif
void call_cuda_probe(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;Value result(F64);
    if(argc==0){
        std::array<double,257> devices{};
        const int n=nr_cuda_probe::enumerate(devices);
        if(n>0&&resize(result.ptr(),n)){
            if(auto* dest=f_write(result.ptr(),0))std::copy_n(devices.data(),n,dest);
        }
    }
    destroy(ret);from_type(F64)(ret,result.ptr());
}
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
    LOAD(dict_index,GDExtensionInterfaceDictionaryOperatorIndexConst,"dictionary_operator_index_const");
#undef LOAD
    auto builtin=proc<GDExtensionInterfaceVariantGetPtrBuiltinMethod>("variant_get_ptr_builtin_method");
    auto register_class=proc<GDExtensionInterfaceClassdbRegisterExtensionClass6>("classdb_register_extension_class6");
    auto register_method=proc<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method");
    if(!builtin||!register_class||!register_method)return;
    Name size_name("size"),resize_name("resize"),parent("RefCounted"),method("compute"),empty(""),out("result"),a0("operation"),a1("inputs");
    f_size=builtin(F64,size_name.ptr(),3173160232);f_resize=builtin(F64,resize_name.ptr(),848867239);
    Name has_name("has");dict_has=builtin(DICT,has_name.ptr(),3680194679);
    if(!f_size||!f_resize||!dict_has)return;
    const char*attrs[]={"aim","reaction","spray","movement","crosshair","game_sense","positioning","utility","communication","clutch"};
    for(auto key:attrs){Storage str;str_new(str.ptr(),key);from_type(STR)(attribute_keys[initialized_keys++].ptr(),str.ptr());dtor(STR)(str.ptr());}
    name_new(class_name.ptr(),"NRNativeCoreV1",false);
    GDExtensionClassCreationInfo6 info{};info.is_abstract=true;info.is_exposed=true;info.free_instance_func=[](void*,GDExtensionClassInstancePtr){};
    register_class(library,class_name.ptr(),parent.ptr(),&info);registered=true;
    Storage hint;str_new(hint.ptr(),"");
    auto prop=[&](V t,Name&n){return GDExtensionPropertyInfo{t,n.ptr(),empty.ptr(),0,hint.ptr(),6};};
    GDExtensionPropertyInfo r=prop(F64,out),args[]={prop(INT,a0),prop(F64,a1)};
    GDExtensionClassMethodArgumentMetadata meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
    GDExtensionClassMethodInfo mi{};mi.name=method.ptr();mi.call_func=call_compute;mi.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;mi.has_return_value=true;mi.return_value_info=&r;mi.argument_count=2;mi.arguments_info=args;mi.arguments_metadata=meta;
    register_method(library,class_name.ptr(),&mi);
    if(nr_calendar::init(builtin)){
        read_integer=nr_calendar::integer_ptr;
        read_float=nr_calendar::float_ptr;
        if(nr_batch::init(builtin)){
            nr_batch::init_stats();
            Name batch("simulation_batch_v1"),data("rows"),settings("settings");
            GDExtensionPropertyInfo params[]={prop(nr_calendar::ARR,data),prop(nr_calendar::ARR,settings)};
            GDExtensionClassMethodArgumentMetadata metadata[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
            auto q=mi;q.name=batch.ptr();q.call_func=nr_batch::call;q.arguments_info=params;q.arguments_metadata=metadata;
            register_method(library,class_name.ptr(),&q);
            if(nr_batch::put){
                Name roster("dm_roster_ids_v1");
                GDExtensionPropertyInfo result=prop(GDEXTENSION_VARIANT_TYPE_NIL,out);
                result.usage|=1u<<17; // NIL_IS_VARIANT, nil requests script fallback
                q.name=roster.ptr();q.call_func=nr_batch::roster_call;q.argument_count=1;q.return_value_info=&result;
                register_method(library,class_name.ptr(),&q);
            }
        }
        Name name("calendar_interval_query"),rows("rows"),kind("query"),at("at"),arg("argument"),limit("limit");
        GDExtensionPropertyInfo rr=prop(INT,out),params[]={prop(nr_calendar::ARR,rows),prop(INT,kind),prop(INT,at),prop(INT,arg),prop(INT,limit)};
        constexpr auto int64=GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
        GDExtensionClassMethodArgumentMetadata args_meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,int64,int64,int64,int64};
        auto q=mi;q.name=name.ptr();q.call_func=nr_calendar::call;q.return_value_info=&rr;q.return_value_metadata=int64;
        q.argument_count=5;q.arguments_info=params;q.arguments_metadata=args_meta;
        register_method(library,class_name.ptr(),&q);
        if(nr_calendar::init_dm(builtin)){
            Name settled("dm_past_intervals_v1"),cutoff("latest_end");
            auto yes=prop(GDEXTENSION_VARIANT_TYPE_BOOL,out);
            GDExtensionPropertyInfo pair[]={prop(nr_calendar::ARR,rows),prop(INT,cutoff)};
            auto m=mi;m.name=settled.ptr();m.call_func=nr_calendar::dm_call;
            m.return_value_info=&yes;m.argument_count=2;m.arguments_info=pair;m.arguments_metadata=args_meta;
            register_method(library,class_name.ptr(),&m);
        }
    }
    Name grow("grow_attributes"),attr_name("attributes"),caps_name("caps"),param_name("params");
    GDExtensionPropertyInfo growth_args[]={prop(DICT,attr_name),prop(DICT,caps_name),prop(F64,param_name)};
    GDExtensionClassMethodArgumentMetadata growth_meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
    mi.name=grow.ptr();mi.call_func=call_growth_dict;mi.argument_count=3;mi.arguments_info=growth_args;mi.arguments_metadata=growth_meta;
    register_method(library,class_name.ptr(),&mi);
    if(faceit_growth::init(builtin)){
        Name batch("faceit_growth_v1");
        GDExtensionPropertyInfo params[]={prop(faceit_growth::ARR,attr_name),prop(faceit_growth::ARR,caps_name),prop(F64,param_name)};
        auto record=mi;
        record.name=batch.ptr();record.call_func=faceit_growth::call;record.arguments_info=params;
        register_method(library,class_name.ptr(),&record);
    }
    if(faceit_ranks::init(builtin)){
        Name ro("is_read_only"),typed("get_typed_key_builtin");
        history_changes::readonly=builtin(DICT,ro.ptr(),3918633141);
        history_changes::typed_key=builtin(DICT,typed.ptr(),3173160232);
        if(history_changes::readonly && history_changes::typed_key){
            Name check_name("frozen_history_v1"),rows("rows");
            auto result=prop(GDEXTENSION_VARIANT_TYPE_BOOL,out);
            GDExtensionPropertyInfo params[]={prop(faceit_ranks::ARR,rows)};
            GDExtensionClassMethodArgumentMetadata kinds[1]{};
            auto record=mi;
            record.name=check_name.ptr();record.call_func=history_changes::check_frozen;
            record.return_value_info=&result;record.argument_count=1;
            record.arguments_info=params;record.arguments_metadata=kinds;
            register_method(library,class_name.ptr(),&record);
        }
        history_changes::evaluate_op=proc<GDExtensionInterfaceVariantEvaluate>("variant_evaluate");
        if(history_changes::evaluate_op){
            Name method_name("history_changes_v1"),rows("rows"),keys("keys");
            GDExtensionPropertyInfo params[]={prop(faceit_ranks::ARR,rows),prop(faceit_ranks::ARR,keys)};
            GDExtensionClassMethodArgumentMetadata kinds[2]{};
            auto record=mi;
            record.name=method_name.ptr();record.call_func=history_changes::call;record.argument_count=2;
            record.arguments_info=params;record.arguments_metadata=kinds;
            register_method(library,class_name.ptr(),&record);
        }
        Name ranks("faceit_ranks_v1"),players("players"),extra("extra"),retired("retired"),wanted("wanted");
        GDExtensionPropertyInfo params[]={prop(faceit_ranks::ARR,players),prop(faceit_ranks::ARR,extra),prop(DICT,retired),prop(DICT,wanted)};
        GDExtensionClassMethodArgumentMetadata kinds[4]{};
        auto record=mi;
        record.name=ranks.ptr();record.call_func=faceit_ranks::call;record.argument_count=4;
        record.arguments_info=params;record.arguments_metadata=kinds;
        register_method(library,class_name.ptr(),&record);
        if(faceit_queue::init(builtin)){
            Name members("faceit_live_members_v1"),active("active");
            auto games=prop(faceit_ranks::ARR,active),result=prop(DICT,out);
            record.name=members.ptr();record.call_func=faceit_queue::members;record.argument_count=1;
            record.arguments_info=&games;record.return_value_info=&result;
            register_method(library,class_name.ptr(),&record);
            if(nr_calendar::equal){
                Name training("faceit_training_ids_v1"),rows("rows");
                auto input=prop(faceit_ranks::ARR,rows),index=prop(GDEXTENSION_VARIANT_TYPE_NIL,out);
                index.usage|=1u<<17; // NIL_IS_VARIANT, nil requests script fallback
                record.name=training.ptr();record.call_func=faceit_diaries::training_ids;
                record.arguments_info=&input;record.return_value_info=&index;
                register_method(library,class_name.ptr(),&record);
            }
        }
    }
    nr_dm_frontier::register_frontier(register_method,hint.ptr());
    if(official_maps::setup(builtin)){
        Name check("official_maps_all_valid_v1"),maps_name("maps"),today_name("today");
        auto result=prop(official_maps::BOOL_T,out);
        GDExtensionPropertyInfo params[]={prop(official_maps::ARR,maps_name),prop(INT,today_name)};
        GDExtensionClassMethodArgumentMetadata kinds[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64};
        auto record=mi;record.name=check.ptr();record.call_func=official_maps::call;
        record.return_value_info=&result;record.argument_count=2;record.arguments_info=params;record.arguments_metadata=kinds;
        register_method(library,class_name.ptr(),&record);
    }
    archive_cold_v1::register_method(register_method,builtin,empty,hint);
#if defined(_WIN32)
    career_digest::register_method(register_method,empty,hint);
#endif
    career_json::register_method(register_method,builtin,empty,hint);
    career_tables::register_method(register_method,builtin,empty,hint);
    nr_batch::DispatchKey::initialize();
    presence::initialize();
    Name clear("faceit_clear_v1"),activity("activity"),condition("condition"),at("at"),day("day");
    GDExtensionPropertyInfo checks[]={prop(DICT,activity),prop(DICT,condition),prop(INT,day),prop(INT,at)};
    GDExtensionClassMethodArgumentMetadata check_meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64,GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64};
    auto clear_result=prop(GDEXTENSION_VARIANT_TYPE_BOOL,out);
    mi.name=clear.ptr();mi.call_func=presence::call;mi.argument_count=4;mi.arguments_info=checks;mi.arguments_metadata=check_meta;mi.return_value_info=&clear_result;
    register_method(library,class_name.ptr(),&mi);
    mi.return_value_info=&r;
    if(age_noop::setup(builtin)){
        Name check("age_numeric_noop_v1"),profile("profile");
        auto result=prop(age_noop::BOOL,out);
        GDExtensionPropertyInfo params[]={prop(DICT,profile),prop(INT,day)};
        GDExtensionClassMethodArgumentMetadata kinds[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64};
        auto record=mi;record.name=check.ptr();record.call_func=age_noop::call;record.return_value_info=&result;
        record.argument_count=2;record.arguments_info=params;record.arguments_metadata=kinds;
        register_method(library,class_name.ptr(),&record);
    }
    Name probe("cuda_driver_probe");
    mi.name=probe.ptr();mi.call_func=call_cuda_probe;mi.argument_count=0;mi.arguments_info=nullptr;mi.arguments_metadata=nullptr;
    register_method(library,class_name.ptr(),&mi);
#ifdef _WIN32
    Name commit("commit_free_bytes_v1");
    auto bytes=prop(INT,out);
    mi.name=commit.ptr();mi.call_func=call_commit_free;mi.return_value_info=&bytes;
    mi.return_value_metadata=GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
    register_method(library,class_name.ptr(),&mi);
    Name preflight("probe_commit_window_v1");
    auto success=prop(GDEXTENSION_VARIANT_TYPE_BOOL,out);
    mi.name=preflight.ptr();mi.call_func=call_commit_probe;mi.return_value_info=&success;
    mi.return_value_metadata=GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    register_method(library,class_name.ptr(),&mi);
#endif
    dtor(STR)(hint.ptr());
}
void deinit(void*,GDExtensionInitializationLevel level){if(level==GDEXTENSION_INITIALIZATION_SCENE&&registered){proc<GDExtensionInterfaceClassdbUnregisterExtensionClass>("classdb_unregister_extension_class")(library,class_name.ptr());dtor(SN)(class_name.ptr());nr_batch::release_stats();nr_calendar::close();age_noop::release();presence::release();nr_batch::DispatchKey::release();for(int i=0;i<initialized_keys;++i)destroy(attribute_keys[i].ptr());initialized_keys=0;registered=false;}}
}
#ifdef _WIN32
#define EXPORT __declspec(dllexport)
#else
#define EXPORT __attribute__((visibility("default")))
#endif
extern "C" EXPORT GDExtensionBool nr_native_core_init(GDExtensionInterfaceGetProcAddress p,GDExtensionClassLibraryPtr lib,GDExtensionInitialization*i){api=p;library=lib;i->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE;i->userdata=nullptr;i->initialize=init;i->deinitialize=deinit;return true;}
