// Read-only, synchronous receipt for one existing mature Cybershoke scope frontier.
// Return [omitted score floor, index...], at most 21 indices, or [] to decline.
// keys/rows are index-aligned snapshots of the same Godot Dictionary in insertion
// order. No native state survives the call; script alone chooses/erases records.
namespace nr_dm_frontier {
constexpr auto ARR=GDEXTENSION_VARIANT_TYPE_ARRAY;
constexpr int BITS=21, MASK=(1<<BITS)-1, KEEP=21;
constexpr int64_t ABOVE=INT64_C(1)<<(2*BITS);
constexpr int64_t MAX_SCOPES=8001; // exactly one normal overflow; larger old books use the original path
GDExtensionInterfaceArrayOperatorIndexConst array_at;
GDExtensionInterfaceVariantGetKeyed get_key;
GDExtensionPtrBuiltInMethod arr_size;
GDExtensionPtrOperatorEvaluator str_equal;
GDExtensionVariantGetInternalPtrFunc raw_string, raw_int, raw_float;
struct Field {
    Storage key;
    explicit Field(const char *text){Storage s;str_new(s.ptr(),text);from_type(STR)(key.ptr(),s.ptr());dtor(STR)(s.ptr());}
    ~Field(){destroy(key.ptr());}
};
struct Read {
    Storage out;
    GDExtensionBool valid=0;
    Read(GDExtensionConstVariantPtr row,Field &field){get_key(row,field.key.ptr(),out.ptr(),&valid);}
    ~Read(){destroy(out.ptr());}
};
bool score(Read &v,int64_t &result){
    // GDScript defaults an absent numeric field to 0; a present nil is not a number.
    if(!v.valid){result=0;return true;}
    const auto kind=type(v.out.ptr());
    if(kind==INT){result=*static_cast<const int64_t*>(raw_int(v.out.ptr()));return result>=0&&result<=MASK;}
    if(kind!=FLOAT)return false;
    const auto d=*static_cast<const double*>(raw_float(v.out.ptr()));
    if(!std::isfinite(d)||d<0.0||d>MASK)return false;
    result=static_cast<int64_t>(d);return true;
}
bool equal(void *a,void *b){GDExtensionBool result=0;str_equal(a,b,&result);return result!=0;}
void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr *args,
          GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError *error){
    error->error=GDEXTENSION_CALL_OK;Value out(F64);
    auto finish=[&](){destroy(ret);from_type(F64)(ret,out.ptr());};
    if(argc!=2||!args||type(args[0])!=ARR||type(args[1])!=ARR){finish();return;}
    Value keys(ARR,args[0]),rows(ARR,args[1]);
    int64_t n=0,m=0;
    arr_size(keys.ptr(),nullptr,&n,0);arr_size(rows.ptr(),nullptr,&m,0);
    if(n!=m||n<1||n>MAX_SCOPES){finish();return;}
    Field kills("k"),deaths("d"),owner("id"),you("you"),empty("");
    auto *you_str=raw_string(you.key.ptr()), *empty_str=raw_string(empty.key.ptr());
    // Include the first omitted score so equality never guesses Godot's unstable tie order.
    // The rank/ordinal fits in 63 bits. A max heap retains only the least KEEP+1
    // values; duplicate scores retain the same ordinals as the existing full packed sort.
    std::array<uint64_t,KEEP+1> low{};size_t used=0;
    for(int64_t i=0;i<n;++i){
        auto key=array_at(keys.ptr(),i),row=array_at(rows.ptr(),i);
        if(!key||!row||type(key)!=STR||equal(raw_string(key),empty_str)||type(row)!=DICT){finish();return;}
        Read k(row,kills),d(row,deaths);
        int64_t km=0,dm=0;
        if(!score(k,km)||!score(d,dm)){finish();return;}
        const uint64_t rank=(uint64_t(km)<<(2*BITS))|(uint64_t(MASK-dm)<<BITS)|uint64_t(i);
        // Validate legacy types even for rows outside the frontier. E.g. str()
        // on a non-string owner remains entirely on its original script path.
        Read id(row,owner);
        if(id.valid){
            if(type(id.out.ptr())!=STR){finish();return;}
            if(used==low.size()&&rank>=low[0])continue;
            if(equal(raw_string(id.out.ptr()),you_str))continue;
        }else if(used==low.size()&&rank>=low[0])continue;
        if(used==low.size()){std::pop_heap(low.begin(),low.end());--used;}
        low[used++]=rank;
        std::push_heap(low.begin(),low.begin()+used);
    }
    std::sort_heap(low.begin(),low.begin()+used);
    auto keep=std::min<size_t>(KEEP,used);
    if(!resize(out.ptr(),int64_t(keep+1))){Value none(F64);destroy(ret);from_type(F64)(ret,none.ptr());return;}
    double *dest=f_write(out.ptr(),0);
    if(!dest){Value none(F64);destroy(ret);from_type(F64)(ret,none.ptr());return;}
    // Only the 42-bit score and 21-bit indices cross the Float64 wire, separately, exactly.
    dest[0]=double(used>KEEP?int64_t(low[KEEP]>>BITS):ABOVE);
    for(size_t j=0;j<keep;++j)dest[1+j]=double(low[j]&MASK);
    finish();
}
void register_frontier(GDExtensionInterfaceClassdbRegisterExtensionClassMethod registration,void *hint){
    auto builtin=proc<GDExtensionInterfaceVariantGetPtrBuiltinMethod>("variant_get_ptr_builtin_method");
    auto getter=proc<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
    auto eval=proc<GDExtensionInterfaceVariantGetPtrOperatorEvaluator>("variant_get_ptr_operator_evaluator");
    array_at=proc<GDExtensionInterfaceArrayOperatorIndexConst>("array_operator_index_const");
    get_key=proc<GDExtensionInterfaceVariantGetKeyed>("variant_get_keyed");
    if(!builtin||!getter||!eval||!array_at||!get_key)return;
    Name sz("size");
    arr_size=builtin(ARR,sz.ptr(),3173160232);
    str_equal=eval(GDEXTENSION_VARIANT_OP_EQUAL,STR,STR);
    raw_string=getter(STR);raw_int=getter(INT);raw_float=getter(FLOAT);
    if(!arr_size||!str_equal||!raw_string||!raw_int||!raw_float)return;
    Name method("dm_scope_frontier_v1"),empty(""),result("frontier"),keys("keys"),rows("rows");
    auto prop=[&](V t,Name&n){return GDExtensionPropertyInfo{t,n.ptr(),empty.ptr(),0,hint,6};};
    GDExtensionPropertyInfo ret=prop(F64,result),in[]={prop(ARR,keys),prop(ARR,rows)};
    GDExtensionClassMethodArgumentMetadata meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
    GDExtensionClassMethodInfo mi{};mi.name=method.ptr();mi.call_func=call;
    mi.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;mi.has_return_value=true;
    mi.return_value_info=&ret;mi.argument_count=2;mi.arguments_info=in;mi.arguments_metadata=meta;
    registration(library,class_name.ptr(),&mi);
}
}
