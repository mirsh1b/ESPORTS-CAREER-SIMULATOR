// Windows CNG provides streaming SHA-256 with CPU dispatch. A callable owns
// exactly one stream, including when a failed/cancelled save drops it early.
// No file access, shared digest state or handles exposed to GDScript.
namespace career_digest {
constexpr auto CALLABLE=GDEXTENSION_VARIANT_TYPE_CALLABLE;
using archive_cold_v1::BYTES;
GDExtensionInterfaceCallableCustomCreate2 make_callable;

struct Provider {
    HMODULE module=LoadLibraryExW(L"bcrypt.dll",nullptr,LOAD_LIBRARY_SEARCH_SYSTEM32);
    template<typename T> T get(const char *name) const {
        T fn=nullptr;
        if(module){
            auto address=GetProcAddress(module,name);
            static_assert(sizeof(fn)==sizeof(address));
            std::memcpy(&fn,&address,sizeof(fn));
        }
        return fn;
    }
    decltype(&BCryptCreateHash) create=get<decltype(create)>("BCryptCreateHash");
    decltype(&BCryptHashData) update=get<decltype(update)>("BCryptHashData");
    decltype(&BCryptFinishHash) finish=get<decltype(finish)>("BCryptFinishHash");
    decltype(&BCryptDestroyHash) release=get<decltype(release)>("BCryptDestroyHash");
    decltype(&BCryptCloseAlgorithmProvider) close=get<decltype(close)>("BCryptCloseAlgorithmProvider");
    BCRYPT_ALG_HANDLE algorithm=nullptr;
    Provider(){
        auto open=get<decltype(&BCryptOpenAlgorithmProvider)>("BCryptOpenAlgorithmProvider");
        if(open&&close&&open(&algorithm,BCRYPT_SHA256_ALGORITHM,nullptr,0)<0)algorithm=nullptr;
    }
    ~Provider(){
        if(algorithm)close(algorithm,0);
        if(module)FreeLibrary(module);
    }
};
const Provider &provider(){static const Provider api;return api;}

struct Stream {
    BCRYPT_HASH_HANDLE hash=nullptr;
    std::mutex lock;
    void close(){if(hash){provider().release(hash);hash=nullptr;}}
    ~Stream(){close();}
};

// One byte array appends to the stream. Zero arguments finish it once.
void feed(void *data,const GDExtensionConstVariantPtr *args,GDExtensionInt argc,
          GDExtensionVariantPtr ret,GDExtensionCallError *error){
    error->error=GDEXTENSION_CALL_OK;
    auto &stream=*static_cast<Stream*>(data);
    std::lock_guard<std::mutex> guard(stream.lock);
    GDExtensionBool ok=false;
    if(stream.hash&&argc==1&&type(args[0])==BYTES){
        Value bytes(BYTES,args[0]);
        int64_t n=0;
        archive_cold_v1::bytes_size(bytes.ptr(),nullptr,&n,0);
        const auto *raw=n>0?archive_cold_v1::data_at(bytes.ptr(),0):nullptr;
        // BCryptHashData declares the input PUCHAR, but only reads it.
        ok=n==0||(raw&&n<=0xffffffffLL&&provider().update(stream.hash,const_cast<PUCHAR>(raw),ULONG(n),0)>=0);
    }else if(stream.hash&&argc==0){
        unsigned char digest[32];
        const bool done=provider().finish(stream.hash,digest,sizeof(digest),0)>=0;
        stream.close();
        if(done&&archive_cold_v1::store_body(ret,{reinterpret_cast<const char*>(digest),sizeof(digest)}))return;
    }
    if(!ok)stream.close();
    archive_cold_v1::store_type(ret,GDEXTENSION_VARIANT_TYPE_BOOL,&ok);
}

void start(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr*,GDExtensionInt argc,
           GDExtensionVariantPtr ret,GDExtensionCallError *error){
    error->error=GDEXTENSION_CALL_OK;
    std::unique_ptr<Stream> stream(new(std::nothrow) Stream);
    if(argc||!stream||provider().create(provider().algorithm,&stream->hash,nullptr,0,nullptr,0,0)<0){
        Value empty(CALLABLE);
        archive_cold_v1::store_type(ret,CALLABLE,empty.ptr());
        return;
    }
    GDExtensionCallableCustomInfo2 info{};
    info.token=library;
    info.callable_userdata=stream.release();
    info.call_func=feed;
    info.free_func=[](void *data){delete static_cast<Stream*>(data);};
    Storage callback;
    make_callable(callback.ptr(),&info);
    archive_cold_v1::store_type(ret,CALLABLE,callback.ptr());
    dtor(CALLABLE)(callback.ptr());
}

void register_method(GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg,Name &empty,Storage &hint){
    make_callable=proc<GDExtensionInterfaceCallableCustomCreate2>("callable_custom_create2");
    const auto &p=provider();
    if(!make_callable||!p.algorithm||!p.create||!p.update||!p.finish||!p.release||!archive_cold_v1::data_at||
       !archive_cold_v1::bytes_size||!archive_cold_v1::bytes_resize||!archive_cold_v1::bytes_write)return;
    Name method("career_sha256_v1"),out("result");
    GDExtensionPropertyInfo result{CALLABLE,out.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionClassMethodInfo mi{};
    mi.name=method.ptr();mi.call_func=start;
    mi.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;
    mi.has_return_value=true;mi.return_value_info=&result;
    reg(library,class_name.ptr(),&mi);
}
} // namespace career_digest
