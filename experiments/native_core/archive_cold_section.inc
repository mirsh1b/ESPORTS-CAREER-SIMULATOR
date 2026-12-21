// Decode only the canonical, unescaped ASCII cold section. Other shapes decline
// without publishing anything. The surrounding container, original file digests,
// durable index and general-purpose Godot JSON parser remain the authority.
namespace archive_cold_v1 {
constexpr auto BYTES=GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY;
GDExtensionInterfacePackedByteArrayOperatorIndexConst data_at;
GDExtensionInterfaceDictionaryOperatorIndex put_at;
GDExtensionInterfaceStringNewWithLatin1CharsAndLen latin1;
GDExtensionInterfaceVariantNewCopy copy_variant;
GDExtensionPtrBuiltInMethod bytes_size,bytes_resize;
GDExtensionInterfacePackedByteArrayOperatorIndex bytes_write;
constexpr int64_t section_floor=32ll*1024*1024,body_floor=16ll*1024*1024;
constexpr size_t max_page_raw=8u*1024*1024,max_pages=262144;
// Cheap upper-bound hint only; no text outside the parsed cold page tree is
// ever trusted or replaced. Ignore most large sections with little packed data
// without constructing a speculative second archive/index.
bool possible_body_budget(std::string_view input){
    size_t pos=0,total=0;
    while((pos=input.find("\"zstd\"",pos))!=input.npos){
        pos+=6;
        auto skip=[&]{while(pos<input.size()&&(input[pos]==' '||input[pos]=='\n'||input[pos]=='\r'||input[pos]=='\t'))++pos;};
        skip();if(pos==input.size()||input[pos]!=':')continue;
        ++pos;skip();if(pos==input.size()||input[pos]!='"')continue;
        auto stop=input.find('"',++pos);if(stop==input.npos)return false;
        total+=stop-pos;if(total>=static_cast<size_t>(body_floor))return true;
        // Never skip candidate names inside unfamiliar ordinary strings.
    }
    return false;
}
int digit64(unsigned char c){
    if(c>='A'&&c<='Z')return c-'A';
    if(c>='a'&&c<='z')return c-'a'+26;
    if(c>='0'&&c<='9')return c-'0'+52;
    return c=='+'?62:(c=='/'?63:-1);
}
bool normal_digest(std::string_view v){
    if(v.size()!=64)return false;
    for(char c:v)if(!(c>='0'&&c<='9')&&!(c>='a'&&c<='f'))return false;
    return true;
}
bool packed_literal(std::string_view v){
    const size_t n=v.size();
    if(n<8||n>max_page_raw*2||n%4||v.substr(0,5)!="KLUv/"||digit64(v[5])>>4!=1)return false;
    const size_t padding=(v[n-1]=='=')+(v[n-2]=='=');
    for(size_t i=0;i<n-padding;++i)if(digit64(v[i])<0)return false;
    if(padding&&v[n-1]!='=')return false;
    // Unused bits must be zero, just as Marshalls.raw_to_base64 writes them.
    return padding==0||(padding==1?(digit64(v[n-2])&3)==0:(digit64(v[n-3])&15)==0);
}
bool store_body(void *slot,std::string_view source){
    Value b(BYTES);int64_t n=static_cast<int64_t>(source.size()),err=-1,size=-1;
    GDExtensionConstTypePtr a[]={&n};bytes_resize(b.ptr(),a,&err,1);
    bytes_size(b.ptr(),nullptr,&size,0);if(err!=0||size!=n)return false;
    auto *dest=bytes_write(b.ptr(),0);if(!dest)return false;
    std::copy(source.begin(),source.end(),dest);
    destroy(slot);from_type(BYTES)(slot,b.ptr());return true;
}

struct TextVariant {
    Storage raw;
    bool live=false;
    TextVariant()=default;
    TextVariant(const TextVariant&)=delete;
    ~TextVariant(){if(live)destroy(raw.ptr());}
    void set(std::string_view sv){
        if(live)destroy(raw.ptr());
        Storage s;
        latin1(s.ptr(),sv.data(),static_cast<int64_t>(sv.size()));
        from_type(STR)(raw.ptr(),s.ptr()); dtor(STR)(s.ptr()); live=true;
    }
    void *ptr(){return raw.ptr();}
};
void store_type(void *slot,V kind,void *v){destroy(slot);from_type(kind)(slot,v);}
void store_text(void *slot,std::string_view sv){
    Storage s; latin1(s.ptr(),sv.data(),static_cast<int64_t>(sv.size()));
    store_type(slot,STR,s.ptr()); dtor(STR)(s.ptr());
}
void named(void *d,std::string_view k,V kind,void *v){
    TextVariant name; name.set(k); store_type(put_at(d,name.ptr()),kind,v);
}

struct Parser {
    const char *begin,*p,*end;
    bool resident=false;int64_t eligible=0;size_t page_count=0;
    int64_t tail_begin=-1,tail_end=-1,prefix_begin=-1,prefix_end=-1;
    static bool space(char c){return c==' '||c=='\t'||c=='\n'||c=='\r';}
    void ws(){while(p!=end&&space(*p))++p;}
    bool token(char c){ws();if(p==end||*p!=c)return false;++p;return true;}
    bool text(std::string_view &v){
        if(!token('"'))return false;
        const char* stop=std::char_traits<char>::find(p,static_cast<size_t>(end-p),'"');
        if(!stop)return false;
        uint8_t bad=0;
        for(auto q=p;q!=stop;++q){
            const auto c=static_cast<uint8_t>(*q);
            bad|=static_cast<uint8_t>((c<32)|(c>=127)|(c=='\\'));
        }
        if(bad)return false; // Escapes, raw Unicode and noncanonical text → exact stock parser.
        v=std::string_view(p,static_cast<size_t>(stop-p));p=stop+1;return true;
    }
    bool exact_key(std::string_view want){std::string_view k;return text(k)&&k==want&&token(':');}
    // Godot JSON represents all numbers as float. Accept only mathematically
    // exact nonnegative <= INT32_MAX, optionally followed by literal ".0".
    // Fractions, exponents, signs, oversize and unfamiliar spellings use stock.
    bool number(void *slot,uint64_t *value=nullptr){
        ws(); if(p==end||*p<'0'||*p>'9')return false;
        const bool leading_zero=*p=='0'; const char* first=p;
        uint64_t n=0;
        do{
            n=n*10u+static_cast<unsigned>(*p++-'0');
            if(n>2147483647u)return false;
        }while(p!=end&&*p>='0'&&*p<='9');
        if(leading_zero&&p-first!=1)return false;
        if(p!=end&&*p=='.'){++p;if(p==end||*p++!='0')return false;}
        if(value)*value=n;
        double result=static_cast<double>(n);store_type(slot,FLOAT,&result);return true;
    }
    template<class Member> bool object(void *d,Member &&consume){
        if(!token('{'))return false;
        ws();if(p!=end&&*p=='}'){++p;return true;}
        for(;;){
            std::string_view k;
            if(!text(k)||!token(':'))return false;
            TextVariant key;key.set(k);
            if(has(d,key.ptr()))return false; // Preserve Godot's duplicate-key behavior by fallback.
            void* slot=put_at(d,key.ptr());
            if(!slot||!consume(k,slot))return false;
            ws(); if(p==end)return false;
            if(*p=='}'){++p;return true;}
            if(*p++!=',')return false;
        }
    }
    bool index(void *dest){
        Value d(DICT); std::string_view previous; TextVariant previous_value;
        if(!object(d.ptr(),[&](std::string_view,void*slot){
            std::string_view v; if(!text(v))return false;
            // Adjacent members usually reference the same page. Godot strings are
            // value/COW; reusing the immutable buffer never shares any mutable row.
            if(!previous_value.live||previous!=v){previous_value.set(v);previous=v;}
            destroy(slot);copy_variant(slot,previous_value.ptr());return true;
        }))return false;
        store_type(dest,DICT,d.ptr());return true;
    }
    bool page(void *dest){
        Value d(DICT); unsigned fields=0;uint64_t raw_size=0;
        if(!object(d.ptr(),[&](std::string_view k,void*slot){
            if(k=="bytes"){fields|=1;return number(slot,&raw_size);}
            if(k=="digest")fields|=2;
            else if(k=="zstd")fields|=4;
            else return false;
            std::string_view v;if(!text(v))return false;
            if(resident){
                if(k=="zstd"){
                    if(!packed_literal(v)||!store_body(slot,v))return false;
                    eligible+=static_cast<int64_t>(v.size());return true;
                }
                if(!normal_digest(v))return false;
            }
            // The original v2 parser preserves every supported ASCII String as before.
            store_text(slot,v);return true;
        })||fields!=7||(resident&&(raw_size==0||raw_size>max_page_raw)))return false;
        store_type(dest,DICT,d.ptr());return true;
    }
    bool pages(void *dest){
        Value d(DICT);
        if(!object(d.ptr(),[&](std::string_view id,void*slot){
            if(resident&&(id.empty()||++page_count>max_pages))return false;
            return page(slot);
        }))return false;
        store_type(dest,DICT,d.ptr());return true;
    }
    bool cold(void *d){
        unsigned fields=0;
        if(!object(d,[&](std::string_view k,void*slot){
            if(k=="index"){fields|=1;return index(slot);}
            if(k=="pages"){fields|=2;return pages(slot);}
            if(k=="version"){fields|=4;uint64_t version=0;return number(slot,&version)&&(!resident||version==1);}
            return false;
        }))return false;
        return fields==7;
    }
    // Find a top-level separator without interpreting any ordinary field.
    // Unknown JSON is still parsed by Godot from the original UTF-8 bytes.
    // The shallow cap avoids admitting nesting Godot would reject in the
    // original (two-level deeper) context. No copies and no unbounded stack.
    bool boundary(bool comma){
        char closes[32];int depth=0;bool quoted=false,escaped=false;
        for(;p!=end;++p){
            const char c=*p;
            if(quoted){
                if(escaped){escaped=false;continue;}
                if(c=='\\'){escaped=true;continue;}
                if(c=='"')quoted=false;
                continue;
            }
            if(c=='"'){quoted=true;continue;}
            if(depth==0&&comma&&c==',')return true;
            if(c=='{'||c=='['){
                if(depth==32)return false;
                closes[depth++]=(c=='{'?'}':']');
            }else if(c=='}'||c==']'){
                if(depth==0)return c=='}';
                if(c!=closes[--depth])return false;
            }
        }
        return false;
    }
    // Read a member name lexically. Ordinary escaped/Unicode names need not be
    // interpreted here. If one decodes to the cold key, the generic duplicate
    // check in the caller declines this entire candidate.
    bool member_name(std::string_view &name){
        if(!token('"'))return false;
        const char* first=p;
        while(p!=end){
            const char c=*p++;
            if(static_cast<uint8_t>(c)<32)return false;
            if(c=='"'){name=std::string_view(first,static_cast<size_t>(p-1-first));return true;}
            if(c=='\\'){if(p==end)return false;++p;}
        }
        return false;
    }
    bool tail(){
        ws();if(p==end)return false;
        if(*p==','){
            tail_begin=p-begin;++p;const char* start=p;
            if(!boundary(false)||p==start)return false;
            tail_end=p-begin+1; // [comma .. closing archive brace], both included
        }
        if(!token('}')||!token('}'))return false;
        ws();return p==end;
    }
    bool run(void *d){
        if(!token('{')||!exact_key("profile_match_archive")||!token('{'))return false;
        const char* open=p-1;
        const char* separator=open;
        for(;;){
            std::string_view name;
            if(!member_name(name)||!token(':'))return false;
            if(name=="cold_match_archive_v1"){
                if(separator!=open){
                    prefix_begin=open-begin;prefix_end=separator-begin+1;
                }
                return cold(d)&&tail();
            }
            if(!boundary(true)||*p!=',')return false;
            separator=p++;
        }
    }
};
template<bool Resident> void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*args,
          GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError*error){
    error->error=GDEXTENSION_CALL_OK;Value out(DICT);
    if(argc==1&&type(args[0])==BYTES){
        Value source(BYTES,args[0]);int64_t n=0;bytes_size(source.ptr(),nullptr,&n,0);
        const auto *raw=(n>0)?reinterpret_cast<const char*>(data_at(source.ptr(),0)):nullptr;
        if(raw&&(!Resident||(n>=section_floor&&possible_body_budget(std::string_view(raw,static_cast<size_t>(n)))))){
            Parser s{raw,raw,raw+n};s.resident=Resident;Value cold(DICT);
            if(s.run(cold.ptr())&&(!Resident||s.eligible>=body_floor)){
                if(Resident)named(out.ptr(),"resident_bytes",INT,&s.eligible);
                named(out.ptr(),"cold",DICT,cold.ptr());
                named(out.ptr(),"begin",INT,&s.tail_begin);named(out.ptr(),"end",INT,&s.tail_end);
                named(out.ptr(),"prefix_begin",INT,&s.prefix_begin);named(out.ptr(),"prefix_end",INT,&s.prefix_end);
            }
        }
    }
    store_type(ret,DICT,out.ptr());
}
void register_method(GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg,
                     GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin,Name &empty,Storage &hint){
    data_at=proc<GDExtensionInterfacePackedByteArrayOperatorIndexConst>("packed_byte_array_operator_index_const");
    put_at=proc<GDExtensionInterfaceDictionaryOperatorIndex>("dictionary_operator_index");
    latin1=proc<GDExtensionInterfaceStringNewWithLatin1CharsAndLen>("string_new_with_latin1_chars_and_len");
    copy_variant=proc<GDExtensionInterfaceVariantNewCopy>("variant_new_copy");
    Name size_name("size");bytes_size=builtin(BYTES,size_name.ptr(),3173160232);
    if(!data_at||!put_at||!latin1||!copy_variant||!bytes_size)return;
    Name method("archive_cold_section_v2"),out("result"),arg("bytes");
    GDExtensionPropertyInfo result{DICT,out.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionPropertyInfo info{BYTES,arg.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionClassMethodArgumentMetadata meta=GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    GDExtensionClassMethodInfo mi{};mi.name=method.ptr();mi.call_func=call<false>;
    mi.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;
    mi.has_return_value=true;mi.return_value_info=&result;mi.argument_count=1;mi.arguments_info=&info;
    mi.arguments_metadata=&meta;reg(library,class_name.ptr(),&mi);
    // Independent capability: older binaries can still serve v2 only.
    Name resize_name("resize"),resident_method("archive_cold_resident_v3");
    bytes_resize=builtin(BYTES,resize_name.ptr(),848867239);
    bytes_write=proc<GDExtensionInterfacePackedByteArrayOperatorIndex>("packed_byte_array_operator_index");
    if(bytes_resize&&bytes_write){mi.name=resident_method.ptr();mi.call_func=call<true>;reg(library,class_name.ptr(),&mi);}
}
} // namespace archive_cold_v1
