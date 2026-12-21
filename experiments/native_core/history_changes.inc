// NRZ3: identify changed cells only. The existing writer emits original
// Variants (including 64-bit integers) and retains its exact wire format.
namespace history_changes {
using namespace faceit_ranks;
GDExtensionInterfaceVariantEvaluate evaluate_op;
GDExtensionPtrBuiltInMethod readonly,typed_key;

// Mirror ProfileHistorySnapshot._copy_rows' immutable-row predicate.
// No writes or retained references. Any unfamiliar shape uses the script.
bool frozen_rows(Var input){
    Value rows(ARR,input);
    int64_t n=0;
    length(rows.ptr(),nullptr,&n,0);
    for(int64_t i=0;i<n;++i){
        auto v=at(rows.ptr(),i);
        if(!v || type(v)!=DICT)return false;
        auto d=dict_ptr(const_cast<void*>(v));
        GDExtensionBool sealed=0;
        readonly(d,nullptr,&sealed,0);
        if(!sealed)return false;
        int64_t key=0;
        typed_key(d,nullptr,&key,0);
        if(key!=STR)return false;
    }
    return true;
}
void check_frozen(void*,GDExtensionClassInstancePtr,const Var*args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;
    GDExtensionBool ok=argc==1 && type(args[0])==ARR && frozen_rows(args[0]);
    destroy(ret);
    from_type(GDEXTENSION_VARIANT_TYPE_BOOL)(ret,&ok);
}

bool scan(const Var* args, Value& output) {
    Value rows(ARR,args[0]), keys(ARR,args[1]);
    int64_t n=0,m=0;
    length(rows.ptr(),nullptr,&n,0);
    length(keys.ptr(),nullptr,&m,0);
    if(n<6 || n>16384 || m<1 || m>32 || n*m>262144)return false;
    Var fields[32]{},last[32]{};
    for(int j=0;j<m;++j){
        fields[j]=at(keys.ptr(),j);
        if(!fields[j] || type(fields[j])!=STR)return false;
    }
    // Reserve room for every possible change. Return flat row-major
    // positions, strictly increasing. Empty signals fallback.
    if(!resize(output.ptr(),n*m+1))return false;
    double* out=f_write(output.ptr(),0);
    if(!out)return false;
    int64_t used=1;
    out[0]=n;
    for(int64_t i=0;i<n;++i){
        auto v=at(rows.ptr(),i);
        if(!v || type(v)!=DICT)return false;
        auto d=dict_ptr(const_cast<void*>(v));
        int64_t count=0;
        dict_size(d,nullptr,&count,0);
        if(count!=m)return false;
        for(int j=0;j<m;++j){
            auto key=const_cast<void*>(fields[j]);
            if(!has(d,key))return false;
            auto cell=dict_index(d,key);
            if(!cell)return false;
            auto kind=type(cell);
            if(kind!=INT && kind!=FLOAT && kind!=DICT)return false;
            bool same=false;
            if(i && type(last[j])==kind){
                Storage comparison;
                GDExtensionBool valid=0,eq=0;
                evaluate_op(GDEXTENSION_VARIANT_OP_EQUAL,cell,last[j],comparison.ptr(),&valid);
                if(valid && type(comparison.ptr())==GDEXTENSION_VARIANT_TYPE_BOOL)
                    to_type(GDEXTENSION_VARIANT_TYPE_BOOL)(&eq,comparison.ptr());
                destroy(comparison.ptr());
                if(!valid)return false;
                same=eq!=0;
            }
            if(!same){
                last[j]=cell;
                if(i)out[used++]=i*m+j;
            }
        }
    }
    return resize(output.ptr(),used);
}
void call(void*,GDExtensionClassInstancePtr,const Var*args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;
    Value result(F64),empty(F64);
    bool ok=argc==2 && type(args[0])==ARR && type(args[1])==ARR && scan(args,result);
    destroy(ret);
    from_type(F64)(ret,ok?result.ptr():empty.ptr());
}
}
