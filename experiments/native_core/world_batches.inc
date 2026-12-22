// Included inside nr_batch. Results are owned by the caller. No references
// to the engine's Dictionary storage are kept across calls or frame yields.
namespace world {
bool owners(void* rows,int n,void* args,Result& out){
    if(length(args)!=3)return false;
    auto old=array(array_at(args,1)),ids=array(array_at(args,2));
    if(!old||!ids||length(old)!=length(ids)||length(ids)>n)return false;
    Key id("id");
    out.push_back(length(old));
    for(int i=0;i<length(old);++i){
        auto old_id=id.get(dict(array_at(old,i)));
        auto current=id.get(dict(array_at(rows,i)));
        auto expected=array_at(ids,i);
        if(!current||type(current)!=STR||type(expected)!=STR||!nr_calendar::equal(current,expected))return false;
        // An identical key address implies the same live dictionary. A
        // replacement with the same ID only invalidates that one profile.
        if(current!=old_id)out.push_back(i);
    }
    return true;
}

bool prepare(void* rows,int n,void* args,Result& out){
    if(n<2||n>20||length(args)!=3||type(array_at(args,1))!=F64)return false;
    Value shocks(F64,array_at(args,1));
    if(size(shocks.ptr())!=n||type(array_at(args,2))!=STR)return false;
    const auto noise=f_index(shocks.ptr(),0);
    Key power("power"),rhythm("rhythm"),modifier("modifier"),focus("focus"),tempo("tempo"),weapon("weapon");
    double total=0,base=0;
    out.reserve(2+n*3);
    for(int i=0;i<n;++i){
        auto row=dict(array_at(rows,i)),state=dict(rhythm.get(row));
        double strength,delta,attention,pace;
        auto gun=weapon.get(row);
        if(!gun||type(gun)!=STR||!get_number(power.get(row),strength)||!get_number(modifier.get(state),delta)||
           !get_number(focus.get(state),attention)||!get_number(tempo.get(row),pace)||!std::isfinite(noise[i]))return false;
        double minimum=nr_calendar::equal(gun,array_at(args,2))?.35:.50;
        double factor=.88+(1.04-.88)*std::clamp(attention/100.,0.,1.);
        double w=std::clamp(pace*std::clamp(1.+noise[i]*.012,.78,1.22)*factor,minimum,1.75);
        base+=strength;total+=w;
        out.insert(out.end(),{strength+noise[i]+delta,w,total});
    }
    out.insert(out.end(),{base,total});
    return true;
}

// Pure batch, BEFORE any awards or history writes. Application remains
// in roster order, after the career ledger consumes the old counters.
bool settlement(void* rows,int n,void* args,Result& out){
    bool daily=length(args)==8;
    if(n<2||n>20||(!daily&&length(args)!=5&&length(args)!=6))return false;
    auto accounts=length(args)>=6?dict(array_at(args,5)):nullptr;
    auto books=daily?dict(array_at(args,6)):nullptr;
    auto today=daily?const_cast<void*>(array_at(args,7)):nullptr;
    if(daily&&(!accounts||!books||!today||type(today)!=STR))return false;
    Key days("days");
    Ptr prior_days[20];int day_count=0;
    Key weapon("weapon"),weapons("weapons"),time("minutes");
    Ptr seen[40];int used=0;
    auto counts=dict(array_at(args,1));int64_t minutes,width;double base;
    if(!counts||!number(array_at(args,2),minutes)||minutes<1||minutes>15||
       !number(array_at(args,3),width)||width!=15||!get_number(array_at(args,4),base))return false;
    Key id("id"),power("power"),arena("sample_arena"),duration("sample_minutes"),density("sample_density"),
        opposition("sample_opposition");
    Key totals[]={Key("k"),Key("d"),Key("hs")};
    Key sample[]={Key("sample_k"),Key("sample_d"),Key("sample_hs")};
    out.reserve(n*(daily?22:(accounts?18:10)));
    for(int i=0;i<n;++i){
        auto row=dict(array_at(rows,i));
        auto who=const_cast<void*>(id.get(row));
        if(!who||type(who)!=STR||!has(counts,who)||arena.get(row))return false;
        auto result=array(dict_index(counts,who));
        double strength,prior;
        int64_t elapsed,filled=0;prior=0;
        if(!result||length(result)!=3||!get_number(power.get(row),strength)||
           !number(duration.get(row),elapsed)||elapsed<0||elapsed>=width||
           (density.get(row)&&!number(density.get(row),filled))||(opposition.get(row)&&!get_number(opposition.get(row),prior)))return false;
        double against=(base-strength)/(n-1);
        bool valid=n>=6&&elapsed+minutes<=width;
        out.insert(out.end(),{against,valid?double(elapsed+minutes):0.,double(filled+n*minutes),prior+against*minutes});
        for(int k=0;k<3;++k){
            int64_t change,old,part;
            if(!number(array_at(result,k),change)||!number(totals[k].get(row),old)||!number(sample[k].get(row),part))return false;
            out.push_back(double(old+change));out.push_back(double(part+change));
        }
        if(accounts){
            // Only already-established counters on distinct NPC accounts.
            // New weapons and legacy profiles use script initialization.
            auto gun=const_cast<void*>(weapon.get(row));
            auto account=has(accounts,who)?dict(dict_index(accounts,who)):nullptr;
            auto list=dict(weapons.get(account));
            auto detail=gun&&type(gun)==STR&&list&&has(list,gun)?dict(dict_index(list,gun)):nullptr;
            double values[8]={};
            bool ok=account&&detail;
            for(int j=0;ok&&j<4;++j){
                auto& key=j==0?time:totals[j-1];
                int64_t a,b,increment=minutes;
                auto left=key.get(account),right=key.get(detail);
                ok=number(left,a)&&number(right,b)&&(!j||number(array_at(result,j-1),increment));
                if(!ok)break;
                if(j==0){
                    for(int t=0;t<used;++t)if(seen[t]==left||seen[t]==right)return false;
                    if(left==right)return false;
                    seen[used++]=left;seen[used++]=right;
                }
                values[2*j]=double(a+increment);values[2*j+1]=double(b+increment);
            }
            if(!ok)values[0]=-1;
            out.insert(out.end(),values,values+8);
            if(daily){
                // Prepare existing daily weapon counters. Keep creation,
                // pruning and copy-on-write in mode_daily_stats.gd.
                auto book=has(books,who)?dict(dict_index(books,who)):nullptr;
                auto calendar=dict(days.get(book));
                auto entry=calendar&&has(calendar,today)?dict(dict_index(calendar,today)):nullptr;
                auto guns=dict(weapons.get(entry));
                auto v=guns&&gun&&type(gun)==STR&&has(guns,gun)?array(dict_index(guns,gun)):nullptr;
                double next[4]={};
                bool valid_day=v&&length(v)==4;
                if(valid_day){
                    for(int t=0;t<day_count;++t)if(prior_days[t]==array_at(v,0))return false;
                    prior_days[day_count++]=array_at(v,0);
                }
                for(int j=0;valid_day&&j<4;++j){
                    int64_t old,inc=minutes;
                    valid_day=type(array_at(v,j))==INT&&number(array_at(v,j),old)&&old>=0&&
                              (!j||number(array_at(result,j-1),inc));
                    if(valid_day)next[j]=double(old+inc);
                }
                if(!valid_day)next[0]=-1;
                out.insert(out.end(),next,next+4);
            }
        }
    }
    return true;
}

// Godot 4.8 default PCG stream, only for independently seeded, single
// bounded integer draws. No access to any shared or gameplay RNG state.
uint32_t draw(uint32_t seed,uint32_t bound){
    constexpr uint64_t mul=6364136223846793005ULL,inc=1442695040888963407ULL*2+1;
    uint64_t state=(inc+seed)*mul+inc;
    for(;;){
        uint32_t v=uint32_t(((state>>18)^state)>>27),rot=state>>59;
        uint32_t r=(v>>rot)|(v<<((-rot)&31));
        if(r>=uint32_t(-bound)%bound)return r%bound;
        state=state*mul+inc;
    }
}
// Integer draws for one selected roster span. Both age branches keep
// their own rejection sampling, even though their seeds are identical.
bool draws(void* rows,int n,void* args,Result& out,bool hourly=false){
    if(length(args)!=(hourly?3:4))return false;
    auto slots=hourly?nullptr:array(array_at(args,1));
    int64_t day,bucket;
    if((!hourly && !slots)||!number(array_at(args,hourly?1:2),day)||day<1||day>10000000||
       !number(array_at(args,hourly?2:3),bucket)||bucket<0||bucket>1000000000)return false;
    const auto count=hourly?n:length(slots);
    if(count<1||count>65536)return false;
    Key id("id");std::u32string name;
    auto date=decimal_suffix(uint32_t(day));
    auto ordinary=suffix("/dm-day/").then(date),pro=suffix("/dm-pro-public-day-v2/").then(date);
    auto preferred=suffix("/dm-preferred-time/").then(date);
    // Forecasts cover four periods of one date in physical roster order.
    // Only the two arrival lotteries have a period-dependent seed.
    const int periods=hourly?4:1;
    HashSuffix arrival[4];
    for(int q=0;q<periods;++q)arrival[q]=suffix("/dm-arrival/").then(decimal_suffix(uint32_t(bucket+q)));
    out.resize(count*periods);
    for(int i=0;i<count;++i){
        int64_t slot=i;
        if(!hourly && (!number(array_at(slots,i),slot)||slot<0||slot>=n))return false;
        auto item=array_at(rows,slot);
        if(!text(type(item)==STR?item:id.get(dict(item)),name))return false;
        uint32_t h=5381;for(auto ch:name)h=33*h+ch;
        // All six fields fit in a double's exact integer range (48 bits).
        const uint64_t bits=draw(ordinary.apply(h),100)|(draw(pro.apply(h),100)<<7)|
            (draw(preferred.apply(h),101)<<14)|(draw(suffix("/dm-affinity-v3").apply(h),41)<<21);
        for(int q=0;q<periods;++q){
            auto seed=arrival[q].apply(h);
            out[q*count+i]=double(bits|(uint64_t(draw(seed,100))<<27)|(uint64_t(draw(seed,10000))<<34));
        }
    }
    return true;
}

// Numeric part of the final decision. Dynamic diary/health reads and any
// legacy repairs stay on the original timeline. Use the engine's exact
// precomputed distance table (exp/pow may vary between C runtimes).
bool interest(void* rows,int n,Result& out,bool batch=false){
    if(n!=2||type(array_at(rows,0))!=F64||type(array_at(rows,1))!=F64)return false;
    Value packet(F64,array_at(rows,0)),distances(F64,array_at(rows,1));
    auto words=size(packet.ptr());
    if(size(distances.ptr())!=721||words<15||words%15||words>(batch?15*128:15))return false;
    auto data=f_index(packet.ptr(),0);
    if(!data)return false;
    for(int offset=0;offset<words;offset+=15){
        auto p=data+offset;
        if(!nr_cpu::bounded(p,15,3e14)||!integer(p[0],0,281474976710655.)||
           !integer(p[1],0,1439)||!integer(p[4],-1,1439)||!integer(p[5],0,1439)||
           !flag(p[6])||!flag(p[12])||!flag(p[13])||p[14]!=90)return false;
        auto bits=uint64_t(p[0]);
        double chance=(p[2]+(int((bits>>21)&63)-20))*p[3];
        if(p[4]>=0){
            int preferred=(int(p[4])+int(std::round(p[5]*(.16+.80*double((bits>>14)&127)/100.))))%1440;
            int distance=std::abs((int(p[1])-preferred+2160)%1440-720);
            chance*=f_index(distances.ptr(),distance)[0];
        }
        if(p[6]&&(p[1]>=1380||p[1]<360))chance*=1.30;
        chance*=1.+(.43-1.)*(p[7]/p[14]);
        chance*=p[8]*p[9]*p[10]*p[11];
        if(p[12])chance*=1.12;
        if(!std::isfinite(chance))return false;
        bool won=p[13]?double(bits>>34)<std::clamp(std::round(chance*100.),0.,9000.):
                        double((bits>>27)&127)<std::clamp(std::round(chance),2.,90.);
        out.push_back(won?1.:0.);
    }
    return true;
}
}
