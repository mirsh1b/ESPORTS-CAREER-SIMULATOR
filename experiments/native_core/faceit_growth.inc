// One scoreboard, in settlement order. Copy the ten canonical attribute
// pairs directly into the existing operation 7 layout. No profile writes,
// retained references or partial packet on invalid data.
namespace faceit_growth {
constexpr auto ARR=GDEXTENSION_VARIANT_TYPE_ARRAY;
GDExtensionInterfaceArrayOperatorIndexConst at;
GDExtensionPtrBuiltInMethod length;

bool init(GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin){
    at=proc<GDExtensionInterfaceArrayOperatorIndexConst>("array_operator_index_const");
    Name key("size");
    length=builtin(ARR,key.ptr(),3173160232);
    return at && length;
}

bool evaluate(const GDExtensionConstVariantPtr* args, double* output, int64_t& count){
    Value attrs(ARR,args[0]),caps(ARR,args[1]),params(F64,args[2]);
    int64_t rows=0,cap_rows=0;
    length(attrs.ptr(),nullptr,&rows,0);
    length(caps.ptr(),nullptr,&cap_rows,0);
    if(rows<1 || rows>10 || rows!=cap_rows || size(params.ptr())!=8*rows)return false;
    const auto* src=f_index(params.ptr(),0);
    if(!src)return false;
    std::array<double,280> packet;
    std::copy_n(src,8*rows,packet.begin());
    for(int64_t i=0;i<rows;++i){
        auto a=at(attrs.ptr(),i),c=at(caps.ptr(),i);
        if(!a || !c || type(a)!=DICT || type(c)!=DICT)return false;
        Value current(DICT,a),limits(DICT,c);
        for(int k=0;k<10;++k){
            auto key=attribute_keys[k].ptr();
            double limit=src[i];
            if(!has(current.ptr(),key) || !get_number(dict_index(current.ptr(),key),packet[(8+k)*rows+i]))return false;
            if(has(limits.ptr(),key)){
                if(!get_number(dict_index(limits.ptr(),key),limit))return false;
                limit=std::clamp(limit,1.0,100.0);
            }
            packet[(18+k)*rows+i]=limit;
        }
    }
    count=20*rows;
    PackedOutput out{output,static_cast<size_t>(count)};
    return growth_batch(packet.data(),28*rows,out) && out.complete() && nr_cpu::bounded(output,count,1e9);
}

void call(void*,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr* args,
          GDExtensionInt argc,GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    Value result(F64);
    std::array<double,200> values;
    int64_t count=0;
    if(argc==3 && initialized_keys==10 && type(args[0])==ARR && type(args[1])==ARR && type(args[2])==F64
       && evaluate(args,values.data(),count) && resize(result.ptr(),count)){
        if(auto* dest=f_write(result.ptr(),0)){
            std::copy_n(values.begin(),count,dest);
            destroy(ret);from_type(F64)(ret,result.ptr());return;
        }
    }
    Value empty(F64);
    destroy(ret);from_type(F64)(ret,empty.ptr());
}
}
