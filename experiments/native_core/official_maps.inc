// Fast proof for ordinary, chronological official map batches. It reads through
// Godot 4.8's public const collection API; no engine object or pointer outlives
// the call. A false result means "use the complete GDScript validator", not
// "discard this map". In particular odd/legacy IDs and reordered serials never
// acquire or lose eligibility here.
namespace official_maps {
constexpr auto ARR=GDEXTENSION_VARIANT_TYPE_ARRAY;
constexpr auto BOOL_T=GDEXTENSION_VARIANT_TYPE_BOOL;
using Var=GDExtensionConstVariantPtr;
GDExtensionVariantGetInternalPtrFunc as_array,as_dict,as_str,as_int,as_float;
GDExtensionInterfaceArrayOperatorIndexConst item;
GDExtensionInterfaceStringOperatorIndexConst chars;
GDExtensionInterfaceVariantHashCompare same;
GDExtensionPtrBuiltInMethod array_size,str_length;

bool setup(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtins) {
    auto getter=proc<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
    item=proc<GDExtensionInterfaceArrayOperatorIndexConst>("array_operator_index_const");
    chars=proc<GDExtensionInterfaceStringOperatorIndexConst>("string_operator_index_const");
    same=proc<GDExtensionInterfaceVariantHashCompare>("variant_hash_compare");
    if (!getter || !item || !chars || !same) return false;
    as_array=getter(ARR); as_dict=getter(DICT); as_str=getter(STR);
    as_int=getter(INT); as_float=getter(FLOAT);
    Name nsize("size"),nlen("length");
    array_size=builtins(ARR,nsize.ptr(),3173160232);
    str_length=builtins(STR,nlen.ptr(),3173160232);
    return as_array && as_dict && as_str && as_int && as_float && array_size && str_length;
}
// The getters take a mutable pointer in the engine ABI. The pointed-to
// value is read-only throughout; conformance of the tag is checked first.
const void *internal(Var v,GDExtensionVariantGetInternalPtrFunc f) {
    return f(const_cast<void*>(v));
}
int64_t len(const void *p,GDExtensionPtrBuiltInMethod get) {
    int64_t n=0; get(const_cast<void*>(p),nullptr,&n,0); return n;
}
int64_t integral(Var v) { return *static_cast<const int64_t*>(internal(v,as_int)); }
double number(Var v) { return *static_cast<const double*>(internal(v,as_float)); }
bool read_int(Var v,int64_t &out) {
    if (!v) return false;
    const auto t=type(v);
    if (t==INT) {out=integral(v);return true;}
    if (t!=FLOAT) return false;
    const double n=number(v);
    // Allow ordinary JSON integers. Out-of-exact-range floats are left to
    // Godot, avoiding implementation-defined casts at the edge of int64.
    if (!std::isfinite(n) || std::abs(n)>9007199254740991.0 || n!=std::floor(n)) return false;
    out=static_cast<int64_t>(n);return true;
}
bool counter(Var v,bool fractional) {
    const auto t=type(v);
    if (t==INT) return integral(v)>=0;
    if (t!=FLOAT) return false;
    const double n=number(v);
    return n>=0.0 && std::isfinite(n) && (fractional || n==std::floor(n));
}
enum Field { ID,DAY,SA,SB,ROUNDS,HOME,AWAY,TIER,EVENT,MAP,ROWS,FIELDS };
struct Keys {
    std::array<Storage,FIELDS> values;
    Keys() {
        const char* const names[]={"id","day","score_a","score_b","rounds","a","b","tier","event","map","rows"};
        for (size_t i=0;i<values.size();++i) {
            Storage text;str_new(text.ptr(),names[i]);
            from_type(STR)(values[i].ptr(),text.ptr());dtor(STR)(text.ptr());
        }
    }
    ~Keys() { for (auto &v:values) destroy(v.ptr()); }
    Var field(const void *dict,Field k) {
        auto key=values[k].ptr();
        if (!has(const_cast<void*>(dict),key)) return nullptr;
        return dict_index(dict,key);
    }
};
// Deliberately only accept simple printable, non-space ASCII IDs here.
// All other names (Unicode, spaces and imported IDs included) take the
// existing identity predicate, with exactly its existing semantics.
bool person(Var v,std::u32string_view &id) {
    if (type(v)!=STR) return false;
    const auto str=internal(v,as_str);
    const auto n=len(str,str_length);
    if (n<1 || n>128) return false;
    auto p=chars(str,0); if (!p) return false;
    id=std::u32string_view(p,static_cast<size_t>(n));
    for (auto ch:id) if (ch<33 || ch>126) return false;
    for (std::u32string_view reserved:{U"npc_alt_",U"alt_",U"faceit_",U"you:"})
        if (id.substr(0,reserved.size())==reserved) return false;
    return true;
}
bool verify(Var input,int64_t today) {
    const auto maps=internal(input,as_array);
    const auto count=len(maps,array_size);
    // No variable-size lookup table is needed for the strictly increasing
    // serials produced by ProStats.record. A disorder is not proof of fraud.
    if (count<=0 || count>6000) return false;
    Keys keys; int64_t previous=0;
    for (int64_t i=0;i<count;++i) {
        const auto m=item(maps,i);if (type(m)!=DICT) return false;
        const auto d=internal(m,as_dict);
        int64_t serial=0,day=0,a=0,b=0,rounds=0;
        if (!read_int(keys.field(d,ID),serial) || serial<=previous ||
            !read_int(keys.field(d,DAY),day) || day<1 || day>today ||
            !read_int(keys.field(d,SA),a) || !read_int(keys.field(d,SB),b) ||
            !read_int(keys.field(d,ROUNDS),rounds) || a<0 || b<0 || a==b ||
            a>std::numeric_limits<int64_t>::max()-b || a+b!=rounds) return false;
        previous=serial;
        auto home=keys.field(d,HOME),away=keys.field(d,AWAY);
        if (!home || type(home)!=STR || !away || type(away)!=STR ||
            !len(internal(home,as_str),str_length) || !len(internal(away,as_str),str_length) ||
            same(home,away)) return false;
        for (auto key:{TIER,EVENT,MAP}) {
            auto text=keys.field(d,key); if (!text || type(text)!=STR) return false;
        }
        auto rv=keys.field(d,ROWS);if (!rv || type(rv)!=ARR) return false;
        const auto rows=internal(rv,as_array); if (len(rows,array_size)!=10) return false;
        std::array<std::u32string_view,10> seen;
        int home_count=0;
        for (int j=0;j<10;++j) {
            auto r=item(rows,j); if (type(r)!=ARR) return false;
            const auto row=internal(r,as_array); if (len(row,array_size)<11) return false;
            if (type(item(row,1))!=STR || type(item(row,10))!=STR || !person(item(row,0),seen[j])) return false;
            for (int k=0;k<j;++k) if (seen[j]==seen[k]) return false;
            int64_t side=-1;
            if (!read_int(item(row,2),side) || (side!=0 && side!=1) || !counter(item(row,9),true)) return false;
            for (int k=3;k<9;++k) if (!counter(item(row,k),false)) return false;
            home_count+=side==0;
        }
        if (home_count!=5) return false;
    }
    return true;
}
void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*args,
          GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error) {
    error->error=GDEXTENSION_CALL_OK;
    GDExtensionBool ok=argc==2 && type(args[0])==ARR && type(args[1])==INT &&
        verify(args[0],integral(args[1]));
    destroy(ret);from_type(BOOL_T)(ret,&ok);
}
} // namespace official_maps
