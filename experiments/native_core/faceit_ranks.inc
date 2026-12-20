// Positions of up to ten accounts after a single map. No cross-map cache.
// Result pairs (wanted index, rank) follow roster order. Missing slots are
// padded with (-1, 0). Ambiguous identities return the empty fallback signal.
namespace faceit_ranks {
constexpr auto ARR=GDEXTENSION_VARIANT_TYPE_ARRAY;
using Var=GDExtensionConstVariantPtr;
GDExtensionInterfaceArrayOperatorIndexConst at;
GDExtensionVariantGetInternalPtrFunc dict_ptr,str_ptr;
GDExtensionPtrBuiltInMethod length,dict_size;
GDExtensionPtrOperatorEvaluator less;

bool init(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin){
    auto internal=proc<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
    auto op=proc<GDExtensionInterfaceVariantGetPtrOperatorEvaluator>("variant_get_ptr_operator_evaluator");
    at=proc<GDExtensionInterfaceArrayOperatorIndexConst>("array_operator_index_const");
    if(!internal || !op || !at)return false;
    dict_ptr=internal(DICT);str_ptr=internal(STR);
    less=op(GDEXTENSION_VARIANT_OP_LESS,STR,STR);
    Name name("size");
    length=builtin(ARR,name.ptr(),3173160232);
    dict_size=builtin(DICT,name.ptr(),3173160232);
    return dict_ptr && str_ptr && less && length && dict_size;
}

struct Key {
    Storage key;
    explicit Key(const char* name){
        Storage s;str_new(s.ptr(),name);
        from_type(STR)(key.ptr(),s.ptr());dtor(STR)(s.ptr());
    }
    ~Key(){destroy(key.ptr());}
    Var get(void* d){return has(d,key.ptr())?dict_index(d,key.ptr()):nullptr;}
};
struct Entry { Var id; int64_t elo; };
bool evaluate(const Var* args,double* result,int64_t& count){
    Value people(ARR,args[0]),extra(ARR,args[1]),retired(DICT,args[2]),wanted(DICT,args[3]);
    int64_t n=0,m=0,k=0;
    length(people.ptr(),nullptr,&n,0);length(extra.ptr(),nullptr,&m,0);
    dict_size(wanted.ptr(),nullptr,&k,0);
    if(k<1 || k>10 || n<0 || n>100000 || m<1 || m>100000)return false;
    std::unique_ptr<Entry[]> entries(new(std::nothrow) Entry[n+m]);
    if(!entries)return false;
    Key id("id"),elo("elo"),no_account("faceit_no_account"),retired_day("retired_day"),owner("owner");
    int64_t used=0,found=0;
    int64_t targets[10];
    bool seen[10]{};
    for(int64_t i=0;i<k;++i){result[2*i]=-1;result[2*i+1]=0;}
    for(int64_t i=0;i<n+m;++i){
        auto v=i<n?at(people.ptr(),i):at(extra.ptr(),i-n);
        if(!v || type(v)!=DICT)return false;
        auto d=dict_ptr(const_cast<void*>(v));
        auto name=id.get(d);
        if(!name || type(name)!=STR)return false;
        if(i<n){
            if(retired_day.get(d) || has(retired.ptr(),const_cast<void*>(name)))continue;
            if(auto blocked=no_account.get(d)){
                if(type(blocked)!=GDEXTENSION_VARIANT_TYPE_BOOL)return false;
                GDExtensionBool yes=0;
                to_type(GDEXTENSION_VARIANT_TYPE_BOOL)(&yes,const_cast<void*>(blocked));
                if(yes)continue;
            }
        }else if(i<n+m-1){ // last extra row is the human
            auto key=owner.get(d);
            if(!key || type(key)!=STR)return false;
            if(has(retired.ptr(),const_cast<void*>(key)))continue;
        }
        double value;
        if(!get_number(elo.get(d),value) || !integer(value,-2147483648.,2147483647.))return false;
        if(has(wanted.ptr(),const_cast<void*>(name))){
            double slot;
            if(!get_number(dict_index(wanted.ptr(),name),slot) || !integer(slot,0,k-1) || seen[int(slot)])return false;
            seen[int(slot)]=true;
            result[2*found]=slot;
            targets[found++]=used;
        }
        entries[used++]={name,static_cast<int64_t>(value)};
    }
    for(int64_t i=0;i<found;++i){
        const auto target=entries[targets[i]];
        int64_t rank=1;
        for(int64_t j=0;j<used;++j){
            const auto other=entries[j];
            if(other.elo>target.elo)++rank;
            else if(other.elo==target.elo){
                GDExtensionBool before=0;
                less(str_ptr(const_cast<void*>(other.id)),str_ptr(const_cast<void*>(target.id)),&before);
                if(before)++rank;
            }
        }
        result[2*i+1]=double(rank);
    }
    count=k*2;
    return true;
}

void call(void*,GDExtensionClassInstancePtr,const Var* args,GDExtensionInt argc,
          GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    Value result(F64);
    double data[20];
    int64_t count=0;
    if(argc==4 && type(args[0])==ARR && type(args[1])==ARR && type(args[2])==DICT && type(args[3])==DICT
       && evaluate(args,data,count) && resize(result.ptr(),count)){
        if(auto dest=f_write(result.ptr(),0)){
            std::copy_n(data,count,dest);
            destroy(ret);from_type(F64)(ret,result.ptr());return;
        }
    }
    Value empty(F64);
    destroy(ret);from_type(F64)(ret,empty.ptr());
}
}
