// Private NRZ3 scratch only. Never edit the source or return a partial
// projection. The portable readers own repairs and legacy balance rules.
namespace career_tables {
using archive_cold_v1::put_at;
using archive_cold_v1::store_type;
using career_json::ARRAY;
using career_json::append;
using career_json::array_size;
using career_json::dict_size;
GDExtensionInterfaceArrayOperatorIndexConst at;
GDExtensionPtrBuiltInMethod keys,length;
GDExtensionPtrOperatorEvaluator less,equal;
GDExtensionPtrUtilityFunction snap;

int64_t count(void *p,GDExtensionPtrBuiltInMethod method){
    int64_t n=0;method(p,nullptr,&n,0);return n;
}
void push(void *a,const void *v){
    GDExtensionConstTypePtr args[]={v};append(a,args,nullptr,1);
}
// All numbers in a fresh JSON parse are doubles. Restrict the shortcut
// to exact counters so no C++ cast can change or overflow a game value.
bool record(void *v,void *left,void *right){
    if(count(v,array_size)!=7)return false;
    double x[7];
    for(int i=0;i<7;++i){
        auto cell=at(v,i);
        if(!cell||type(cell)!=FLOAT||!get_number(cell,x[i]))return false;
        if(i<6&&!integer(x[i],0,9007199254740991.0))return false;
    }
    if(x[0]<1||x[0]>1000000||x[1]>x[0]||x[2]>x[4]||x[6]<0||x[6]>100)return false;
    const double step=0.1;
    double score;
    GDExtensionConstTypePtr args[]={&x[6],&step};
    snap(&score,args,2);
    Value a(ARRAY),b(ARRAY);
    career_json::Temp value;
    for(int i=0;i<7;++i){
        if(i<6){
            int64_t n=static_cast<int64_t>(x[i]);
            store_type(value.ptr(),INT,&n);
        }else store_type(value.ptr(),FLOAT,&score);
        push(a.ptr(),value.ptr());
        push(b.ptr(),value.ptr());
    }
    if(count(a.ptr(),array_size)!=7||count(b.ptr(),array_size)!=7)return false;
    store_type(left,ARRAY,a.ptr());
    store_type(right,ARRAY,b.ptr());
    return true;
}
bool add_pair(void *dst,void *a,void *b,void *row){
    // Insert endpoints in exactly TeamChemistry._store order. Re-fetch the
    // first slot after insertion, since a dictionary may grow on either put.
    for(void *id:{a,b})if(!has(dst,id)){
        Value links(DICT);
        store_type(put_at(dst,id),DICT,links.ptr());
    }
    Value l(DICT,dict_index(dst,a)),r(DICT,dict_index(dst,b));
    return record(row,put_at(l.ptr(),b),put_at(r.ptr(),a));
}
bool project(void *src,void *dst){
    Value owners(ARRAY);
    keys(src,nullptr,owners.ptr(),0);
    const auto n=count(owners.ptr(),array_size);
    if(n!=count(src,dict_size))return false;
    int64_t directed=0,pairs=0;
    for(int64_t i=0;i<n;++i){
        auto a=at(owners.ptr(),i);
        if(!a||type(a)!=STR)return false;
        Value name(STR,a);
        if(!count(name.ptr(),length))return false;
        auto raw=dict_index(src,a);
        if(!raw||type(raw)!=DICT)return false;
        Value links(DICT,raw),peers(ARRAY);
        keys(links.ptr(),nullptr,peers.ptr(),0);
        const auto m=count(peers.ptr(),array_size);
        if(m!=count(links.ptr(),dict_size))return false;
        directed+=m;
        for(int64_t j=0;j<m;++j){
            auto b=at(peers.ptr(),j);
            if(!b||type(b)!=STR)return false;
            Value peer(STR,b);
            GDExtensionBool first=0;
            less(name.ptr(),peer.ptr(),&first);
            if(!first)continue;
            if(!has(src,b))return false;
            auto back=dict_index(src,b);
            if(!back||type(back)!=DICT)return false;
            Value reverse(DICT,back);
            if(!has(reverse.ptr(),a))return false;
            auto v=dict_index(links.ptr(),b),w=dict_index(reverse.ptr(),a);
            if(!v||!w||type(v)!=ARRAY||type(w)!=ARRAY)return false;
            Value row(ARRAY,v),other(ARRAY,w);
            if(!add_pair(dst,a,b,row.ptr()))return false;
            GDExtensionBool match=0;
            equal(row.ptr(),other.ptr(),&match);
            if(!match)return false;
            ++pairs;
        }
    }
    // Every accepted pair consumed two distinct edges. A self-loop or
    // orphan in the skipped direction must still trigger portable repair.
    return pairs*2==directed;
}
void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr *args,
          GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError *error){
    error->error=GDEXTENSION_CALL_OK;
    if(argc==1&&type(args[0])==DICT){
        Value src(DICT,args[0]),out(DICT);
        if(project(src.ptr(),out.ptr())){store_type(ret,DICT,out.ptr());return;}
    }
    Value empty(DICT);store_type(ret,DICT,empty.ptr());
}
void register_method(GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg,
                     GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin,Name &empty,Storage &hint){
    at=proc<GDExtensionInterfaceArrayOperatorIndexConst>("array_operator_index_const");
    auto op=proc<GDExtensionInterfaceVariantGetPtrOperatorEvaluator>("variant_get_ptr_operator_evaluator");
    auto utility=proc<GDExtensionInterfaceVariantGetPtrUtilityFunction>("variant_get_ptr_utility_function");
    if(!op||!utility||!at||!append||!array_size||!dict_size||!put_at||!career_json::nil)return;
    Name k("keys"),len("length"),snapped("snappedf");
    keys=builtin(DICT,k.ptr(),4144163970);
    length=builtin(STR,len.ptr(),3173160232);
    less=op(GDEXTENSION_VARIANT_OP_LESS,STR,STR);
    equal=op(GDEXTENSION_VARIANT_OP_EQUAL,ARRAY,ARRAY);
    snap=utility(snapped.ptr(),92296394);
    if(!keys||!length||!less||!equal||!snap)return;
    Name method("career_chemistry_v1"),out("result"),arg("graph");
    GDExtensionPropertyInfo result{DICT,out.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionPropertyInfo info{DICT,arg.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionClassMethodArgumentMetadata meta=GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    GDExtensionClassMethodInfo mi{};mi.name=method.ptr();mi.call_func=call;
    mi.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;
    mi.has_return_value=true;mi.return_value_info=&result;mi.argument_count=1;mi.arguments_info=&info;
    mi.arguments_metadata=&meta;reg(library,class_name.ptr(),&mi);
}
} // namespace career_tables
