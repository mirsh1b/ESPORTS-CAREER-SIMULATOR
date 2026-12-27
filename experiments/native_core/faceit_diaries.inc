// Read-only scans of the exact inputs of one settlement. No roster or
// history pointer survives a call. Older modules use the script scans.
namespace faceit_diaries {
using namespace faceit_ranks;

// Checkpoints may omit an exactly reconstructible ID index. Restore keys
// in diary order. Non-string legacy IDs need GDScript's str() conversion.
bool rebuild(Var rows,void* output){
    Value diary(ARR,rows);
    int64_t n=0;
    length(diary.ptr(),nullptr,&n,0);
    if(n<1||n>1000000)return false;
    Key id("id"),empty(""),zero("0");
    GDExtensionBool yes=1;
    for(int64_t i=0;i<n;++i){
        auto row=at(diary.ptr(),i);
        if(!row||type(row)!=DICT)continue;
        auto key=id.get(dict_ptr(const_cast<void*>(row)));
        if(!key)continue;
        if(type(key)!=STR)return false;
        if(nr_calendar::equal(key,empty.key.ptr())||nr_calendar::equal(key,zero.key.ptr()))continue;
        faceit_queue::store(output,key,presence::BOOL,&yes);
    }
    return true;
}

void training_ids(void*,GDExtensionClassInstancePtr,const Var* args,GDExtensionInt argc,
                  GDExtensionVariantPtr ret,GDExtensionCallError* error){
    error->error=GDEXTENSION_CALL_OK;
    Value result(DICT);
    destroy(ret);
    if(argc==1&&type(args[0])==ARR&&rebuild(args[0],result.ptr()))from_type(DICT)(ret,result.ptr());
    else proc<GDExtensionInterfaceVariantNewNil>("variant_new_nil")(ret);
}
} // namespace faceit_diaries
