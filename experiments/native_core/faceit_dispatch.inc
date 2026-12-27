// Synchronous FACEIT kernels for simulation_batch_v1. No cached player state.
// Per-row admission is tri-state: -1 needs the original script (including
// migrations), 0 is unavailable and 1 is online at this precise minute.
namespace faceit {
GDExtensionPtrBuiltInMethod dictionary_size;
bool optional_number(Ptr v,int64_t& x,int64_t fallback){
    if(!v){x=fallback;return true;}
    return number(v,x);
}
bool empty_string(Ptr v){
    if(!v)return true;
    return type(v)==STR && utf32(internal(string_ptr,v),nullptr,0)==0;
}
bool flag_off(Ptr v){
    if(!v)return true;
    if(type(v)!=BOOL)return false;
    GDExtensionBool b=0;
    to_type(BOOL)(&b,const_cast<void*>(v));
    return !b;
}
uint32_t hash_id(const std::u32string& name){
    uint32_t h=5381;
    for(auto ch:name)h=33*h+ch;
    return h;
}

bool starter_id(const std::u32string& name){
    return name==U"npc_0000"||name==U"npc_0001"||name==U"npc_0002"||name==U"npc_0003";
}

// These are the complete numeric inputs to daily_profile, not a player ID
// lookup. Cache only the deterministic windows. A collision replaces one
// slot, and no borrowed Godot data survives an online() call.
struct Schedule {
    uint32_t seed;
    int day,category;
    double ranked_interest,weekend;
    bool marathon;
    bool chase,prior_chase,starter,special,off;
    int start,stop,overnight,lunch,dinner,duration;
    struct Span {
        int begin,end;
        bool contains(int at) const {return begin<=at && at<end;}
    } today,previous,work;

