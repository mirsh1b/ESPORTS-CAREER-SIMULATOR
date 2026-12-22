struct ClockFactors {
    Key rhythm{"life_rhythm_v2"},date{"day"},factors{"factors"},preferences{"life_preferences"},
        faceit{"FACEIT"},aim{"AIM"},phase{"life_phase_v1"},mode{"mode"},recovery{"RECOVERY"},
        vacation{"VACATION"},offseason{"OFFSEASON"},agent{"FREE_AGENT"},bench{"BENCH"},cup{"COMPETITION"};
    bool read(void* person,int64_t day,double seed,bool duel,double& factor){
        auto& activity=duel?aim:faceit;
        auto daily=dict(rhythm.get(person));
        int64_t stamp;
        if(!number(date.get(daily),stamp)||stamp!=day)return false;
        auto table=dict(factors.get(daily));
        if(!table)return false;
        double mood=1.,trait=seed;
        if(auto v=activity.get(table)){if(!get_number(v,mood))return false;}
        if(auto v=activity.get(dict(preferences.get(person)))){
            if(!get_number(v,trait))return false;
            trait=std::clamp(trait,.02,2.50);
        }
        factor=trait*mood;
        auto life=dict(phase.get(person));
        if(auto v=date.get(life)){
            if(!number(v,stamp))return false;
            if(stamp==day){
                if(auto m=mode.get(life)){
                    if(type(m)!=STR)return false;
                    auto is=[&](Key& k){return nr_calendar::equal(m,k.key.ptr());};
                    if(is(recovery))factor*=duel?.50:.35;
                    else if(is(vacation))factor*=.40;
                    else if(is(offseason))factor*=duel?.85:1.15;
                    else if(!duel&&(is(agent)||is(bench)))factor*=1.15;
                    else if(is(cup))factor*=duel?1.10:.85;
                }
            }
        }
        return std::isfinite(factor);
    }
};
// Inputs are borrowed for one uninterrupted coordinator slice.
// Each later-day row has [base*time, mode, weekend, seeded trait, goal*age,
// preference, marathon, chase, arrival]. Only the live session discount
// remains in script, and only if the unscaled threshold can win.
bool ranked_clock(void* rows,int n,void* args,Result& out){
    int64_t day;
    if(n<1||n>128||length(args)!=3||!number(array_at(args,1),day)||day<2||day>10000000||
       type(array_at(args,2))!=F64)return false;
    Value packet(F64,array_at(args,2));
    if(size(packet.ptr())!=9*n)return false;
    auto data=f_index(packet.ptr(),0);
    if(!data||!nr_cpu::bounded(data,n*9,1000000.))return false;
    ClockFactors factors;
    for(int i=0;i<n;++i){
        auto p=data+i*9;
        if(!flag(p[6])||!flag(p[7])||!integer(p[8],0,9999))return false;
        // A missing daily rhythm must be derived by the legacy script.
        // Fall back per player, without rejecting their neighbours.
        out.push_back(-1.);
        auto person=dict(array_at(rows,i));
        double factor;
        if(!factors.read(person,day,p[3],false,factor))continue;
        double chance=p[0]*(p[1]*factor*p[4]);
        chance*=p[2];
        if(p[6])chance*=1.6;
        if(p[7])chance*=1.35;
        if(!std::isfinite(chance))continue;
        const double threshold=std::clamp(chance*100.*p[5],0.,8500.);
        out.back()=p[8]>=std::round(threshold)?0.:threshold;
    }
    return true;
}

// The cached public and physical membership views are reusable only if
// every account still occupies the same slot. Compare actual IDs (not a
// hash, size or frame counter), including replacements inside a lobby.
bool same_rooms(void* rows,int n,void* args,Result& out){
    if(length(args)!=2||n<1||n>10000)return false;
    auto ids=array(array_at(args,1));
    if(!ids||length(ids)!=10*n)return false;
    Key lobby("lobby"),ours("ours"),theirs("theirs"),id("id");
    int at=0;
    for(int i=0;i<n;++i){
        auto room=dict(lobby.get(dict(array_at(rows,i))));
        for(Key* side:{&ours,&theirs}){
            auto team=array(side->get(room));
            if(!team||length(team)!=5)return false;
            for(int j=0;j<5;++j){
                auto key=id.get(dict(array_at(team,j)));
                if(!key||type(key)!=STR||!nr_calendar::equal(key,array_at(ids,at++)))return false;
            }
        }
    }
    out.push_back(1.);
    return true;
}
