// Rebuild the two LIVE membership sets from the current lobbies on every
// poll. No pointer or decision survives the call. Malformed input discards
// both sets, so GDScript can apply its exact partial-roster/legacy rules.
namespace faceit_queue {
using namespace faceit_ranks;
GDExtensionInterfaceDictionaryOperatorIndex write;
GDExtensionInterfaceStringToUtf8Chars utf8;
GDExtensionPtrBuiltInMethod append;
bool init(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin){
    write=proc<GDExtensionInterfaceDictionaryOperatorIndex>("dictionary_operator_index");
    utf8=proc<GDExtensionInterfaceStringToUtf8Chars>("string_to_utf8_chars");
    Name push("push_back");
    append=builtin(ARR,push.ptr(),3316032543);
    return write && utf8 && append;
}

void store(void* dictionary,Var key,V kind,void* value){
    auto dest=write(dictionary,key);
    destroy(dest);
    from_type(kind)(dest,value);
}

// Accounts.owner_id accepts npc_alt_<owner>_<slot>. Non-ASCII names and
// extra separators in the slot are fine: only an exact four-part ID maps.
bool add(Var name,void* busy,void* owners){
    if(!name || type(name)!=STR)return false;
    char bytes[256];
    const auto n=utf8(str_ptr(const_cast<void*>(name)),bytes,sizeof(bytes));
    if(n<=0 || n>=int64_t(sizeof(bytes)))return false;
    std::string_view id(bytes,static_cast<size_t>(n));
    if(id.find('\0')!=id.npos)return false;
    GDExtensionBool yes=1;
    store(busy,name,presence::BOOL,&yes);
    if(id.substr(0,8)=="npc_alt_"){
        const auto cut=id.find('_',8);
        if(cut!=id.npos && id.find('_',cut+1)==id.npos){
            // Reuse the UTF-8 bytes between separators, including leading zeros.
            bytes[cut]=0;
            std::copy_n("npc_",4,bytes+4);
            Key owner(bytes+4);
            store(busy,owner.key.ptr(),presence::BOOL,&yes);
            store(owners,owner.key.ptr(),presence::BOOL,&yes);
            return true;
        }
    }
    store(owners,name,presence::BOOL,&yes);
    return true;
}

bool collect(Var games,void* output){
    Value active(ARR,games),busy(DICT),owners(DICT),order(ARR);
    int64_t count=0;
    length(active.ptr(),nullptr,&count,0);
    if(count<1 || count>10000)return false;
    Key lobby("lobby"),ours("ours"),theirs("theirs"),id("id");
    for(int64_t i=0;i<count;++i){
        auto game=at(active.ptr(),i);
        if(!game || type(game)!=DICT)return false;
        auto room=lobby.get(dict_ptr(const_cast<void*>(game)));
        if(!room || type(room)!=DICT)return false;
        for(auto side:{&ours,&theirs}){
            auto team=side->get(dict_ptr(const_cast<void*>(room)));
            if(!team || type(team)!=ARR)return false;
            Value members(ARR,team);
            int64_t size=0;
            length(members.ptr(),nullptr,&size,0);
            if(size!=5)return false;
            for(int j=0;j<5;++j){
                auto p=at(members.ptr(),j);
                if(!p || type(p)!=DICT)return false;
                auto key=id.get(dict_ptr(const_cast<void*>(p)));
                if(!add(key,busy.ptr(),owners.ptr()))return false;
                // Only actual playing slots belong in the comparison vector.
                // An alias adds a physical owner to busy, never an extra seat.
                GDExtensionConstTypePtr args[]={key};
                append(order.ptr(),args,nullptr,1);
            }
        }
    }
    Key slots("busy"),physical("owners"),ids("ids");
    store(output,slots.key.ptr(),DICT,busy.ptr());
    store(output,physical.key.ptr(),DICT,owners.ptr());
    store(output,ids.key.ptr(),ARR,order.ptr());
    return true;
}

void members(void*,GDExtensionClassInstancePtr,const Var* args,GDExtensionInt argc,
             GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    Value result(DICT);
    if(argc==1 && type(args[0])==ARR)collect(args[0],result.ptr());
    destroy(ret);
    from_type(DICT)(ret,result.ptr());
}
}
