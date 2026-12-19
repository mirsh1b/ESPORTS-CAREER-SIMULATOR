// Exact current-rules counterpart of NativeRound._current_round_valid.
// Old transport entry points and the CUDA host/device source are unchanged.
bool terminal_trace_valid(const double *v,int64_t n,int ct,int model,bool emergency,int decider){
    if(ct<0||ct>1||model<1||(emergency&&(decider<0||decider>1))||!trace_valid(v,n))return false;
    const int t=1-ct,winner=int(v[0]),reason=int(v[1]);
    int alive[]={5,5};
    int kills=0,plant_step=-1,terminal=0,last_kind=0,saved=0,last_save_actor=-1;
    for(int64_t at=6;at<n;at+=7){
        const int kind=int(v[at]),actor=int(v[at+1]);
        if(terminal!=0||kind>=HIT||(emergency&&kind!=KILL))return false;
        if(saved!=0&&kind!=SAVE&&kind!=SAVED_EXPLODE)return false;
        switch(kind){
        case KILL: {
            if(alive[0]==0||alive[1]==0||(plant_step>=0&&kills-plant_step>=4))return false;
            if(emergency&&int(actor>=5)!=decider)return false;
            const int victim=int(v[at+2]),helper=int(v[at+3]),flags=int(v[at+4]);
            if((helper<0||(flags&2)!=0)&&v[at+5]!=0)return false;
            --alive[int(victim>=5)];++kills;
            break;
        }
        case PLANT:
            if(plant_step>=0||int(actor>=5)!=t||alive[0]==0||alive[1]==0||kills<(model>=4?3:2))return false;
            plant_step=kills;
            break;
        case DEFUSE:
            if(plant_step<0||int(actor>=5)!=ct)return false;
            terminal=kind;
            break;
        case EXPLODE:
            if(plant_step<0||kills-plant_step<4)return false;
            terminal=kind;
            break;
        case SAVED_EXPLODE:
            if(plant_step<0||saved==0||saved!=alive[ct])return false;
            terminal=kind;
            break;
        case SAVE:
            if(plant_step<0||int(actor>=5)!=ct||kills-plant_step<2||kills-plant_step>=4||alive[ct]>2||alive[t]<alive[ct]+2)return false;
            // The transport validator already proved nonnegative live actors.
            if(last_save_actor>=actor)return false;
            last_save_actor=actor;++saved;
            break;
        case TIME:
            if(plant_step>=0||kills<6||alive[0]==0||alive[1]==0)return false;
            terminal=kind;
            break;
        default: return false;
        }
        last_kind=kind;
    }
    if(kills<1||kills>9||int(v[5])!=plant_step||bool(v[2])!=(plant_step>=0))return false;
    switch(reason){
    case ELIMINATION:
        return terminal==0&&last_kind==KILL&&alive[1-winner]==0&&alive[winner]>0&&(winner==t||plant_step<0);
    case DEFUSED: return winner==ct&&terminal==DEFUSE&&alive[ct]>0&&alive[t]==0;
    case BOMBED: return winner==t&&(terminal==EXPLODE||terminal==SAVED_EXPLODE);
    case EXPIRED: return winner==ct&&terminal==TIME;
    default: return false;
    }
}

// Diagnostic parity entry point: four context words followed by the trace.
// No RNG is passed or changed and the transport bounds remain authoritative.
void call_validate_terminal(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;
    int64_t valid=0;
    if(argc==1&&type(args[0])==F64){
        Value data(F64,args[0]);const auto n=size(data.ptr());
        if(n>=17&&n<=ROUND_TRACE_MAX_VALUES+4){
            const double *p=f_index(data.ptr(),0);
            if(p&&integer(p[0],0,1)&&integer(p[1],1,double(std::numeric_limits<int>::max()))&&flag(p[2])
                &&integer(p[3],double(std::numeric_limits<int>::min()),double(std::numeric_limits<int>::max()))){
                valid=terminal_trace_valid(p+4,n-4,int(p[0]),int(p[1]),p[2]!=0,int(p[3]))?1:0;
            }
        }
    }
    destroy(ret);from_type(INT)(ret,&valid);
}
