// Short-lived decisions for a single coordinator slice. No profile pointer
// survives a call. -1 always means replay the original GDScript operation.
namespace clock_batch {
using faceit::optional_number;
using faceit::empty_string;
using faceit::flag_off;

struct Activity : faceit::Eligibility {
    static inline DispatchKey identity{"link_identity"},ambition{"profile_ambition"},goal{"kind"},pro_retired{"pro_retired_day_v1"},
        fatigue{"fatigue"},school{"training_plan_day"},training{"training_plan_minute"},
        sleep{"sleep_plan_start"},aim{"aim_start"},cup{"aim_cup_start"},played{"aim_count"},aim_day{"aim_day"},
        pro{"pro_career"},human{"player_name"},rating{"elo"},matches{"matches"};
    static inline DispatchKey wake{"last_npc_wake_at"},slept{"last_npc_sleep_day"};
    ClockFactors factors;
    bool ordinary(void* p){
        auto career=dict(life_key.get(p));
        return career && empty_string(club.get(career)) && empty_string(mix_key.get(career)) &&
               empty_string(occupation.get(p)) && !retired_day.get(p) && flag_off(retired.get(p));
    }
    bool has_goal(void* p,bool duel){
        auto current=dict(ambition.get(dict(identity.get(p))));
        auto v=goal.get(current);
        if(empty_string(v))return false;
        std::u32string label;
        if(!text(v,label))return true;
        return duel?(label==U"AIM_DUELS"||label==U"AIM_WINS"):label==U"FACEIT_WINS";
    }
    static double trait(uint32_t h){
        double u=double(mix(append_hash(h,"/life-v1/interest-v2/FACEIT"))%1001)/1000.;
        if(u<.12)return .03+(.18-.03)*(u/.12);
        if(u<.35)return .18+(.70-.18)*((u-.12)/.23);
        if(u<.82)return .70+(1.30-.70)*((u-.35)/.47);
        return 1.30+(2.40-1.30)*((u-.82)/.18);
    }
    // Compute the same horizon as ranked_free_minutes. A disputed
    // rounding boundary or a fatigue recovery calculation stays in script.
    int session(void* p,const faceit::Schedule& hours,int horizon,double chance,int roll){
        double tired;
        if(!get_number(fatigue.get(dict(condition.get(p))),tired))return -1;
        int left=hours.stop-minute;
        if(minute>=hours.start && hours.start>hours.stop)left+=1440;
        else if(minute<hours.start)left=hours.overnight-minute;
        left=std::clamp(left,0,horizon);
        if(left>0){
            auto work=hours.work;
            if(hours.category==5 && !mix_work(p,hours,work))return -1;
            if(work.begin>minute)left=std::min(left,work.begin-minute);
            auto plan=dict(event.get(dict(rhythm.get(p))));
            auto ledger=dict(activity.get(p));
            int64_t at;
            if(!plan||!ledger||!optional_number(first.get(plan),at,-1))return -1;
            if(at>minute && at-minute<left)left=int(at-minute);
            if(!optional_number(school.get(ledger),at,-1))return -1;
            if(at==day){
                if(!optional_number(training.get(ledger),at,-1))return -1;
                if(at>minute && at-minute<left)left=int(at-minute);
            }
            int64_t now=(day-1)*1440LL+minute;
            for(auto k:{&sleep,&aim,&cup}){
                if(!optional_number(k->get(ledger),at,-1))return -1;
                if(at>now && at-now<left)left=int(at-now);
            }
            auto spans=array(intervals.get(p));
            auto free=nr_calendar::query(spans,length(spans),nr_calendar::NEXT,now,left,0);
            if(free<0||free>left)return -1;
            left=int(free);
        }
        double x=double(left)/horizon;
        double scaled=chance*(.12+(1.-.12)*(x*x*(3.-2.*x)));
        if(std::abs(scaled-std::floor(scaled)-.5)<.002)return -1;
        if(roll>=std::round(scaled))return 0;
        if(tired<=25. || roll+.502<scaled*(1.-35.*.012))return 1;
        // Same break as Habits._break_minutes. The strain floor is at
        // most 12 and therefore cannot affect this 25+ multiplier.
        auto ledger=dict(activity.get(p)),health=dict(condition.get(p));
        int64_t now=(day-1)*1440LL+minute,ended,at;
        if(!ledger||!presence::Fields{ledger}.time(presence::LastEnd,ended,-1))return -1;
        if(ended>=0 && ended<now){
            bool recover=true;
            if(auto raw=wake.get(health)){
                if(!number(raw,at))return -1;
                recover=ended>at;
            }else if(ended/1440+1<day){
                if(!optional_number(slept.get(health),at,-1))return -1;
                recover=at<day;
            }
            if(recover){
                double raw=std::clamp(tired-8.*(double(std::min<int64_t>(240,now-ended))/60.),0.,100.)/.1;
                if(std::abs(raw-std::floor(raw)-.5)<.002)return -1;
                tired=std::floor(raw+.5)*.1;
            }
        }
        scaled*=1.-std::clamp(tired-25.,0.,35.)*.012;
        if(std::abs(scaled-std::floor(scaled)-.5)<.002)return -1;
        if(roll>=std::round(scaled))return 0;
        return 1;
    }
    int intent(void* p,void* athletes,int rolls,double factor,int horizon,faceit::ClubTier& division){
        auto key=id.get(p);
        if(!text(key,name)||name==U"npc_900130"||has(athletes,const_cast<void*>(key))||
           pro_retired.get(p)||has_goal(p,false))return -1;
        auto career=dict(life_key.get(p));
        if(!career||!empty_string(occupation.get(p))||retired_day.get(p)||!flag_off(retired.get(p)))return -1;
        int k=-1;
        if(!empty_string(club.get(career))){
            k=division.resolve(*this,p,career);
            if(k<0)return -1;
        }else if(!empty_string(mix_key.get(career))){
            std::u32string label;
            auto raw=category.get(p);
            if(!flag_off(streamer.get(p))||(raw&&!empty_string(raw)&&!text(raw,label))||label==U"STREAMER")return -1;
            k=5;
        }
        int64_t years;
        if(!optional_number(age.get(dict(development.get(p))),years,23)||years>40)return -1;
        auto h=faceit::hash_id(name);
        if(k<0)k=kind(p,h);
        if(k<0)return -1;
        bool chase=false,prior_chase=false;
        if(auto raw=psychology.get(p)){
            auto data=dict(raw);
            int64_t expiry;
            if(!data||!optional_number(until.get(data),expiry,0))return -1;
            if(expiry>=day-1){
                std::u32string mood;
                if(auto v=reaction.get(data);v&&!empty_string(v)&&!text(v,mood))return -1;
                prior_chase=mood==U"CHASE";
                chase=prior_chase && expiry>=day;
            }
        }
        double multiplier;
        if(!factors.read(p,day,trait(h),false,multiplier))return -1;
        auto hours=faceit::schedule(h,day,k,chase,prior_chase,faceit::starter_id(name),false);
        if(!hours)return -1;
        constexpr double base[]={16,20,25,38,35,28,31,24,22,15};
        double chance=base[k]*factor*(hours->ranked_interest*multiplier);
        chance*=hours->weekend;
        if(hours->marathon)chance*=1.6;
        if(chase)chance*=1.35;
        double preference=k==3?1.38:(k==6?.88:1.);
        double threshold=std::clamp(chance*100.*preference,0.,8500.);
        int roll=rolls&16383;
        if(!std::isfinite(threshold)||std::abs(threshold-std::floor(threshold)-.5)<.002)return -1;
        return roll>=std::round(threshold)?0:session(p,*hours,horizon,threshold,roll);
    }
};

// Signed one-based removals in insertion order. Busy owners leave without
// a cooldown. Expirations keep the script's normal cooldown and journal.
bool prune(void* rows,int n,void* args,Result& out){
    if(length(args)!=5)return false;
    auto entries=dict(array_at(args,1)),busy=dict(array_at(args,2)),preparing=dict(array_at(args,3));
    int64_t now;
    if(!entries||!busy||!preparing||!number(array_at(args,4),now))return false;
    Key since("since"),until("until");
    out.push_back(n);
    for(int i=0;i<n;++i){
        auto key=const_cast<void*>(array_at(rows,i));
        if(type(key)!=STR||!has(entries,key))return false;
        if(has(busy,key)||has(preparing,key)){
            out.push_back(-1-i);
            continue;
        }
        auto row=dict(dict_index(entries,key));
        int64_t start,end;
        if(!number(since.get(row),start)||!number(until.get(row),end))return false;
        if(now<start||now>=end)out.push_back(1+i);
    }
    return true;
}

bool guards(Activity& a,Ptr inputs);

// Paid owners and helpers stay in roster order with the unclassified
// slots. Their observations and work decisions still belong to script.
bool volunteers(void* rows,int n,void* args,Result& out){
    if(length(args)<14||length(args)>17||!queue(rows,n,args,out,true))return false;
    faceit::ClubTier division;
    if(length(args)>=16 && !(division.tiers=dict(array_at(args,15))))return false;
    auto athletes=dict(array_at(args,11));
    int64_t day,minute,horizon;
    double factor;
    if(!athletes||!number(array_at(args,3),day)||day<2||day>10000000||
       !number(array_at(args,4),minute)||!get_number(array_at(args,12),factor)||
       !number(array_at(args,13),horizon)||horizon<1||horizon>1440||out.size()>257)return false;
    Activity a;
    a.day=int(day);a.minute=int(minute);
    bool check_known=length(args)>=15;
    faceit::ClubTier presence_tiers;
    if(check_known&&(!faceit::dictionary_size||nr_calendar::key_count!=4||
       !a.load_guards(array(array_at(args,14)),&presence_tiers)))return false;
    auto entries=dict(array_at(args,7)),cooldown=dict(array_at(args,8));
    size_t write=1;
    for(size_t i=1;i<out.size();i+=2){
        int rolls=int(out[i+1]);
        if(out[i]<0 && ((rolls>>14)&127)>=12){
            auto p=dict(array_at(rows,-1-int(out[i])));
            // Staff have a separate mode and shift, not an ordinary day.
            int intent=division.staff.get(p)?-1:a.intent(p,athletes,rolls,factor,int(horizon),division);
            if(intent==0)continue;
            if(intent==1)rolls=-2;
        }else if(check_known && out[i]>=0){
            auto p=dict(array_at(rows,int(out[i])));
            auto key=const_cast<void*>(a.id.get(p));
            if(key && !division.staff.get(p) && (has(entries,key)||has(cooldown,key))){
                int online=a.check(p,false,&presence_tiers);
                if(online>=0)rolls=online?-3:-4;
            }
        }
        out[write++]=out[i];out[write++]=rolls;
    }
    out.resize(write);
    return true;
}

bool guards(Activity& a,Ptr inputs){
    auto list=array(inputs);
    if(!faceit::dictionary_size||nr_calendar::key_count!=4||length(list)!=7)return false;
    for(int i=0;i<7;++i)if(!(a.guards[i]=dict(array_at(list,i))))return false;
    return true;
}

// Resolve the current physical slot AND the minute gate in one read.
// Zero replays the authoritative lookup. Signed one-based slots encode
// online/offline and never survive a frame boundary.
bool queue_slots(void* rows,int n,void* args,Result& out){
    if(length(args)!=8)return false;
    int64_t day,minute,start,stop;
    auto people=array(array_at(args,6)),positions=dict(array_at(args,7));
    faceit::Eligibility gate;
    if(!people||!positions||!faceit::dictionary_size||nr_calendar::key_count!=4||
       !number(array_at(args,1),day)||day<1||day>10000000||
       !number(array_at(args,2),minute)||minute<0||minute>=1440||
       !number(array_at(args,4),start)||!number(array_at(args,5),stop)||
       start<0||stop>n||stop<=start||stop-start>64)return false;
    gate.day=int(day);gate.minute=int(minute);
    auto sets=array(array_at(args,3));
    faceit::ClubTier division;
    if(!gate.load_guards(sets,&division))return false;
    auto count=length(people);
    for(int i=int(start);i<stop;++i){
        out.push_back(0);
        auto key=const_cast<void*>(array_at(rows,i));
        int64_t slot;
        if(type(key)!=STR||!has(positions,key)||!number(dict_index(positions,key),slot)||slot<0||slot>=count)continue;
        auto p=dict(array_at(people,slot));
        auto id=gate.id.get(p);
        if(!id||!nr_calendar::equal(id,key))continue;
        int available=gate.check(p,false,&division);
        if(available>=0)out.back()=double(available?slot+1:-slot-1);
    }
    return true;
}

// The caller has checked today's remaining minutes and fatigue budget.
// Only inspect same-day 15-minute boundaries. A disputed boundary returns
// no result so the original forecast can handle bookings or a date change.
bool dm_departure(void* rows,int n,void* args,Result& out){
    if(n!=1||length(args)!=4)return false;
    int64_t at,end;
    Activity a;
    if(!number(array_at(args,1),at)||at<0||at>=14400000000LL||
       !number(array_at(args,2),end)||end<=at/15+1||end>at/15+7||
       (end-1)/96!=at/1440||!guards(a,array_at(args,3)))return false;
    auto p=dict(array_at(rows,0));
    if(!p||!a.ordinary(p))return false;
    a.day=int(at/1440)+1;
    for(auto b=at/15+1;b<end;++b){
        a.minute=int(b%96)*15;
        int answer=a.check(p,true);
        if(answer<0)return false;
        if(!answer){end=b;break;}
    }
    out.push_back(double(end));
    return true;
}

// DM has separate pre- and post-session windows and permits warm-ups.
// Same stable PCG draws and day rolls as Arrivals.pro_window. A camp can
// only replace a window with [19:00,21:00), so never reject during it.
bool outside_pro_window(uint32_t h,int day,int minute){
    if(minute>=1140&&minute<1260)return false;
    auto prefix=day_prefix(h,day);
    int offset=int(world::draw(append_hash(h,"/dm-time-offset"),31))+life(prefix,"pro-dm-jitter",61)-30;
    int habit=life(prefix,"pro-dm-change")<14?life(prefix,"pro-dm-alternate",3):
        int(world::draw(append_hash(h,"/dm-pro-habit"),3));
    if(habit==0)return minute<480+offset||minute>=630+offset;
    if(habit==1)return minute<1320+offset&&minute>=60+offset;
    return minute<1020+offset||minute>=1260+offset;
}

bool writable(void* d){
    if(!d||!dictionary_readonly)return false;
    GDExtensionBool ro=1;
    dictionary_readonly(d,nullptr,&ro,0);
    return !ro;
}

bool dm_route(void* rows,int n,void* args,Result& out){
    if(!admission(rows,n,args,out,true))return false;
    Activity a;
    faceit::ClubTier division;
    if(length(args)>=16 && !(division.tiers=dict(array_at(args,15))))return false;
    const bool compact=length(args)==17;
    auto camps=compact?dict(array_at(args,16)):nullptr;
    if(compact&&!camps)return false;
    int64_t day,at,pos;
    if(!guards(a,array_at(args,14))||!number(array_at(args,4),day)||day<1||day>10000000||
       !number(array_at(args,13),at)||at<(day-1)*1440||at>=day*1440||!number(array_at(args,2),pos))return false;
    a.day=int(day);a.minute=int(at%1440);
    auto route=array(array_at(args,1));
    Key adaptive("adaptive_training"),plan("plan");
    auto date=decimal_suffix(uint32_t(day));
    auto lottery=suffix("/dm-day/").then(date),pro=suffix("/dm-pro-public-day-v2/").then(date);
    // Same deterministic daily draw as Arrivals.daily_dm_intent. Read the
    // live training plan once for this candidate, never across a yield.
    auto daily=[&](void* p,uint32_t h,int k){
        if(k<0||k>9)return -1;
        const bool club=k<3,weekend=day%7>=5;
        int draw=int(world::draw((club?pro:lottery).apply(h),100));
        int low=club?2:5,high=club?(weekend?60:40):98;
        if(draw<low||draw>=high)return int(draw<low);
        auto current=dict(plan.get(dict(adaptive.get(p))));
        int64_t start,end;
        if(!optional_number(a.first.get(current),start,999999)||!optional_number(a.until.get(current),end,0))return -1;
        double input[]={double(day),double(h),double(start<=day && day<end)},factor;
        PackedOutput result{&factor,1};
        if(!motivation(input,3,result)||!result.complete())return -1;
        constexpr int rates[]={12,16,20,91,92,86,78,72,60,46};
        int chance=rates[k];
        if(club)chance+=int(world::draw(append_hash(h,"/dm-pro-affinity-v2"),17))-8;
        double boost=1.;
        if(weekend){
            boost=(club?1.25:(k==3||k==4||k==6?1.45:1.70))+double(personal(h,"weekend-interest",31))/100.;
            if(!club)chance=std::min(98,int(std::round(chance*boost)));
        }
        double scaled=chance*factor*(club?boost:1.);
        return int(draw<std::clamp(int(std::round(scaled)),low,high));
    };
    // Keep offsets relative to the original wrapped block, even when
    // every candidate is rejected. The first element is its full length.
    size_t kept=1;
    for(size_t i=1;i<out.size();++i){
        int64_t slot;
        if(!number(array_at(route,(pos+int(out[i]))%length(route)),slot)||slot<0||slot>=n)return false;
        auto p=dict(array_at(rows,slot));
        auto& code=out[kept++];
        code=out[i];
        if(division.staff.get(p))continue;
        // Both the priority pass and the ordinary second chance of camp
        // members must reach script. For everyone else a negative daily
        // draw needs no calendar scan. A win never proves availability.
        int intent=-1;
        bool mixed=false;
        if(division.tiers){
            auto key=const_cast<void*>(a.id.get(p));
            if(camps&&key&&has(camps,key))continue;
            auto career=dict(a.life_key.get(p));
            int tier=division.resolve(a,p,career);
            if(text(key,a.name) && a.name!=U"npc_900130" && !has(a.guards[5],key) && dict(a.condition.get(p))){
                auto h=faceit::hash_id(a.name);
                if(tier>=0)intent=daily(p,h,tier);
                else if(a.ordinary(p))intent=daily(p,h,a.kind(p,h));
                else if(compact&&division.mixed(a,p,career)){
                    mixed=true;
                    intent=daily(p,h,5);
                }
                if(intent==0){
                    if(compact&&writable(p)&&writable(dict(a.condition.get(p))))--kept;
                    else code+=128*4;
                    continue;
                }
                if(tier>=0&&compact&&intent==1&&outside_pro_window(h,a.day,a.minute)){
                    // A legacy ledger, profile or plan may migrate during
                    // the script query. Never skip those side effects.
                    auto ledger=dict(a.activity.get(p)),health=dict(a.condition.get(p));
                    if(writable(p)&&writable(ledger)&&writable(health)&&
                       presence::clear({ledger},{health},a.day,at))--kept;
                }
            }
            if(tier>=0)continue; // club-specific windows stay in script
        }
        int answer=a.check(p,true,mixed?&division:nullptr);
        // An unavailable mix player cannot enter. A possible arrival still
        // needs live fixture checks in script, even after a winning draw.
        if(mixed && answer!=0)continue;
        // 0 unavailable, 1 still needs script intent, 2 accepts, 3 declines.
        // check() excluded clubs, mixes, athletes and reserved NPCs.
        if(answer==1){
            if(!division.tiers && a.name!=U"npc_900130" && a.ordinary(p)){
                auto h=faceit::hash_id(a.name);
                intent=daily(p,h,a.kind(p,h));
            }
            if(intent>=0)answer=intent?2:3;
        }
        if(compact&&(answer==0||answer==3)&&writable(p)&&writable(dict(a.condition.get(p))))--kept;
        else code+=128*(answer+1);
    }
    out.resize(kept);
    return true;
}

// Only the current hour of a regular poll. Carry-over, injury, paid and
// noncanonical rows are still evaluated by the script in roster order.
bool duels(void* rows,int n,void* args,Result& out){
    const bool extended=length(args)==10;
    if(!extended && length(args)!=9)return false;
    auto clubs=extended?dict(array_at(args,9)):nullptr;
    if(extended&&!clubs)return false;
    Key tier("tier");
    Activity a;
    int64_t day,minute,first,last,previous;
    auto busy=dict(array_at(args,6)),waiting=dict(array_at(args,7));
    if(!busy||!waiting||!guards(a,array_at(args,3))||
       !number(array_at(args,1),day)||day<1||day>10000000||
       !number(array_at(args,2),minute)||minute<0||minute>=1440||
       !number(array_at(args,4),first)||!number(array_at(args,5),last)||first<0||last<=first||last>n||last-first>64||
       !number(array_at(args,8),previous))return false;
    int64_t now=(day-1)*1440+minute,start=now-minute%60;
    if(previous<start||previous>=now)return false;
    a.day=int(day);a.minute=int(minute);
    auto hour=decimal_suffix(uint32_t(minute/60));
    auto due=suffix("aim-minute/").then(hour),patience=suffix("aim-patience/").then(hour),lottery=suffix("aim-arrival/").then(hour);
    for(int i=int(first);i<last;++i){
        out.push_back(-1);
        auto p=dict(array_at(rows,i));
        auto key=const_cast<void*>(a.id.get(p));
        if(!text(key,a.name)||has(busy,key)||has(waiting,key)||a.human.get(p)||a.pro.get(p)||faceit::ClubTier::staff.get(p))continue;
        auto h=faceit::hash_id(a.name),prefix=day_prefix(h,int(day));
        auto arrival=start+mix(due.apply(prefix))%60;
        auto expiry=arrival+5+mix(patience.apply(prefix))%8;
        if(arrival<=previous||arrival>now||now>=expiry){out.back()=0;continue;}
        int clear=a.check(p);
        if(clear<0&&!extended)continue;
        if(!clear){out.back()=0;continue;}
        auto state=dict(a.activity.get(p));
        int64_t date,count,elo,played;
        double fatigue;
        if(clear<0){
            // A regular poll often finds an owner mid-break or asleep.
            // Never bypass Form.ensure or ledger migrations on old data.
            auto health=dict(a.condition.get(p));
            presence::Fields ledger{state};
            int64_t rest;
            if(!health||!state||!presence::canonical_form({health})||!presence::canonical_ledger(ledger)||
               !ledger.time(presence::Until,rest,INT64_MIN)||rest==INT64_MIN)continue;
            if(rest>now||has(a.guards[4],key)){out.back()=0;continue;}
            int64_t left,right;
            if(ledger.time(presence::SleepDay,date)&&date==day&&ledger.time(presence::SleepStart,left)&&
               ledger.time(presence::SleepEnd,right)&&left<=now&&now<right){out.back()=0;continue;}
        }
        if(!optional_number(a.aim_day.get(state),date,0)||!optional_number(a.played.get(state),count,0)||
           !optional_number(a.rating.get(p),elo,650)||!optional_number(a.matches.get(p),played,0)||
           !get_number(a.fatigue.get(dict(a.condition.get(p))),fatigue)||a.has_goal(p,true))continue;
        if(date==day&&count>=6){out.back()=0;continue;}
        auto pack=a.streamer.get(p);
        if(pack&&type(pack)!=BOOL)continue;
        double weight=elo>=1800||played>=650||!flag_off(pack)?1.:.30;
        if(clear<0){
            auto career=dict(a.life_key.get(p));
            if(!career)continue;
            auto tag=const_cast<void*>(a.club.get(career));
            if(!empty_string(tag)){
                if(type(tag)!=STR||!has(clubs,tag))continue;
                int64_t level;
                if(!number(tier.get(dict(dict_index(clubs,tag))),level))continue;
                weight=level>=2?.060:level==1?.125:.265;
            }else if(!empty_string(a.mix_key.get(career))){
                // Streamers keep their group even when playing a mix.
                std::u32string category;
                auto raw=a.category.get(p);
                if(raw&&!empty_string(raw)&&!text(raw,category))continue;
                if(flag_off(pack)&&category!=U"STREAMER")weight=.28;
            }
        }
        weight*=.75+double(h%51)/100.;
        weight*=std::clamp((70.-fatigue)/35.,0.,1.);
        if(day>1){
            double factor;
            double u=double(mix(append_hash(h,"/life-v1/interest-v2/AIM"))%1001)/1000.;
            if(!a.factors.read(p,day,.35+(1.65-.35)*u,true,factor))continue;
            double mode=.60+.004*life(day_prefix(h,0),"mode/AIM",101)+.006*life(prefix,"mode/AIM",101);
            weight*=mode*factor;
        }
        double roll=double(mix(lottery.apply(prefix))%10000)/10000.;
        if(!std::isfinite(weight)||std::abs(weight-roll)<1e-6)continue;
        // A winning draw is not an admission. Keep the full availability
        // check in script for a disputed slot (encoded as -arrival-2).
        out.back()=roll<weight?double(clear<0?-arrival-2:arrival+1):0.;
    }
    return true;
}

// Preserve input slots and the existing full packet, including offsets for
// empty anchors. Instantiate the unbounded path without an inner-loop check
// for wide (including ordinary night) queues.
template<bool bounded>
void neighbours_body(int n,const std::vector<std::u32string>& names,const int* ratings,const int* radii,int max_radius,Result& out){
    int order[256];
    // Sort once by Elo then ID. Each anchor merges equidistant Elo
    // bands in lexical order instead of sorting its neighbours anew.
    for(int i=0;i<n;++i)order[i]=i;
    std::sort(order,order+n,[&](int l,int r){
        return ratings[l]==ratings[r]?names[l]<names[r]:ratings[l]<ratings[r];
    });
    int starts[257],group[256],groups=0;
    for(int j=0;j<n;++j){
        if(!j||ratings[order[j]]!=ratings[order[j-1]])starts[groups++]=j;
        group[order[j]]=groups-1;
    }
    starts[groups]=n;
    out.resize(2*n+1);
    for(int i=0;i<n;++i){
        out[i]=radii[i];
        out[n+i]=double(out.size());
        int lo=group[i]-1,hi=group[i];
        while(lo>=0||hi<groups){
            int left=lo>=0?ratings[i]-ratings[order[starts[lo]]]:30000000;
            int right=hi<groups?ratings[order[starts[hi]]]-ratings[i]:30000000;
            int gap=std::min(left,right);
            // Every later gap is at least this large. No destination
            // can pass the existing radius test beyond the maximum.
            if constexpr(bounded){if(gap>max_radius)break;}
            int a=0,b=0,c=0,d=0;
            if(left==gap){a=starts[lo];b=starts[lo+1];--lo;}
            if(right==gap){c=starts[hi];d=starts[hi+1];++hi;}
            while(a<b||c<d){
                int j=(c==d||(a<b&&names[order[a]]<names[order[c]]))?order[a++]:order[c++];
                if(j!=i&&gap<=radii[j])out.push_back(j);
            }
        }
    }
    out[2*n]=double(out.size());
}

// Each anchor's list is in (distance, full ID) order, with the other player's
// radius already applied. Consumed slots are tombstoned in the script index.
bool neighbours(void* rows,int n,void* args,Result& out){
    if(n<2||n>256||length(args)!=3)return false;
    auto entries=dict(array_at(args,1));
    int64_t now;
    if(!entries||!number(array_at(args,2),now))return false;
    Key id("id"),elo("elo"),since("since"),until("until");
    std::vector<std::u32string> names(n);
    std::unordered_set<std::u32string> unique;
    int ratings[256],radii[256];
    for(int i=0;i<n;++i){
        auto p=dict(array_at(rows,i));
        auto k=const_cast<void*>(id.get(p));
        int64_t rating,begin,end;
        if(!text(k,names[i])||names[i].find(U"npc_alt_")==0||!unique.insert(names[i]).second||
           !number(elo.get(p),rating)||std::abs(rating)>10000000)return false;
        ratings[i]=int(rating);
        radii[i]=-1;
        if(!has(entries,k))continue;
        auto ticket=dict(dict_index(entries,k));
        if(!ticket||!number(until.get(ticket),end)||!number(since.get(ticket),begin))return false;
        if(end>now)radii[i]=band(rating,begin,now);
    }
    const int max_radius=*std::max_element(radii,radii+n);
    const auto ends=std::minmax_element(ratings,ratings+n);
    // Night/late wide searches retain the original merge. Bounding is only
    // useful when the observed Elo span actually exceeds the real radii.
    if(max_radius<2000&&max_radius<*ends.second-*ends.first)
        neighbours_body<true>(n,names,ratings,radii,max_radius,out);
    else
        neighbours_body<false>(n,names,ratings,radii,max_radius,out);
    return true;
}

// Select plain primary profiles only. Never resolve a loan, paid helper,
// renamed account, alternate slot or buyer through this shortcut.
bool profiles(void* rows,int n,void* args,Result& out){
    if(length(args)!=7)return false;
    void* sets[4];
    for(int j=0;j<4;++j)if(!(sets[j]=dict(array_at(args,j+1))))return false;
    int64_t start,stop;
    if(!number(array_at(args,5),start)||!number(array_at(args,6),stop)||
       start<0||stop>n||stop<=start||stop-start>128)return false;
    Key id("id"),no("faceit_no_account"),rename("faceit_name"),partner("darknet_duo_partner"),buyer("account_buyer");
    for(int i=int(start);i<stop;++i){
        auto k=const_cast<void*>(array_at(rows,i));
        out.push_back(0);
        if(type(k)!=STR||!has(sets[0],k)||has(sets[1],k)||has(sets[2],k)||has(sets[3],k))continue;
        auto p=dict(dict_index(sets[0],k));
        auto actual=id.get(p);
        if(actual&&nr_calendar::equal(actual,k)&&flag_off(no.get(p))&&!rename.get(p)&&
           empty_string(partner.get(p))&&flag_off(buyer.get(p)))out.back()=1;
    }
    return true;
}

// Prepare role caps, match-load deltas and Elo for ten independent owners.
// The coordinator validates old values and commits in scoreboard order.
// Keep snappedf, condition RNG and all archive/service writes in Godot.
bool progress(void* rows,int n,void* args,Result& out){
    if(n!=10||length(args)!=7)return false;
    auto board=array(array_at(args,1)),deltas=dict(array_at(args,2)),roles=array(array_at(args,3));
    int64_t won,rounds,floor;
    if(length(board)!=10||!deltas||length(roles)!=5||!number(array_at(args,4),won)||won<0||won>1||
       !number(array_at(args,5),rounds)||rounds<1||rounds>10000||!number(array_at(args,6),floor))return false;
    Key id("id"),elo("elo"),team("team"),role("role"),rating("rating"),preferred("preferred_role"),
        scores("role_skills"),counts("role_matches"),legacy("LURK"),dev("development"),skill("skill"),
        talent("talent_class"),potential("potential"),aptitude("role_aptitude_v1"),primary("primary"),secondary("secondary");
    auto index=[&](Ptr value){
        if(value&&type(value)==STR)for(int j=0;j<5;++j)if(nr_calendar::equal(value,array_at(roles,j)))return j;
        return -1;
    };
    for(int i=0;i<10;++i){
        auto p=dict(array_at(rows,i)),row=dict(array_at(board,i)),data=dict(dev.get(p));
        auto s=dict(scores.get(p)),c=dict(counts.get(p)),apt=dict(aptitude.get(data));
        auto key=const_cast<void*>(id.get(p));
        int chosen=index(role.get(row)),fav=index(preferred.get(p));
        int64_t side,old,delta;
        double base,pot,score;
        if(chosen<0||fav<0||!s||!c||legacy.get(s)||legacy.get(c)||!key||type(key)!=STR||
           !id.get(row)||!nr_calendar::equal(key,id.get(row))||!has(deltas,key)||
           !number(elo.get(p),old)||!number(dict_index(deltas,key),delta)||
           !number(team.get(row),side)||side<0||side>1||!get_number(rating.get(row),score)||
           !get_number(skill.get(p),base)||!get_number(potential.get(data),pot))return false;
        std::u32string kind;
        if(!text(talent.get(data),kind)||kind==U"PLAYER")return false;
        double maximum=kind==U"PRODIGY"?99:(kind==U"TALENT"?97:(kind==U"PROMISING"?93:89));
        int first=index(primary.get(apt)),second=index(secondary.get(apt));
        bool win=(side==0)==bool(won);
        out.push_back(double(old));
        out.push_back(double(std::max(floor,old+delta)));
        for(int j=0;j<5;++j){
            auto r=const_cast<void*>(array_at(roles,j));
            double value;
            if(type(r)!=STR||!has(s,r)||!get_number(dict_index(s,r),value)||value<1||value>100)return false;
            if(has(c,r)){
                auto v=dict_index(c,r);
                int64_t count;
                if(type(v)!=INT||!number(v,count)||count<0)return false;
            }
            bool main=first>=0&&second>=0?(j==first||j==second):j==fav;
            double cap=std::min(maximum,pot+(main?6.:0.));
            value=std::min(value,cap);
            if(j==chosen){
                cap=std::min({cap,pot+8.,base+(j==fav?22.:14.)});
                value=std::min(std::max(value,cap),value+(win?.45:.30)*std::clamp((cap-value)/25.,0.,1.));
            }
            out.push_back(value);
        }
        out.push_back(12.+std::clamp((rounds-20)*.24,-2.,8.));
        out.push_back(std::clamp(3.+(rounds-24)*.05,2.,4.5));
        out.push_back(std::clamp((score-1.)*11.,-5.,5.));
        out.push_back(std::clamp((score-1.)*9.,-4.,4.)+(win?1.:-1.));
    }
    return true;
}

// DM rows carry the prior counters as well as the next five 3-minute
// states. Training still sees each intermediate fatigue before XP accrues.
bool dm_load(void* rows,int n,void* args,Result& out){
    if(n<3||n>20||length(args)!=5)return false;
    auto people=dict(array_at(args,1));
    int64_t day,minutes,limit;
    if(!people||!number(array_at(args,2),day)||!number(array_at(args,3),minutes)||
       !number(array_at(args,4),limit)||minutes!=15||limit<15||limit>1440)return false;
    Key id("id"),condition("condition"),fatigue("fatigue"),strain("strain"),practice("dm_practice"),
        date("day"),time("minutes");
    for(int i=0;i<n;++i){
        auto key=const_cast<void*>(id.get(dict(array_at(rows,i))));
        if(!key||type(key)!=STR||!has(people,key))return false;
        auto p=dict(dict_index(people,key)),health=dict(condition.get(p)),ledger=dict(practice.get(p));
        double f,s;
        int64_t when,before=0;
        if(!get_number(fatigue.get(health),f)||!get_number(strain.get(health),s)||s<0||s>60||
           !optional_number(date.get(ledger),when,-1)||(when==day&&!optional_number(time.get(ledger),before,0)))return false;
        out.insert(out.end(),{f,s,double(before),double(std::min(limit,before+minutes))});
        for(int j=0;j<5;++j){
            f=std::min(100.,f+.8);
            s=std::min(60.,s+.08);
            out.push_back(f);out.push_back(s);
        }
    }
    return true;
}

// One full NPC practice window. Reuse the normal growth kernel five times
// in sequence, feeding back the snapped and capped attributes at each step.
// Return the last old/new pairs so the ledger reports only the fifth gain.
bool dm_growth(void* rows,int n,void* args,Result& out){
    if(n!=3||length(args)!=1||initialized_keys!=10||type(array_at(rows,2))!=F64)return false;
    auto attrs=dict(array_at(rows,0)),caps=dict(array_at(rows,1));
    Value params(F64,array_at(rows,2));
    // Five fixed values, then a credit/quality pair per three-minute step.
    if(!attrs||!caps||size(params.ptr())!=15)return false;
    auto p=f_index(params.ptr(),0);
    if(!p||!nr_cpu::bounded(p,15,1e9)||!integer(p[4],1,1023))return false;
    double packet[28]={p[0],p[1],0.,0.,p[2],p[3],0.,p[4]};
    for(int k=0;k<10;++k){
        auto key=attribute_keys[k].ptr();
        if(!has(attrs,key)||!get_number(dict_index(attrs,key),packet[8+k])||
           !has(caps,key)||!get_number(dict_index(caps,key),packet[18+k]))return false;
    }
    double pairs[20];
    for(int step=0;step<5;++step){
        packet[2]=p[5+2*step];
        packet[3]=p[6+2*step];
        PackedOutput result{pairs,20};
        if(!growth_batch(packet,28,result)||!result.complete())return false;
        for(int k=0;k<10;++k)if(pairs[k*2]>=0.)packet[8+k]=pairs[k*2+1];
    }
    out.assign(pairs,pairs+20);
    return true;
}
} // namespace clock_batch
