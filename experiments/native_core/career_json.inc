// Strict subset of the JSON emitted by the NRZ3 writer. Consume UTF-8 once,
// building the same Godot containers as JSON.parse. A decline leaves the
// original bytes for the stock parser. No file access or cross-job cache.
namespace career_json {
using archive_cold_v1::BYTES;
using archive_cold_v1::bytes_size;
using archive_cold_v1::data_at;
using archive_cold_v1::put_at;
using archive_cold_v1::latin1;
using archive_cold_v1::copy_variant;
using archive_cold_v1::store_type;
constexpr auto ARRAY=GDEXTENSION_VARIANT_TYPE_ARRAY;
constexpr auto BOOL=GDEXTENSION_VARIANT_TYPE_BOOL;
GDExtensionInterfaceStringNewWithUtf8CharsAndLen2 utf8;
GDExtensionInterfaceVariantNewNil nil;
GDExtensionPtrBuiltInMethod append,to_float,dict_size,array_size;

struct Temp {
    Storage raw;
    Temp(){nil(raw.ptr());}
    Temp(const Temp&)=delete;
    ~Temp(){destroy(raw.ptr());}
    void *ptr(){return raw.ptr();}
};

// Keys such as "day" occur millions of times. Share only immutable String
// buffers. A cache miss or collision merely constructs another String.
struct Entry {std::string_view text; Temp value;};
struct Decimal {std::string_view text; double value;};
struct Reader {
    const char *p,*end;
    std::unique_ptr<Entry[]> names{new Entry[2048]};
    std::unique_ptr<Decimal[]> decimals;
    std::string scratch;