    static Span work_span(uint32_t h,int kind,int mode){
        if(kind!=7 && kind!=8)return {};
        int travel=15+15*personal(h,"commute-minutes",2);
        if(kind==7)return {480-travel,900+travel};
        int start=((mode==2?12:8)+personal(h,"work-shift",3))*60;
        return {start-travel,start+480+travel};
    }
    static Span errand(const double* d){
        if(d[5]<0)return {};
        int at=int(d[5]);
        if(d[1]>d[2] && at<d[2])at+=1440;
        return {at,at+int(d[6])};
    }
    bool open(int minute) const {
        if(off || today.contains(minute) || previous.contains(minute+1440) || work.contains(minute))return false;
        return minute<overnight || (minute>=start && (start>stop || minute<stop));
    }
};

const Schedule* schedule(uint32_t h,int day,int kind,bool chase,bool prior,bool starter,bool special){
    static thread_local Schedule slots[4096]{};
    auto& cached=slots[(h*2654435761u)>>20];
    if(cached.day==day && cached.seed==h && cached.category==kind && cached.chase==chase &&
       cached.prior_chase==prior && cached.starter==starter && cached.special==special)return &cached;

    double request[]={double(h),double(day),double(kind),double(chase),double(starter),double(special),
                      double(h),double(day-1),double(kind),double(prior),double(starter),double(special)};
    double d[20]{};
    PackedOutput pack{d,day==1?10u:20u};
    if(!daily_profile(request,day==1?6:12,pack)||!pack.complete())return nullptr;
    Schedule next{};
    next.seed=h;
    next.day=day;
    next.category=kind;
    next.ranked_interest=d[7];
    next.weekend=d[9];
    next.marathon=d[0]==3||d[0]==4;
    next.chase=chase;
    next.prior_chase=prior;
    next.starter=starter;
    next.special=special;
    next.off=d[4]!=0;
    next.start=int(d[1]);
    next.stop=int(d[2]);
    // Day one wraps its own window. Other dates inherit yesterday's end.
    auto prev=day==1?d:d+10;
    next.overnight=prev[1]>prev[2]?int(prev[2]):0;
    next.today=Schedule::errand(d);
    if(day>1)next.previous=Schedule::errand(prev);
    int mode=chronotype(h,kind,special);
    if(day%7<5 && !(day==1 && starter) && !(kind==8 && d[0]==3))
        next.work=Schedule::work_span(h,kind,mode);
    if(day>1){
        auto prefix=day_prefix(h,day);
        next.duration=15+15*personal(h,"meal-length",2);
        next.lunch=720+15*life(prefix,"meal-midday",5)+(mode==1?120:0);
        next.dinner=1080+15*life(prefix,"meal-evening",5);
    }
    cached=next;
    return &cached;
}

// A club determines the schedule, never the owner's fixture availability.
struct ClubTier {
    static inline DispatchKey tier{"club_tier"},staff{"staff_start"};
    void* tiers=nullptr;
    // A mix takes precedence over age, but never over a club or streamer.
    // Unknown labels and staff keep their script path.
    template<class Gate>
    bool mixed(Gate& gate,void* p,void* career){
        if(!career || !empty_string(gate.club.get(career)) || empty_string(gate.mix_key.get(career)) ||
           staff.get(p) || !flag_off(gate.streamer.get(p)))return false;
        auto raw=gate.category.get(p);
        std::u32string label;
        return empty_string(raw)||(text(raw,label)&&label!=U"STREAMER");
    }
    template<class Gate>
    int resolve(Gate& gate,void* p,void* career){
        if(!tiers||!career||staff.get(p))return -1;
        auto tag=const_cast<void*>(gate.club.get(career));
        if(!tag||type(tag)!=STR||empty_string(tag))return -1;
        auto value=tier.get(career);
        if(!value && has(tiers,tag))value=dict_index(tiers,tag);
        std::u32string label;
        if(!text(value,label))return -1;
        return label==U"T1"?0:label==U"T2"?1:label==U"T3"?2:-1;
    }
};

struct Eligibility {
    int day,minute;
    void* guards[7]; // cups, team reservations, practice, amateur, DM, athletes, retired
    static inline DispatchKey id{"id"},account{"faceit_no_account"},occupation{"npc_occupation"},life_key{"career_life"},
        club{"club"},mix_key{"mix"},activity{"npc_activity"},condition{"condition"},intervals{"life_intervals"},
        retired{"retired"},retired_day{"retired_day"},development{"development"},age{"age"},talent{"talent_class"},
        skill{"skill"},generation{"generation_v2"},direction{"direction"},category{"npc_category"},
        streamer{"streamer_pack"},psychology{"ranked_psychology"},until{"until"},reaction{"reaction"},
        rhythm{"life_rhythm_v2"},date{"day"},event{"event"},first{"start"},last{"end"};
    std::u32string name;
    // A missing generation direction may require Godot's seeded RNG.
    // Unknown data always goes back to category() in that case.
    int kind(void* p,uint32_t h){
        std::u32string label;
        auto raw=category.get(p);
        if(raw && !empty_string(raw) && !text(raw,label))return -1;
        if(label==U"STREAMER")return 6;
        if(!flag_off(streamer.get(p)))return -1;
        auto dev=dict(development.get(p));
        int64_t years;
        if(!dev||!optional_number(age.get(dev),years,23))return -1;
        if(years>=32)return 9;
        double level=0;
        if(auto v=skill.get(p);v && !get_number(v,level))return -1;
        if(auto spec=generation.get(p);spec && years>=21){
            std::u32string goal;
            if(!text(direction.get(dict(spec)),goal))return -1;
            if(goal==U"CASUAL")return 8;
            if(goal==U"COMPETITIVE" && years<29){
                std::u32string t;
                if(auto v=talent.get(dev);v && !empty_string(v) && !text(v,t))return -1;
                return (t==U"TALENT"||t==U"PRODIGY")&&level>=45?4:3;
            }
            if(goal!=U"COMPETITIVE" && goal!=U"BALANCED")return -1;
        }
        if(years<=20 && level>=60)return 4;
        if(label==U"GRINDER"||h%100<18)return 3;
        return years<21?7:8;
    }

