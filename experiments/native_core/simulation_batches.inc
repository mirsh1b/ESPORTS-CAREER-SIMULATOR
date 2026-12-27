// Synchronous, read-only simulation batches. Empty result means replay in script.
// No Godot object or borrowed pointer outlives this call.
namespace nr_batch {
using Ptr=GDExtensionConstVariantPtr;
using nr_calendar::ARR;
using nr_calendar::array_at;
constexpr auto BOOL=GDEXTENSION_VARIANT_TYPE_BOOL;
GDExtensionVariantGetInternalPtrFunc dict_ptr, string_ptr;
GDExtensionInterfaceStringToUtf32Chars utf32;
GDExtensionPtrBuiltInMethod dictionary_values;
GDExtensionPtrBuiltInMethod dictionary_readonly;
void* internal(GDExtensionVariantGetInternalPtrFunc f,Ptr p){return f(const_cast<void*>(p));}
void* dict(Ptr v){return v&&type(v)==DICT?internal(dict_ptr,v):nullptr;}
void* array(Ptr v){return v&&type(v)==ARR?internal(nr_calendar::array_ptr,v):nullptr;}
int64_t length(void* a){int64_t n=0;if(a)nr_calendar::array_size(a,nullptr,&n,0);return n;}
struct Key {
    Storage key;
    explicit Key(const char* text){
        Storage s;str_new(s.ptr(),text);from_type(STR)(key.ptr(),s.ptr());dtor(STR)(s.ptr());
    }
    ~Key(){destroy(key.ptr());}
    Ptr get(void* d){return d&&has(d,key.ptr())?dict_index(d,key.ptr()):nullptr;}
};
// Static field names in the three dispatch gates are immutable. Register
// their literals before Godot starts, then own the Variants only between
// scene init and deinit. No roster or mutable dictionary is retained.
struct DispatchKey {
    static inline DispatchKey* first_key=nullptr;
    DispatchKey* next;
    const char* name;
    Storage key;
    explicit DispatchKey(const char* text):next(first_key),name(text){first_key=this;}
    static void initialize(){
        for(auto* field=first_key;field;field=field->next){
            Storage s;
            str_new(s.ptr(),field->name);
            from_type(STR)(field->key.ptr(),s.ptr());
            dtor(STR)(s.ptr());
        }
    }
    static void release(){
        for(auto* field=first_key;field;field=field->next)destroy(field->key.ptr());
    }
    Ptr get(void* d){return d&&has(d,key.ptr())?dict_index(d,key.ptr()):nullptr;}
};
bool number(Ptr p,int64_t& x){
    double v;
    if(!get_number(p,v)||!integer(v,-1e12,1e12))return false;
    x=int64_t(v);return true;
}
bool text(Ptr id,std::u32string& out){
    if(!id||type(id)!=STR)return false;
    char32_t tmp[128];
    auto n=utf32(internal(string_ptr,id),tmp,128);
    if(n<=0||n>128||std::find(tmp,tmp+n,0)!=tmp+n)return false;
    out.assign(tmp,tmp+n);return true;
}
// Same stage boundaries as ranked_search_policy.radius_at, including midnight.
int band(double elo,int64_t since,int64_t now){
    auto wait=now-since;
    if(wait<3||wait>=60)return -1;
    int base=100+250*int(std::clamp(std::floor((elo-1000)/500),0.,8.));
    base=std::min(base,2000);
    int stage=wait<15?0:1+int((wait-15)/9);
    auto minute=(since%1440+1440)%1440;
    if(minute>=1320||minute<480){
        auto first=std::max(2000,base+1000);
        return stage==0?first:stage==1?std::max(3500,first+1000):999999;
    }
    const int bands[]={base,std::max(400,base+300),std::max(1000,base+700),
        std::max(2000,base+1200),std::max(3500,base+2000),999999};
    return bands[stage];
}
using Result=std::vector<double>;
bool match(void* rows,int n,void* args,Result& out){
    if(length(args)!=7)return false;
    auto entries=dict(array_at(args,1)),fixed=array(array_at(args,2));
    double center;int64_t radius,now,need;
    if(!entries||!fixed||length(fixed)>10||!get_number(array_at(args,3),center)||
       !number(array_at(args,4),radius)||!number(array_at(args,5),now)||!number(array_at(args,6),need))return false;
    Key id("id"),rating("elo"),start("since"),end("until");
    struct Hit{double gap;int slot;std::u32string name;};
    std::vector<Hit> hits;
    std::unordered_set<std::u32string> unique;
    for(int i=0;i<n;++i){
        auto raw=array_at(rows,i);auto d=dict(raw);double elo;
        if(!get_number(rating.get(d),elo))return false;
        double gap=std::abs(elo-center);
        if(gap>radius)continue;
        bool skip=false;
        for(int j=0;j<length(fixed);++j){
            auto f=array_at(fixed,j);
            if(dict(f)==d||nr_calendar::equal(raw,f)){skip=true;break;}
        }
        if(skip)continue;
        auto k=id.get(d);std::u32string name;
        if(!text(k,name)||name.find(U"npc_alt_")==0)return false;
        if(!has(entries,const_cast<void*>(k)))continue;
        auto entry=dict(dict_index(entries,k));int64_t since,until;
        if(!number(end.get(entry),until)||!number(start.get(entry),since))return false;
        if(now>=until||gap>band(elo,since,now))continue;
        if(!unique.insert(name).second)return false;
        hits.push_back({gap,i,std::move(name)});
    }
    if(int64_t(hits.size())>=need)std::sort(hits.begin(),hits.end(),[](const Hit& a,const Hit& b){
        return a.gap==b.gap?a.name<b.name:a.gap<b.gap;
    });
    out.push_back(hits.size());
    for(auto& h:hits)out.push_back(h.slot);
    return true;
}
// Classify a short span. All mutable commitment/intent queries remain in
// order on the coordinator. A negative slot is a fresh ordinary arrival
// with no reserved sleep, encoded as -slot-1.
#include "npc_updates.inc"
bool queue(void* rows,int n,void* args,Result& out,bool intent=false){
    auto argc=length(args);
    if(intent?(argc<12||argc>17):(argc!=10&&argc!=11))return false;
    auto workers=argc==17?dict(array_at(args,16)):nullptr;
    if(argc==17&&!workers)return false;
    SleepGate sleep;auto pending=argc>=11?dict(array_at(args,10)):nullptr;
    int64_t first,last,day,minute;
    if(!number(array_at(args,1),first)||!number(array_at(args,2),last)||first<0||last>n||last<=first||
       !number(array_at(args,3),day)||!number(array_at(args,4),minute))return false;
    void* sets[5];
    for(int i=0;i<5;++i)if(!(sets[i]=dict(array_at(args,5+i))))return false;
    Key id("id"),account("faceit_no_account"),activity("npc_activity"),date("sleep_plan_day"),
        start("sleep_plan_start"),end("sleep_plan_end");
    if(day<1||day>10000000||minute<0||minute>=1440)return false;
    auto tick=decimal_suffix(uint32_t(minute/15));
    auto monthly=suffix("monthly-ladder/").then(tick);
    auto ranked=suffix("ranked-arrival/").then(tick);
    auto ladder=suffix("ladder-life/").then(tick);
    out.push_back(last);
    std::u32string name;
    // Normal scans contain at most 128 rows. Keep borrowed keys on the
    // stack and compare the full ID on collisions, without copying strings
    // into a heap node per candidate. Larger legacy scans remain unbounded.
    const bool small=last-first<=128;
    Ptr keys[256]={};
    std::unordered_set<std::u32string> seen;
    for(int i=int(first);i<last;++i){
        auto d=dict(array_at(rows,i));auto k=const_cast<void*>(id.get(d));
        if(!text(k,name))return false;
        uint32_t h=5381;for(auto ch:name)h=33*h+ch;
        if(small){
            auto slot=(h*2654435761u)>>24;
            while(keys[slot]){
                if(nr_calendar::equal(keys[slot],k))return false;
                slot=(slot+1)&255;
            }
            keys[slot]=k;
        }else if(!seen.insert(name).second)return false;
        if(has(sets[0],k)||has(sets[1],k))continue;
        if(has(sets[2],k)||has(sets[3],k)||has(sets[4],k)||(workers&&has(workers,k))){
            out.push_back(i);out.push_back(-1);continue;
        }
        if(auto v=account.get(d)){
            if(type(v)!=BOOL)return false;
            GDExtensionBool no=0;to_type(BOOL)(&no,const_cast<void*>(v));if(no)continue;
        }
        auto personal=dict(activity.get(d));int64_t plan,left,right;
        if(auto v=date.get(personal)){
            if(!number(v,plan))return false;
            if(plan==day){
                if(!number(start.get(personal),left)||!number(end.get(personal),right))return false;
                const auto at=(day-1)*1440+minute;
                if(left<=at&&at<right&&sleep.blocked(d,k,pending,day,at))continue;
                if(minute>=0&&minute<1440&&left<=at&&at<right){out.push_back(i);out.push_back(-1);continue;}
            }
        }
        out.push_back(-i-1);
        uint64_t interest=suffix("/ladder-interest").apply(h);
        auto prefix=day_prefix(h,int(day));
        auto m=(interest*1103515245ULL+12345)%100<65?mix(monthly.apply(prefix))%100:100;
        // Exact integer bits: arrival [0..13], monthly [14..20], ladder [21..27].
        out.push_back((mix(ranked.apply(prefix))%10000)|(m<<14)|((mix(ladder.apply(prefix))%100)<<21));
    }
    return true;
}
// Ascending physical slots, same DJB2 over Unicode scalars as String.hash.
// Return only the necessary by_id repairs for previously present players.
bool routes(void* rows,int n,void* args,Result& out){
    if(length(args)!=6)return false;
    auto camp=dict(array_at(args,1)),blocked=dict(array_at(args,2)),present=dict(array_at(args,3));
    int64_t first,last;
    if(!camp||!blocked||!present||!number(array_at(args,4),first)||!number(array_at(args,5),last)||
       first<0||first>=last||last>n)return false;
    Key id("id");std::u32string name;
    out.push_back(last);
    for(int i=int(first);i<last;++i){
        auto k=const_cast<void*>(id.get(dict(array_at(rows,i))));
        if(!text(k,name))return false;
        if(has(present,k))out.push_back(-i-1);
        if(has(blocked,k))continue;
        int64_t target=-1;
        if(has(camp,k)&&!number(dict_index(camp,k),target))return false;
        if(target<0){
            uint32_t h=5381;for(auto ch:name)h=33*h+ch;
            target=append_hash(h,"/dm-server")%3;
        }
        if(target>2)return false;
        out.push_back(i*3+target);
    }
    return true;
}
// Within one uninterrupted scan, select the next admissible physical
// slots in wrapped order. Never cache a future roster or a paid membership.
bool admission(void* rows,int n,void* args,Result& out,bool extended=false){
    if(extended?(length(args)<15||length(args)>17):(length(args)!=12&&length(args)!=14))return false;
    SleepGate sleep;auto pending=length(args)>=14?dict(array_at(args,12)):nullptr;
    int64_t at=0;if(pending&&!number(array_at(args,13),at))return false;
    auto route=array(array_at(args,1));
    int64_t cursor,count,day,bucket,limit,paid;
    if(!route||!number(array_at(args,2),cursor)||!number(array_at(args,3),count)||
       !number(array_at(args,4),day)||!number(array_at(args,5),bucket)||
       !number(array_at(args,6),limit)||!number(array_at(args,7),paid)||
       cursor<0||cursor>length(route)||count<1||count>length(route)||count>128||limit<15||limit>1440)return false;
    void* sets[4];
    for(int i=0;i<4;++i)if(!(sets[i]=dict(array_at(args,8+i))))return false;
    Key id("id"),life("career_life"),club("club"),rest("dm_rest_until"),ledger("dm_practice"),
        date("day"),minutes("minutes"),plan("dm_plan"),expires("dm_expires");
    const bool dated=pending&&day>=1&&day<=10000000&&at>=(day-1)*1440&&at<day*1440;
    out.push_back(count);
    for(int j=0;j<count;++j){
        if(cursor==length(route))cursor=0;
        int64_t slot;
        if(!number(array_at(route,cursor++),slot)||slot<0||slot>=n)return false;
        auto d=dict(array_at(rows,slot));auto k=const_cast<void*>(id.get(d));
        if(!k||type(k)!=STR)return false;
        if(has(sets[0],k)||has(sets[1],k))continue;
        if(paid){
            // Mature careers have wallets for almost every NPC. A wallet
            // alone does not grant a reserved seat. Leave all club members
            // (including T1), unusual imports and positive checks to script.
            auto tag=club.get(dict(life.get(d)));
            if(!tag||(type(tag)==STR&&!utf32(internal(string_ptr,tag),nullptr,0))){
                if(!has(sets[3],k))continue;
                if(auto wallet=dict(dict_index(sets[3],k))){
                    auto membership=plan.get(wallet);
                    if(!membership)continue;
                    std::u32string label;
                    if(text(membership,label)){
                        if(label!=U"PREMIUM"&&label!=U"ELITE")continue;
                        int64_t expiry;
                        if(dated&&number(expires.get(wallet),expiry)&&expiry<=at)continue;
                    }
                }
            }
        }
        if(dated&&sleep.blocked(d,k,pending,day,at))continue;
        // Alternate accounts require script-side owner resolution.
        if(has(sets[2],k)){
            std::u32string name;if(!text(k,name)||name.find(U"npc_alt_")==0)return false;
            continue;
        }
        int64_t value;
        if(auto v=rest.get(d)){if(!number(v,value))return false;if(bucket<value)continue;}
        auto practice=dict(ledger.get(d));
        if(auto v=date.get(practice)){
            if(!number(v,value))return false;
            if(value==day&&minutes.get(practice)){
                if(!number(minutes.get(practice),value))return false;
                if(limit-value<15)continue;
            }
        }
        out.push_back(j);
    }
    return true;
}
// Input: fixed counts, gap, role weight, ten ratings, ten role masks,
// ten rivalry masks and the exact bounded draws from the caller's Godot RNG.
bool partition(const double* p,int n,Result& out){
    if(n<34||!integer(p[0],0,5)||!integer(p[1],0,5))return false;
    int a=int(p[0]),b=int(p[1]),free=10-a-b;
    if(n!=34+36*(5-a))return false;
    for(int i=0;i<10;++i)if(!integer(p[14+i],1,512)||!integer(p[24+i],0,1023))return false;
    double best=std::numeric_limits<double>::infinity();
    int cursor=34;
    for(int trial=0;trial<36;++trial){
        int team[10],remaining[10],count=free;
        for(int i=0;i<10;++i){team[i]=i;remaining[i]=a+i;}
        for(int i=a;i<5;++i){
            if(!integer(p[cursor],0,count-1))return false;
            int k=int(p[cursor++]);team[i]=remaining[k];
            for(int j=k+1;j<count;++j)remaining[j-1]=remaining[j];
            --count;
        }
        for(int i=0;i<count;++i)team[5+i]=remaining[i];
        double sum[2]={};unsigned roles[2]={},mask=0;
        for(int i=0;i<10;++i){
            int slot=team[i];sum[i/5]+=p[4+slot];roles[i/5]|=unsigned(p[14+slot]);
            if(i<5)mask|=1u<<slot;
        }
        int pairs=0;
        for(int i=0;i<5;++i)pairs+=__builtin_popcount(unsigned(p[24+team[i]])&~mask);
        double cost=std::abs(sum[0]/5.-sum[1]/5.-p[2])+p[3]*(10-__builtin_popcount(roles[0])-__builtin_popcount(roles[1]))-180.*pairs;
        if(cost<best){best=cost;out.assign(team,team+10);}
    }
    return out.size()==10;
}
// Godot standard precision: vectors and vector component stores are float,
// scalar expressions use double. Keep the first observer's ray direction.
struct Vec {float x,y;};
Vec sub(Vec a,Vec b){return {a.x-b.x,a.y-b.y};}
double squared(Vec d){return d.x*d.x+d.y*d.y;}
double facing(Vec f,Vec d){
    float len=std::sqrt(float(squared(d)));
    return len==0?0:f.x*(d.x/len)+f.y*(d.y/len);
}
struct Map {
    const double* walls;
    int nx,ny,boxes;
    double visible;
    bool clear(Vec a,Vec b)const{
        auto d=sub(b,a);if(squared(d)<=.00001)return true;
        auto w=walls;
        for(int axis=0;axis<2;++axis){
            double x=axis?a.y:a.x,y=axis?a.x:a.y,dx=axis?d.y:d.x,dy=axis?d.x:d.y;
            for(int i=0;i<(axis?ny:nx);++i,w+=4){
                if(std::abs(dx)<=.00001||w[3]*dx>=0)continue;
                double t=(w[0]-x)/dx;
                if(t>=0&&t<visible&&y+dy*t>=w[1]-.0001&&y+dy*t<=w[2]+.0001)return false;
            }
        }
        // Rect2(a,line).abs().grow(0.0001) uses single-precision storage.
        const float x=a.x+std::min(d.x,0.f)-.0001f,y=a.y+std::min(d.y,0.f)-.0001f;
        const float end_x=x+(std::abs(d.x)+.0002f),end_y=y+(std::abs(d.y)+.0002f);
        for(int i=0;i<boxes;++i,w+=4){
            if(w[0]>=end_x||w[1]>=end_y||w[2]<=x||w[3]<=y)continue;
            float left=-1e8f,right=1e8f;
            for(int k=0;k<2;++k){
                double origin=k?a.y:a.x,delta=k?d.y:d.x;
                if(std::abs(delta)<=.00001){
                    if(origin<w[k]||origin>w[k+2]){left=-1;break;}
                }else{
                    double u=(w[k]-origin)/delta,v=(w[k+2]-origin)/delta;
                    left=std::max(left,float(std::min(u,v)));right=std::min(right,float(std::max(u,v)));
                }
            }
            if(left>=0&&left<visible&&left<=right)return false;
        }
        return true;
    }
};
bool attention(const double* p,int words,const double* g,int len,Result& out){
    if(len<4||words<18||(words-8)%10||!integer(g[0],0,10000)||!integer(g[1],0,10000)||
       !integer(g[2],0,10000)||len!=4+4*(g[0]+g[1]+g[2]))return false;
    Map map{g+4,int(g[0]),int(g[1]),int(g[2]),g[3]};
    const int n=(words-8)/10;
    if(n>20)return false;
    Vec pos[20],forward[20];int rays[20][20]={};
    for(int i=0;i<n;++i){
        auto r=p+8+10*i;
        if(!integer(r[4],0,7)||!integer(r[5],-1,n-1))return false;
        pos[i]={float(r[0]),float(r[1])};forward[i]={float(r[2]),float(r[3])};
    }
    // Targets followed by a per-observer hearing mask and sparse ray pairs.
    out.assign(2*n,-1);
    auto clear=[&](int i,int j){
        auto lo=std::min(i,j),hi=std::max(i,j);
        int& cached=rays[lo][hi];
        if(!cached){
            cached=map.clear(pos[i],pos[j])?i+1:-i-1;
            out.push_back(lo*32+hi);out.push_back(cached);
        }
        return cached>0;
    };
    for(int i=0;i<n;++i){
        auto r=p+8+10*i;out[n+i]=0;
        if(int(r[4])&3)continue;
        int held=int(r[5]);double range=0;
        if(held>=0){
            auto d=sub(pos[held],pos[i]);range=squared(d);
            if(range>p[0]||facing(forward[i],d)<=p[1]||!clear(i,held))held=-1;
        }
        out[i]=held;
        if(r[6]>0||(held>=0&&r[7]>0))continue;
        double best=std::numeric_limits<double>::infinity();
        for(int j=0;j<n;++j){
            int flags=int(p[8+10*j+4]);
            if(j==i||(flags&2))continue;
            auto d=sub(pos[j],pos[i]);double distance=squared(d);
            if(distance>p[0])continue;
            bool hear=(flags&4)&&distance<=p[2];
            bool look=!(flags&1)&&(held<0||(j!=held&&r[7]<=0&&r[8]<p[3]&&distance<=p[4]&&distance<range*.36));
            double dot=look?facing(forward[i],d):0;
            look=look&&dot>p[5]&&(held<0||dot>=p[6]);
            if(!look&&!hear)continue;
            bool visible=clear(i,j);
            if(look&&visible){
                double rank=distance*(1.15-.15*dot);
                if(rank<best){best=rank;out[i]=j;}
            }
            if(hear&&(visible||distance<=p[7]))out[n+i]+=1<<j;
        }
    }
    return true;
}
// The coordinator updates the current position after each individual walk.
// "before" is immutable for the whole tick, including respawns.
bool movement(int op,const double* p,int words,const double* g,int len,Result& out){
    if(words<14||(words-6)%8||words>166||!integer(p[0],0,(words-6)/8-1))return false;
    int slot=int(p[0]);auto actor=p+6+8*slot;
    Vec pos{float(actor[0]),float(actor[1])},before{float(actor[2]),float(actor[3])};
    Vec v{float(p[1]),float(p[2])},normal{float(p[3]),float(p[4])};
    Map map{};
    if(op==6){
        if(!g||len<4||!integer(g[0],0,10000)||!integer(g[1],0,10000)||
           !integer(g[2],0,10000)||len!=4+4*(g[0]+g[1]+g[2]))return false;
        map={g+4,int(g[0]),int(g[1]),int(g[2]),g[3]};
    }
    auto dot=[](Vec a,Vec b){return a.x*b.x+a.y*b.y;};
    double bias=0,separation=1;
    for(auto other=p+6;other<p+words;other+=8){
        if(other==actor||other[4]==0)continue;
        Vec current{float(other[0]),float(other[1])};
        if(op==7){
            auto start=sub(before,{float(other[2]),float(other[3])});
            auto distance=squared(start);if(distance>4.41)continue;
            auto change=sub(sub(v,current),start);
            double l=squared(change);
            float t=l>.000001?float(std::clamp(-dot(start,change)/l,0.,1.)):0;
            if(squared({start.x+change.x*t,start.y+change.y*t})+.00001<std::min(p[5],distance)){
                out.push_back(0);return true;
            }
        }else{
            auto diff=sub(pos,current);double d=squared(diff);
            if(d>=4||!map.clear(pos,current))continue;
            double side=dot(diff,normal);bool behind=dot(diff,v)<0;
            if(behind&&std::abs(side)<.68)separation=std::min(separation,.42+.14*d);
            if(std::abs(side)<.04){
                bool opposite=dot(v,{float(other[6]),float(other[7])})<0;
                side=opposite||actor[5]>other[5]?.04:-.04;
            }
            bias+=(side<0?-1.:1.)*(4.-d)*(behind?.32:.09);
        }
    }
    if(op==7)out.push_back(1);
    else out={bias,separation};
    return true;
}
#include "world_batches.inc"
#include "faceit_dispatch.inc"
#include "max_clock.inc"
#include "max_dispatch.inc"
// Filter only prior cards with no matching account stamp. A hit is not
// evidence: the observer still authenticates the complete card in script.
// Result slots follow diary order. Unknown or legacy shapes replay there.
bool overlap(void* rows,int n,void* args,Result& out){
    if(n<1||n>20||length(args)!=6||!dictionary_values||!faceit::dictionary_size)return false;
    auto maps=dict(array_at(args,1)),identities=dict(array_at(args,2)),targets=dict(array_at(args,3));
    int64_t first,last;
    if(!maps||!identities||!targets||!number(array_at(args,4),first)||!number(array_at(args,5),last))return false;
    Key date("day"),uid("account_uid");
    out.push_back(n);
    for(int i=0;i<n;++i){
        auto id=const_cast<void*>(array_at(rows,i));
        if(type(id)!=STR)return false;
        if(!has(maps,id)||!has(identities,id))continue;
        auto card=dict(dict_index(maps,id));
        int64_t day;
        if(!number(date.get(card),day))return false;
        if(day<first||day>=last)continue;
        auto stamps=dict(dict_index(identities,id));
        if(!stamps)return false;
        int64_t count=0;
        faceit::dictionary_size(stamps,nullptr,&count,0);
        if(count!=10)return false;
        Value values(ARR);
        dictionary_values(stamps,nullptr,values.ptr(),0);
        if(length(values.ptr())!=count)return false;
        for(int j=0;j<count;++j){
            auto account=uid.get(dict(array_at(values.ptr(),j)));
            if(!account||type(account)!=STR)return false;
            if(has(targets,const_cast<void*>(account))){out.push_back(i);break;}
        }
    }
    return true;
}
// One synchronous proof before submitting a wave of independent LIVE rooms.
// Cold rooms have no board yet. Warm rooms must match it in exact side order.
// Aliases and any malformed data go through the ordinary owner resolver.
bool room_rosters(void* rows,int n,void* args,Result& out){
    if(n<1||n>1024||length(args)!=3)return false;
    auto boards=array(array_at(args,1));
    int64_t checked;
    if(!boards||!number(array_at(args,2),checked)||(checked!=0&&checked!=1))return false;
    const bool warm=length(boards)!=0;
    if(warm?length(boards)!=n:checked!=0)return false;
    Key lobby("lobby"),ours("ours"),theirs("theirs"),id("id");
    std::unordered_set<std::u32string> rooms,owners;
    if(!checked)owners.reserve(10*n);
    std::u32string name;
    for(int i=0;i<n;++i){
        auto item=dict(array_at(rows,i));
        if(!text(id.get(item),name)||!rooms.insert(name).second)return false;
        auto room=dict(lobby.get(item));
        auto board=warm?array(array_at(boards,i)):nullptr;
        if(warm&&(!board||length(board)!=10))return false;
        int at=0;
        for(Key* side:{&ours,&theirs}){
            auto team=array(side->get(room));
            if(!team||length(team)!=5)return false;
            for(int j=0;j<5;++j){
                auto key=id.get(dict(array_at(team,j)));
                if(!key||type(key)!=STR)return false;
                if(!checked&&(!text(key,name)||name==U"you"||name.find(U"npc_alt_")==0||!owners.insert(name).second))return false;
                if(warm){
                    auto actual=id.get(dict(array_at(board,at++)));
                    if(!actual||type(actual)!=STR||!nr_calendar::equal(actual,key))return false;
                }
            }
        }
    }
    out.push_back(1.);
    return true;
}
// MatchRatingV2 for one finished LIVE round. Read the actual ordered
// events after the normal K/D, damage and KAS writes. No guesses from the
// combat trace: assists, utility, economy, clutches and trades all count.
// Return three round columns and ten cumulative ratings, or nothing on mismatch.
bool live_board(void* board,int n,void* args,Result& out){
    if(n!=10||length(args)!=5)return false;
    auto events=array(array_at(args,1)),buys=array(array_at(args,2));
    int64_t winner,rounds;
    if(!events||length(events)>512||length(buys)!=10||
       !number(array_at(args,3),winner)||winner<0||winner>1||
       !number(array_at(args,4),rounds)||rounds<1||rounds>1000000)return false;
    Key player("player"),weapon("weapon"),actor("actor"),target("target"),kind("type"),
        trade("trade"),damage("damage"),kills("kills"),deaths("deaths"),kas("kas"),
        impact("impact_points"),team("team_points"),objective("objective_points");
    std::u32string name;
    auto weapon_value=[&](Ptr raw)->int{
        if(!text(raw,name))return -1;
        if(name==U"RIFLE"||name==U"AWP")return 2;
        return name==U"SMG"?1:name==U"PISTOL"?0:-1;
    };
    int weapons[10];
    for(int i=0;i<10;++i){
        auto row=dict(array_at(buys,i));
        int64_t slot;
        if(!number(player.get(row),slot)||slot!=i||
           (weapons[i]=weapon_value(weapon.get(row)))<0)return false;
    }
    double points[30]={};
    int alive[]={5,5},dead=0;
    bool planted=false;
    const int count=int(length(events));
    for(int e=0;e<count;++e){
        auto event=dict(array_at(events,e));
        int64_t i,j;
        if(!number(actor.get(event),i)||!number(target.get(event),j))return false;
        if(i<0||i>=10||(dead&(1<<i)))continue;
        if(!text(kind.get(event),name))return false;
        const int side=i>=5,rival=1-side;
        if(name==U"kill"){
            if(j<0||j>=10||(dead&(1<<j))||int(j>=5)==side)return false;
            const bool opening=dead==0;
            double weight=1.;
            if(opening)weight+=0.30;
            auto traded=trade.get(event);
            if(traded&&type(traded)!=BOOL)return false;
            if(!faceit::flag_off(traded)){weight+=0.15;points[10+i]+=0.60;}
            if(alive[side]==1&&alive[rival]>=2)weight+=0.30;
            else if(alive[side]>=alive[rival]+3)weight*=0.85;
            if(alive[side]+2<=alive[rival]&&!planted&&!opening)weight*=0.90;
            auto raw=weapon.get(event);
            const int gear=raw?weapon_value(raw):weapons[i];
            if(gear<0)return false;
            const int gap=gear-weapons[j];
            if(gap>0)weight*=1.-0.125*gap;
            else if(gap<0)weight*=1.+0.075*(-gap);
            points[i]+=weight;
            --alive[rival];dead|=1<<j;
        }else if(name==U"assist"||name==U"grenade"||name==U"flash"){
            if(j<0||j>=10||(dead&(1<<j))||int(j>=5)==side)continue;
            double value=0.;
            auto dealt=damage.get(event);
            if(dealt&&!get_number(dealt,value))return false;
            points[10+i]+=name==U"flash"?1.:std::clamp(value/55.,0.,1.);
        }else if(name==U"plant"){
            if(!planted)points[20+i]+=side==winner?0.50:0.35;
            planted=true;
        }else if(name==U"defuse"){
            if(planted&&side==winner)points[20+i]+=1.;
        }else if(name==U"clutch"){
            if(side==winner)points[i]+=0.35;
        }else if(name!=U"hit"&&name!=U"miss"&&name!=U"save")return false;
    }
    Key* fields[]={&kills,&deaths,&damage,&kas,&impact,&team,&objective};
    double packet[71]={double(rounds)};
    for(int i=0;i<10;++i){
        auto row=dict(array_at(board,i));
        for(int k=0;k<7;++k){
            auto& v=packet[1+k*10+i];
            if(!get_number(fields[k]->get(row),v)||v<0.)return false;
            if(k>=4)v+=points[(k-4)*10+i];
        }
    }
    out.resize(40);
    std::copy(points,points+30,out.begin());
    PackedOutput ratings{out.data()+30,10};
    return rating_batch(packet,71,ratings)&&ratings.complete();
}

// Find the next bond that needs script review in the original key order.
// A review may modify both graphs, so never read past a possible write.
bool social_review(void* rows,int n,void* args,Result& out){
    if(length(args)!=7||!faceit::dictionary_size)return false;
    auto records=dict(array_at(args,1)),players=dict(array_at(args,2));
    int64_t day,first,stop;
    std::u32string self,other;
    if(!records||!players||!text(array_at(args,3),self)||!number(array_at(args,4),day)||
       !number(array_at(args,5),first)||!number(array_at(args,6),stop)||
       first<0||stop>n||first>=stop)return false;
    Key id("id"),status("status"),friends("FRIEND"),last("last_day");
    auto i=first;
    for(;i<stop;++i){
        auto key=array_at(rows,i);
        if(!text(key,other))break;
        if(self>=other||!has(players,const_cast<void*>(key)))continue;
        if(other.find(U"npc_alt_")==0||!has(records,const_cast<void*>(key)))break;
        auto mate=id.get(dict(dict_index(players,key)));
        auto bond=dict(dict_index(records,key));
        if(!mate||type(mate)!=STR||!nr_calendar::equal(mate,key)||!bond)break;
        int64_t count=0;
        faceit::dictionary_size(bond,nullptr,&count,0);
        if(!count)break; // bond() can infer a friendship from relation scores
        auto state=status.get(bond);
        if(!state)continue;
        if(type(state)!=STR)break;
        if(!nr_calendar::equal(state,friends.key.ptr()))continue;
        int64_t when;
        if(!faceit::optional_number(last.get(bond),when,0)||day-std::max<int64_t>(0,when)>=60)break;
    }
    out.push_back(double(i));
    return true;
}
bool dispatch(void* rows,void* args,Result& out){
    int64_t op;auto n=length(rows);
    if(!length(args)||!number(array_at(args,0),op)||n>100000)return false;
    if(op==21)return clock_batch::volunteers(rows,int(n),args,out);
    if(op==22)return clock_batch::dm_route(rows,int(n),args,out);
    if(op==23)return clock_batch::duels(rows,int(n),args,out);
    if(op==24)return clock_batch::neighbours(rows,int(n),args,out);
    if(op==25)return clock_batch::profiles(rows,int(n),args,out);
    if(op==26)return clock_batch::progress(rows,int(n),args,out);
    if(op==28)return faceit::online(rows,int(n),args,out,true);
    if(op==30)return clock_batch::queue_slots(rows,int(n),args,out);
    if(op==31)return clock_batch::dm_departure(rows,int(n),args,out);
    if(op==32)return clock_batch::dm_growth(rows,int(n),args,out);
    if(op==33)return overlap(rows,int(n),args,out);
    if(op==34)return room_rosters(rows,int(n),args,out);
    if(op==35)return live_board(rows,int(n),args,out);
    if(op==36)return social_review(rows,int(n),args,out);
    if(op==29)return clock_batch::prune(rows,int(n),args,out);
    if(op==27)return clock_batch::dm_load(rows,int(n),args,out);
    if(op==13)return ranked_totals(rows,args,out);
    if(op==16)return faceit::arrivals(rows,int(n),args,out);
    if(op==14)return faceit::online(rows,int(n),args,out);
    if(op==15)return faceit::assemble(rows,int(n),args,out);
    if(op==8)return world::owners(rows,int(n),args,out);
    if(op==9)return world::prepare(rows,int(n),args,out);
    if(op==10)return world::settlement(rows,int(n),args,out);
    if(op==20)return world::draws(rows,int(n),args,out,true);
    if(op==11)return world::draws(rows,int(n),args,out);
    if(op==12)return world::interest(rows,int(n),out);
    if(op==17)return ranked_clock(rows,int(n),args,out);
    if(op==18)return world::interest(rows,int(n),out,true);
    if(op==19)return same_rooms(rows,int(n),args,out);
    if(op==0)return match(rows,int(n),args,out);
    if(op==1)return queue(rows,int(n),args,out);
    if(op==2)return routes(rows,int(n),args,out);
    if(op==5)return admission(rows,int(n),args,out);
    if(n<1||type(array_at(rows,0))!=F64)return false;
    Value packet(F64,array_at(rows,0));auto words=size(packet.ptr());
    if(words<1||words>256)return false;
    auto p=f_index(packet.ptr(),0);
    for(int i=0;i<words;++i)if(!std::isfinite(p[i]))return false;
    if(op==3)return partition(p,int(words),out);
    if(op==7)return movement(7,p,int(words),nullptr,0,out);
    if((op!=4&&op!=6)||n!=2||type(array_at(rows,1))!=F64)return false;
    Value geometry(F64,array_at(rows,1));auto len=size(geometry.ptr());
    if(op==6&&len>=4&&len<=120004)return movement(6,p,int(words),f_index(geometry.ptr(),0),int(len),out);
    return len>=4&&len<=120004&&attention(p,int(words),f_index(geometry.ptr(),0),int(len),out);
}
void call(void*,GDExtensionClassInstancePtr,const Ptr* args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;Value result(F64);Result out;
    if(argc==2&&array(args[0])&&array(args[1])&&dispatch(array(args[0]),array(args[1]),out)&&!out.empty()&&resize(result.ptr(),out.size()))
        std::copy(out.begin(),out.end(),f_write(result.ptr(),0));
    destroy(ret);from_type(F64)(ret,result.ptr());
}
bool init(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin){
    Name size_name("size");
    faceit::dictionary_size=builtin(DICT,size_name.ptr(),3173160232);
    Name values_name("values");
    dictionary_values=builtin(DICT,values_name.ptr(),4144163970);
    Name readonly_name("is_read_only");
    dictionary_readonly=builtin(DICT,readonly_name.ptr(),3918633141);
    auto get=proc<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
    put=proc<GDExtensionInterfaceDictionaryOperatorIndex>("dictionary_operator_index");
    dict_ptr=get(DICT);string_ptr=get(STR);
    utf32=proc<GDExtensionInterfaceStringToUtf32Chars>("string_to_utf32_chars");
    return dict_ptr&&string_ptr&&utf32;
}
}
