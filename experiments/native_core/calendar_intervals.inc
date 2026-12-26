// Calendar interval ABI v1. The input is the game's live Array, not a marshalled
// copy or a cached availability answer. Read its immutable span only during this
// call. No references are retained across callbacks and no game state is written.
namespace nr_calendar {
constexpr auto ARR=GDEXTENSION_VARIANT_TYPE_ARRAY;
constexpr int64_t REJECT=-INT64_C(9223372036854775807);
constexpr int64_t BLOCKED=REJECT+1, NONE=INT64_C(-2147483648);
constexpr int64_t BOUND=INT64_C(1)<<48;
GDExtensionInterfaceArrayOperatorIndexConst array_at;
GDExtensionInterfaceVariantGet get_field;
GDExtensionInterfaceVariantHashCompare equal;
GDExtensionVariantGetInternalPtrFunc array_ptr,integer_ptr,float_ptr;
GDExtensionPtrBuiltInMethod array_size;
Storage keys[4];
int key_count=0;

bool init(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin) {
    array_at=proc<GDExtensionInterfaceArrayOperatorIndexConst>("array_operator_index_const");
    get_field=proc<GDExtensionInterfaceVariantGet>("variant_get");
    equal=proc<GDExtensionInterfaceVariantHashCompare>("variant_hash_compare");
    auto internal=proc<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
    Name size_name("size");array_size=builtin(ARR,size_name.ptr(),3173160232);
    if(!internal||!array_at||!get_field||!equal||!array_size)return false;
    array_ptr=internal(ARR);integer_ptr=internal(INT);float_ptr=internal(FLOAT);
    if(!array_ptr||!integer_ptr||!float_ptr)return false;
    const char* names[]={"start","end","kind","SLEEPING"};
    for(auto key:names){Storage s;str_new(s.ptr(),key);from_type(STR)(keys[key_count++].ptr(),s.ptr());dtor(STR)(s.ptr());}
    return true;
}
void close(){while(key_count)destroy(keys[--key_count].ptr());}

bool bounded(int64_t x){return x>=-BOUND&&x<=BOUND;}
bool timestamp(GDExtensionConstVariantPtr row,int key,int64_t& value){
    Storage v;GDExtensionBool found=false;get_field(row,keys[key].ptr(),v.ptr(),&found);
    bool ok=true;
    if(!found)value=NONE;
    else if(type(v.ptr())==INT){value=*static_cast<int64_t*>(integer_ptr(v.ptr()));ok=bounded(value);}
    else if(type(v.ptr())==FLOAT){
        const double x=*static_cast<double*>(float_ptr(v.ptr()));
        ok=std::isfinite(x)&&x>=-double(BOUND)&&x<=double(BOUND);
        if(ok)value=static_cast<int64_t>(x); // int(JSON float) truncates toward zero.
    } else ok=false; // including string timestamps, defer to GDScript conversions.
    destroy(v.ptr());return ok;
}
int sleeping(GDExtensionConstVariantPtr row){
    Storage v;GDExtensionBool found=false;get_field(row,keys[2].ptr(),v.ptr(),&found);
    const int result=!found?0:type(v.ptr())!=STR?-1:int(equal(v.ptr(),keys[3].ptr()));
    destroy(v.ptr());return result;
}
enum Query { OCCUPIED, LATEST, NEXT, MEAL };
struct Span {int64_t start,end;};
int64_t query(void* rows,int64_t n,int64_t op,int64_t at,int64_t arg,int64_t limit,
              int64_t* last_end=nullptr){
    if(n<0||n>4096||op<OCCUPIED||op>MEAL||!bounded(at)||!bounded(arg)||!bounded(limit))return REJECT;
    if(op==MEAL&&(arg<=0||arg>1440||at>limit||n>64))return REJECT;
    if(op==NEXT&&(arg<0||arg>1440))return REJECT;
    int64_t result=op==LATEST?NONE:arg;
    std::array<Span,64> spans;
    int used=0;bool sorted=true;
    for(int64_t i=0;i<n;++i){
        auto row=array_at(rows,i);
        if(type(row)!=DICT)continue;
        int64_t start=0,end=0;
        if(op==OCCUPIED){
            if(!timestamp(row,0,start))return REJECT;
            if(start>at)continue;
            if(!timestamp(row,1,end))return REJECT;
            if(at<end)return i; // first in source order; never sort occupied intervals.
            if(last_end)*last_end=std::max(*last_end,end);
        }else if(op==LATEST){
            if(!timestamp(row,1,end))return REJECT;
            result=std::max(result,end);
        }else if(op==NEXT){
            if(!timestamp(row,0,start))return REJECT;
            if(start>at)result=std::min(result,start-at);
        }else{
            int asleep=sleeping(row);if(asleep<0)return REJECT;if(asleep)continue;
            if(!timestamp(row,0,start)||!timestamp(row,1,end))return REJECT;
            if(end<=at||start>=limit+arg)continue;
            if(used&&spans[used-1].start>start)sorted=false;
            spans[used++]={start,end};
        }
    }
    if(op==OCCUPIED)return -1;
    if(op!=MEAL)return result;
    // The old fixed-point pass advances to the largest right endpoint of
    // currently overlapping rows. Sorted left endpoints yield that same least
    // fixed point in one sweep. Earlier rows can never block a second time.
    if(!sorted)std::sort(spans.begin(),spans.begin()+used,[](Span a,Span b){return a.start<b.start;});
    for(int i=0;i<used;++i){
        if(spans[i].start>=at+arg)break;
        at=std::max(at,spans[i].end);
        if(at>limit)return BLOCKED;
    }
    return at;
}
void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr* args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;int64_t result=REJECT;
    if(argc==5&&type(args[0])==ARR&&type(args[1])==INT&&type(args[2])==INT&&type(args[3])==INT&&type(args[4])==INT&&key_count==4){
        void* rows=array_ptr(const_cast<void*>(args[0]));int64_t n=0;array_size(rows,nullptr,&n,0);
        auto arg=[&](int i){return *static_cast<int64_t*>(integer_ptr(const_cast<void*>(args[i])));};
        result=query(rows,n,arg(1),arg(2),arg(3),arg(4));
    }
    destroy(ret);from_type(INT)(ret,&result);
}
// A false answer is not a booking: it means the DM caller must run both
// original meal shifts and the ordinary first-row occupancy lookup. The only
// new proof is a negative one. Nothing borrowed below survives this call.
GDExtensionVariantGetInternalPtrFunc dm_dict_ptr,dm_string_ptr;
GDExtensionInterfaceStringOperatorIndexConst dm_chars;
GDExtensionPtrBuiltInMethod dm_string_length;
bool init_dm(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin){
    auto internal=proc<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
    dm_dict_ptr=internal(DICT);dm_string_ptr=internal(STR);
    dm_chars=proc<GDExtensionInterfaceStringOperatorIndexConst>("string_operator_index_const");
    Name length("length");dm_string_length=builtin(STR,length.ptr(),3173160232);
    return dm_dict_ptr&&dm_string_ptr&&dm_chars&&dm_string_length;
}
bool dm_clock(GDExtensionConstVariantPtr v,int64_t& out){
    if(!v)return false;
    if(type(v)==INT){
        out=*static_cast<int64_t*>(integer_ptr(const_cast<void*>(v)));
        return out>=0&&out<=BOUND;
    }
    if(type(v)!=FLOAT)return false;
    const auto x=*static_cast<double*>(float_ptr(const_cast<void*>(v)));
    if(!std::isfinite(x)||x<0||x>double(BOUND)||std::trunc(x)!=x)return false;
    out=static_cast<int64_t>(x);return true; // integral JSON minute only
}
bool dm_kind(GDExtensionConstVariantPtr v){
    if(!v||type(v)!=STR)return false;
    auto s=dm_string_ptr(const_cast<void*>(v));int64_t n=0;
    dm_string_length(s,nullptr,&n,0);
    if(n<8||n>14)return false;
    const auto* chars=dm_chars(s,0);if(!chars)return false;
    const std::u32string_view k(chars,static_cast<size_t>(n));
    return k==U"IN MATCH"||k==U"SLEEPING"||k==U"TRAINING"||k==U"DEATHMATCH"||
           k==U"AIM DUEL"||k==U"TEAM PRACTICE"||k==U"TEAM MATCH DAY"||k==U"IN TOURNAMENT";
}
bool dm_settled(GDExtensionConstVariantPtr input,int64_t cutoff){
    if(cutoff<0||cutoff>BOUND)return false;
    void* rows=array_ptr(const_cast<void*>(input));int64_t n=0;
    array_size(rows,nullptr,&n,0);
    if(n<3||n>64)return false;
    for(int64_t i=0;i<n;++i){
        auto row=array_at(rows,i);if(!row||type(row)!=DICT)return false;
        auto d=dm_dict_ptr(const_cast<void*>(row));
        auto field=[&](int k)->GDExtensionConstVariantPtr{
            return has(d,keys[k].ptr())?dict_index(d,keys[k].ptr()):nullptr;
        };
        int64_t start=0,end=0;
        if(!dm_clock(field(1),end)||end>cutoff||!dm_clock(field(0),start)||
           end<=start||start/1440!=(end-1)/1440||!dm_kind(field(2)))return false;
    }
    return true;
}
void dm_call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr* args,GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    GDExtensionBool clear=argc==2&&type(args[0])==ARR&&type(args[1])==INT&&
        dm_settled(args[0],*static_cast<int64_t*>(integer_ptr(const_cast<void*>(args[1]))));
    destroy(ret);from_type(GDEXTENSION_VARIANT_TYPE_BOOL)(ret,&clear);
}
} // namespace nr_calendar