    int meal(void* rows,int start,int duration,int64_t last_end){
        if(minute<start)return 0;
        int64_t origin=(day-1)*1440LL;
        // A meal starts at its base time or at an interval's end. If
        // both are too early, no shift can put this minute in the meal.
        // Intervals starting after now can only move it into the future.
        if(start+duration<=minute && last_end+duration<=origin+minute)return 0;
        auto at=nr_calendar::query(rows,length(rows),nr_calendar::MEAL,origin+start,duration,origin+minute);
        if(at==nr_calendar::REJECT)return -1;
        return at!=nr_calendar::BLOCKED && at<=origin+minute && origin+minute<at+duration;
    }
    // Only FACEIT supplies an eighth field and checks positive club
    // answers against live fixtures in script. DM and AIM keep seven.
    bool load_guards(void* sets,ClubTier* division){
        if(length(sets)==8 && division){
            if(!(division->tiers=dict(array_at(sets,7))))return false;
        }else if(length(sets)!=7)return false;
        for(int k=0;k<7;++k)if(!(guards[k]=dict(array_at(sets,k))))return false;
        return true;
    }
    // A mix changes the play schedule and chronotype, but work_window()
    // uses category(p,true). Read the personal category live: it can
    // change without changing any of the cached SEMI_PRO schedule inputs.
    bool mix_work(void* p,const Schedule& hours,Schedule::Span& span){
        span={};
        if(day%7>=5 || (day==1 && hours.starter))return true;
        int personal_kind=kind(p,hours.seed);
        if(personal_kind<0)return false;
        span=Schedule::work_span(hours.seed,personal_kind,chronotype(hours.seed,5,hours.special));
        return true;
    }
    int check(void* p,bool dm=false,ClubTier* division=nullptr){
        // Staff have a separate off-duty activity and a shift-dependent
        // window. The ordinary daily schedule cannot prove availability.
        if(ClubTier::staff.get(p))return -1;
        auto key=id.get(p);
        if(!text(key,name)||name.find(U"npc_alt_")==0 || !flag_off(account.get(p)))return -1;
        for(auto g:guards)if(has(g,const_cast<void*>(key)))return -1;
        auto career=dict(life_key.get(p));
        if(!career ||
           retired_day.get(p) || !flag_off(retired.get(p)))return -1;
        int category_code=-1;
        if(!empty_string(club.get(career))){
            if(!division || dm || starter_id(name) || name==U"npc_900130")return -1;
            category_code=division->resolve(*this,p,career);
            if(category_code<0 || !empty_string(mix_key.get(career)))return -1;
        }else if(!empty_string(mix_key.get(career))){
            // A positive result still needs pending mix fixtures in script.
            if(!division || !division->tiers || !division->mixed(*this,p,career))return -1;
            category_code=5;
        }
        if(auto job=occupation.get(p);job && !empty_string(job)){
            std::u32string title;
            if(!text(job,title)||title==U"PERFORMER"||title==U"DOTA_PRO"||title==U"DOTA_STREAMER")return -1;
        }
        auto ledger=dict(activity.get(p)),health=dict(condition.get(p));
        const int64_t now=(day-1)*1440LL+minute;
        if(!ledger||!health||!presence::clear({ledger},{health},day,now))return -1;
        auto raw=intervals.get(p);
        auto rows=array(raw);
        int64_t last_end=nr_calendar::NONE;
        if(raw && (!rows || nr_calendar::query(rows,length(rows),nr_calendar::OCCUPIED,now,0,0,&last_end)!=-1))return -1;
        auto h=hash_id(name);
        if(category_code<0)category_code=kind(p,h);
        if(category_code<0)return -1;
        bool chase=false,prior_chase=false;
        if(auto psy=psychology.get(p)){
            int64_t expiry;
            auto data=dict(psy);
            if(!data || !optional_number(until.get(data),expiry,0))return -1;
            if(expiry>=day-1){
                std::u32string mood;
                if(auto v=reaction.get(data);v && !empty_string(v) && !text(v,mood))return -1;
                if(expiry>=day && mood==U"REST")return 0;
                prior_chase=mood==U"CHASE";
                chase=prior_chase && expiry>=day;
            }
        }
        bool starter=starter_id(name);
        bool special=name==U"npc_900130";
        auto hours=schedule(h,day,category_code,chase,prior_chase,starter,special);
        if(!hours)return -1;
        if(category_code==5){
            Schedule::Span work;
            if(!mix_work(p,*hours,work))return -1;
            if(work.contains(minute))return 0;
        }
        if(!hours->open(minute)){
            // Only DM allows a warm-up outside ranked hours. Personal
            // errands, work, days off and streamer commitments still win.
            if(!dm || hours->off || hours->today.contains(minute) || hours->previous.contains(minute+1440) ||
               hours->work.contains(minute) || (category_code==6 && minute>=840 && minute<1320))return 0;
            int early=30+int(world::draw(append_hash(h,"/dm-early"),61));
            int late=30+int(world::draw(append_hash(h,"/dm-late"),61));
            if(pos(hours->start-minute,1440)>early && pos(minute-hours->stop,1440)>late)return 0;
        }
        if(day>1){
            auto saved=dict(rhythm.get(p));
            int64_t when;
            if(!number(date.get(saved),when)||when!=day)return -1;
            auto plan=dict(event.get(saved));
            if(!plan)return -1;
            int64_t count=0;
            dictionary_size(plan,nullptr,&count,0);
            if(count){
                int64_t l,r;
                if(!number(first.get(plan),l)||!number(last.get(plan),r))return -1;
                if(minute>=l && minute<r)return 0;
            }
            if(minute>=720){
                // Calendar intervals can move a meal even within a single poll.
                int lunch=meal(rows,hours->lunch,hours->duration,last_end);
                if(lunch)return lunch<0?-1:0;
                if(minute>=1080){
                    int dinner=meal(rows,hours->dinner,hours->duration,last_end);
                    if(dinner)return dinner<0?-1:0;
                }
            }
        }
        return 1;
    }
};

bool online(void* rows,int n,void* args,Result& out,bool dm=false){
    if(length(args)!=7 || !dictionary_size || nr_calendar::key_count!=4)return false;
    int64_t day,minute,first,last;
    if(!number(array_at(args,1),day)||day<1||day>10000000||
       !number(array_at(args,2),minute)||minute<0||minute>=1440||
       !number(array_at(args,4),first)||!number(array_at(args,5),last)||
       first<0||first>=last||last>n||last-first>64)return false;
    auto guards=array(array_at(args,3));
    ClubTier division;
    Eligibility gate;
    gate.day=int(day);gate.minute=int(minute);
    if(!gate.load_guards(guards,dm?nullptr:&division))return false;
    auto lookup=dict(array_at(args,6));
    if(!lookup && type(array_at(args,6))!=GDEXTENSION_VARIANT_TYPE_NIL)return false;
    out.reserve(last-first);
    for(int i=int(first);i<last;++i){
        Ptr row=array_at(rows,i);
        // DM passes server rows, FACEIT passes owner IDs or profiles.
        if(dm){
            if(!lookup)return false;
            row=gate.id.get(dict(row));
            if(!row)return false;
        }
        auto p=dict(row);
        if(lookup){
            auto key=const_cast<void*>(row);
            p=type(row)==STR && has(lookup,key)?dict(dict_index(lookup,key)):nullptr;
            auto id=gate.id.get(p);
            if(!id||!nr_calendar::equal(id,row))p=nullptr;
        }
        out.push_back(p?gate.check(p,dm,&division):-1);
    }
    return true;
}

// The script owns party choices and RNG. Reject the entire draw tape for
// social searches, where rival preferences can consume a different draw.
bool assemble(void* rows,int n,void* args,Result& out){
    if(length(args)!=7||n>1024||type(array_at(args,6))!=F64)return false;
    auto entries=dict(array_at(args,1));
    auto allies=array(array_at(args,3)),enemies=array(array_at(args,4)),picked=array(array_at(args,5));
    int64_t now;
    if(!entries||!number(array_at(args,2),now)||!allies||!enemies||!picked||
       length(allies)>5||length(enemies)>5||length(picked)>10)return false;
    int a=int(length(allies)),b=int(length(enemies)),need=10-a-b-int(length(picked));
    Value draws(F64,array_at(args,6));
    int trials=36*(5-a);
    if(need<0||need>n||size(draws.ptr())!=3*need+1+trials)return false;
    auto tape=f_index(draws.ptr(),0);
    Key id("id"),targets("rival_targets"),since("since"),elo("elo"),role("preferred_role"),entry("ENTRY");
    std::u32string name;
    auto ordinary=[&](void* p){
        auto rivals=targets.get(p);
        if(rivals && (!array(rivals)||length(array(rivals))))return false;
        return text(id.get(p),name)&&name.find(U"npc_alt_")!=0;
    };
    void* players[10];
    int count=0;
    for(auto group:{allies,picked}){
        for(int i=0;i<length(group);++i)players[count++]=dict(array_at(group,i));
    }
    std::vector<int> left;
    left.reserve(n);
    for(int i=0;i<n;++i){
        if(!ordinary(dict(array_at(rows,i))))return false;
        left.push_back(i);
    }
    int cursor=0;
    for(int k=0;k<need;++k){
        int best=-1;
        int64_t longest=-1;
        for(int j=0;j<3;++j){
            double draw=tape[cursor++];
            if(!integer(draw,0,int(left.size())-1))return false;
            auto p=dict(array_at(rows,left[int(draw)]));
            auto key=const_cast<void*>(id.get(p));
            auto row=has(entries,key)?dict(dict_index(entries,key)):nullptr;
            int64_t start;
            if(!optional_number(since.get(row),start,now))return false;
            auto wait=std::max<int64_t>(0,now-start);
            if(wait>longest){longest=wait;best=int(draw);}
        }
        out.push_back(left[best]);
        players[count++]=dict(array_at(rows,left[best]));
        left.erase(left.begin()+best);
    }
    for(int i=0;i<b;++i)players[count++]=dict(array_at(enemies,i));
    double packet[214]={double(a),double(b),tape[cursor++],22.0};
    if(!std::isfinite(packet[2]))return false;
    Ptr roles[10];
    for(int i=0;i<10;++i){
        auto p=players[i];
        if(!ordinary(p)||!get_number(elo.get(p),packet[4+i]))return false;
        auto r=role.get(p);
        if(!r)r=entry.key.ptr();
        if(type(r)!=STR)return false;
        int bit=0;
        while(bit<i&&!nr_calendar::equal(roles[bit],r))++bit;
        roles[i]=r;
        packet[14+i]=1<<bit;
    }
    std::copy_n(tape+cursor,trials,packet+34);
    Result teams;
    if(!partition(packet,34+trials,teams))return false;
    out.insert(out.end(),teams.begin(),teams.end());
    return true;
}

// Fuse ordinary introductory-day intent with the existing population scan.
// Retain the original packed rolls for every unresolved row. A positive
// intent (-2) still has to pass bans and the complete availability gate.
bool arrivals(void* rows,int n,void* args,Result& out){
    if((length(args)!=12&&length(args)!=13)||!queue(rows,n,args,out,true))return false;
    ClubTier division;
    if(length(args)==13 && !(division.tiers=dict(array_at(args,12))))return false;
    int64_t day,minute;
    auto athletes=dict(array_at(args,11));
    if(!athletes||!number(array_at(args,3),day)||day!=1||
       !number(array_at(args,4),minute)||out.size()>257)return false;
    Eligibility gate;
    Key retired_pro("pro_retired_day_v1");
    double packet[514]={1.0,double(minute)},answers[128];
    size_t offsets[128],count=0;
    for(size_t i=1;i<out.size();i+=2){
        if(out[i]>=0||((int(out[i+1])>>14)&127)<12)continue; // existing or ladder
        auto p=dict(array_at(rows,-1-int(out[i])));
        auto key=gate.id.get(p);
        if(!text(key,gate.name)||has(athletes,const_cast<void*>(key))||retired_pro.get(p))continue;
        auto career=dict(gate.life_key.get(p));
        if(!career)continue;
        int category=division.resolve(gate,p,career);
        if(category<0 && (!empty_string(gate.club.get(career))||!empty_string(gate.mix_key.get(career)))){
            if(!division.tiers || !division.mixed(gate,p,career))continue;
            category=5;
        }
        int64_t age;
        if(!optional_number(gate.age.get(dict(gate.development.get(p))),age,23)||age>40)continue;
        auto h=hash_id(gate.name);
        if(category<0)category=gate.kind(p,h);
        if(category<0)continue;
        bool chase=false;
        if(auto raw=gate.psychology.get(p)){
            int64_t expiry;
            auto data=dict(raw);
            if(!data||!optional_number(gate.until.get(data),expiry,0))continue;
            if(expiry>=1){
                std::u32string mood;
                if(auto v=gate.reaction.get(data);v&&!empty_string(v)&&!text(v,mood))continue;
                chase=mood==U"CHASE";
            }
        }
        auto q=packet+2+4*count;
        q[0]=double(h);
        q[1]=category;
        q[2]=category==8&&!chase&&!starter_id(gate.name)&&daily_roll(day_prefix(h,1),"exception-v2")<3;
        q[3]=chase;
        offsets[count++]=i;
    }
    if(!count)return true;
    PackedOutput decisions{answers,count};
    if(!ranked(packet,2+4*count,decisions)||!decisions.complete())return false;
    size_t next=0,write=1;
    for(size_t i=1;i<out.size();i+=2){
        bool decided=next<count && i==offsets[next];
        if(decided && !answers[next++])continue;
        out[write++]=out[i];
        out[write++]=decided?-2:out[i+1];
    }
    out.resize(write);
    return true;
}
} // namespace faceit