    Reader(const char *start,int64_t n):p(start),end(start+n){}
    bool take(char c){
        if(p==end||*p!=c)return false;
        ++p;return true;
    }
    void spaces(){
        while(p!=end&&(*p==' '||*p=='\n'||*p=='\t'||*p=='\r'))++p;
    }
    bool string(void *out){
        if(!take('"'))return false;
        const char *first=p;
        bool ascii=true,escaped=false;
        while(p!=end&&*p!='"'){
            const auto c=static_cast<unsigned char>(*p++);
            if(c<32)return false;
            if(c>=128)ascii=false;
            if(c!='\\')continue;
            if(p==end)return false;
            if(!escaped){scratch.clear();escaped=true;}
            scratch.append(first,static_cast<size_t>(p-1-first));
            switch(*p++){
                case '\\':scratch+='\\';break;
                case '"':scratch+='"';break;
                case '/':scratch+='/';break;
                case 'n':scratch+='\n';break;
                case 't':scratch+='\t';break;
                case 'r':scratch+='\r';break;
                case 'b':scratch+='\b';break;
                case 'f':scratch+='\f';break;
                default:return false; // including \u escapes and surrogate pairs
            }
            first=p;
        }
        if(p==end)return false;
        std::string_view text(first,static_cast<size_t>(p-first));
        ++p;
        if(escaped){scratch.append(text);text=scratch;}
        Entry *save=nullptr;
        if(!escaped&&!text.empty()&&text.size()<=64){
            auto &entry=names[std::hash<std::string_view>{}(text)&2047u];
            if(entry.text==text){
                destroy(out);copy_variant(out,entry.value.ptr());return true;
            }
            save=&entry;
        }
        Storage s;
        const auto n=static_cast<int64_t>(text.size());
        if(ascii)latin1(s.ptr(),text.data(),n);
        else {
            // The engine strips a BOM at the start of a UTF-8 conversion.
            // Inside a JSON string it is data, so use whole-fragment parsing.
            if(text.substr(0,3)=="\xef\xbb\xbf")return false;
            if(utf8(s.ptr(),text.data(),n)!=0){dtor(STR)(s.ptr());return false;}
        }
        store_type(out,STR,s.ptr());dtor(STR)(s.ptr());
        if(save){
            destroy(save->value.ptr());copy_variant(save->value.ptr(),out);
            save->text=text;
        }
        return true;
    }
    bool digit() const{return p!=end&&*p>='0'&&*p<='9';}
    bool number(void *out){
        const char *start=p;
        const bool negative=take('-');
        if(!digit())return false;
        const char *digits=p;
        if(!take('0'))while(digit())++p;
        const char *point=p;
        if(take('.')){
            if(!digit())return false;
            while(digit())++p;
        }
        const bool exponent=take('e')||take('E');
        if(exponent){
            if(!take('-'))take('+');
            if(!digit())return false;
            const char *exp=p;
            while(digit())++p;
            if(p-exp>3)return false;
        }
        double x;
        if(!exponent&&point-digits<=9&&(point==p||(p-point==2&&point[1]=='0'))){
            uint32_t v=0;
            while(digits!=point)v=v*10u+static_cast<unsigned>(*digits++-'0');
            x=negative?-double(v):double(v);
        }else{
            // Use this exact engine's decimal conversion. libc/strtod can
            // differ from the save reader by an ulp on long decimals.
            if(p-start>64)return false;
            // Repeated ratings and probabilities share the exact engine
            // result only for identical tokens. Views never outlive this input.
            const std::string_view token(start,static_cast<size_t>(p-start));
            if(!decimals)decimals=std::make_unique<Decimal[]>(2048);
            auto &slot=decimals[std::hash<std::string_view>{}(token)&2047u];
            if(slot.text==token)x=slot.value;
            else{
                Storage s;latin1(s.ptr(),start,p-start);
                to_float(s.ptr(),nullptr,&x,0);dtor(STR)(s.ptr());
                if(!std::isfinite(x))return false;
                slot={token,x};
            }
        }
        store_type(out,FLOAT,&x);return true;
    }
    bool object(void *d,int depth){
        if(!take('{'))return false;
        spaces();if(take('}'))return true;
        int64_t count=0;
        do{
            spaces();Temp key;
            if(!string(key.ptr()))return false;
            spaces();if(!take(':'))return false;
            auto slot=put_at(d,key.ptr());
            if(!slot||!value(slot,depth+1))return false;
            ++count;spaces();
        }while(take(','));
        int64_t actual=0;dict_size(d,nullptr,&actual,0);
        return count==actual&&take('}'); // duplicate key -> stock parser
    }
    bool array(void *a,int depth){
        ++p;spaces();if(take(']'))return true;
        int64_t count=0;
        do{
            Temp v;
            if(!value(v.ptr(),depth+1))return false;
            GDExtensionConstTypePtr args[]={v.ptr()};
            append(a,args,nullptr,1);++count;spaces();
        }while(take(','));
        int64_t actual=0;array_size(a,nullptr,&actual,0);
        return count==actual&&take(']');
    }
    bool value(void *out,int depth){
        spaces();if(p==end||depth>64)return false;
        switch(*p){
            case '"':return string(out);
            case '{':{
                Value d(DICT);
                if(!object(d.ptr(),depth))return false;
                store_type(out,DICT,d.ptr());return true;
            }
            case '[':{
                Value a(ARRAY);
                if(!array(a.ptr(),depth))return false;
                store_type(out,ARRAY,a.ptr());return true;
            }
            case 'n':
                if(end-p<4||std::string_view(p,4)!="null")return false;
                p+=4;destroy(out);nil(out);return true;
            case 't':case 'f':{
                GDExtensionBool b=*p=='t';
                std::string_view word=b?"true":"false";
                if(static_cast<size_t>(end-p)<word.size()||std::string_view(p,word.size())!=word)return false;
                p+=word.size();store_type(out,BOOL,&b);return true;
            }
            default:return number(out);
        }
    }
};

void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr *args,
          GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError *error){
    error->error=GDEXTENSION_CALL_OK;
    if(argc==1&&type(args[0])==BYTES){
        Value input(BYTES,args[0]);int64_t n=0;bytes_size(input.ptr(),nullptr,&n,0);
        if(n>0&&n<=128*1024*1024){
            auto raw=reinterpret_cast<const char*>(data_at(input.ptr(),0));
            if(raw){
                Reader reader(raw,n);Value result(DICT);
                if(reader.object(result.ptr(),0)&&reader.p==reader.end){
                    store_type(ret,DICT,result.ptr());return;
                }
            }
        }
    }
    Value empty(DICT);store_type(ret,DICT,empty.ptr());
}

void register_method(GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg,
                     GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin,Name &empty,Storage &hint){
    utf8=proc<GDExtensionInterfaceStringNewWithUtf8CharsAndLen2>("string_new_with_utf8_chars_and_len2");
    nil=proc<GDExtensionInterfaceVariantNewNil>("variant_new_nil");
    Name push("push_back"),decimal("to_float"),length("size");
    append=builtin(ARRAY,push.ptr(),3316032543);
    to_float=builtin(STR,decimal.ptr(),466405837);
    dict_size=builtin(DICT,length.ptr(),3173160232);
    array_size=builtin(ARRAY,length.ptr(),3173160232);
    if(!utf8||!nil||!append||!to_float||!dict_size||!array_size||
       !data_at||!bytes_size||!put_at||!latin1||!copy_variant)return;
    Name method("career_json_v1"),out("result"),arg("bytes");
    GDExtensionPropertyInfo result{DICT,out.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionPropertyInfo info{BYTES,arg.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionClassMethodArgumentMetadata meta=GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    GDExtensionClassMethodInfo mi{};mi.name=method.ptr();mi.call_func=call;
    mi.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;
    mi.has_return_value=true;mi.return_value_info=&result;mi.argument_count=1;mi.arguments_info=&info;
    mi.arguments_metadata=&meta;reg(library,class_name.ptr(),&mi);
}
} // namespace career_json
