// Standalone host-only test. Link with hybrid_scheduler.cpp, not cuda_core.cu.
// Run with NR_CUDA_MODE=off --off, or NR_CUDA_MODE=hybrid-experimental --fault.
// Fake CUDA does not validate game math, NVIDIA hardware or timing.
#include "hybrid_scheduler.h"

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <mutex>
#include <new>
#include <thread>
#include <vector>

namespace {
constexpr int N=32, FACE=0, DM=1;
constexpr int BAD_FACE=101, HOLD_DM=202, OTHER_FACE=303;
constexpr int IN[2]={934,516}, OUT[2]={384,4416}, USED[2]={13,10};
constexpr uint64_t NextSentinel=UINT64_C(0xe10cedcafebe3232);
constexpr double OutputSentinel=-4040.25;
constexpr auto Limit=std::chrono::seconds(2);
using Stats=std::array<uint64_t,30>;
enum Slot: int { Observed=0, Matched=1, Mismatch=2, Dropped=3, Offered=4, Accepted=5, Fallback=6, Quarantined=11, Queue=24 };
std::atomic<int> selects{0}, releases{0}, device_probes{0}, face_calls{0}, dm_calls{0};

void require(bool ok,const char* why){
    if(ok)return;
    std::fprintf(stderr,"MOCK_RECOVERY check failed: %s\n",why);
    std::fflush(stderr);
    std::_Exit(2);
}
class Gate {
    std::mutex lock;
    std::condition_variable cv;
    bool entered=false,open=false;
public:
    void hold(){
        std::unique_lock<std::mutex> g(lock);
        entered=true;cv.notify_all();
        require(cv.wait_for(g,Limit,[&]{return open;}),"test gate was not released");
    }
    void wait(){
        std::unique_lock<std::mutex> g(lock);
        require(cv.wait_for(g,Limit,[&]{return entered;}),"expected coordinator step did not enter");
    }
    void go(){
        std::lock_guard<std::mutex> g(lock);
        open=true;cv.notify_all();
    }
};
Gate fail_face,hold_dm;
Stats stats(){
    Stats result{};
    require(nr_hybrid_metrics(result.data(),int(result.size()))==0,"metrics");
    return result;
}
template<class Pred> void wait_for(Pred ready,const char* why){
    const auto until=std::chrono::steady_clock::now()+Limit;
    while(!ready()){
        require(std::chrono::steady_clock::now()<until,why);
        std::this_thread::yield();
    }
}
double result_cell(int kind,uint64_t state,int index){
    return double(state*23+uint64_t(kind*19+index));
}
struct Packet {
    int kind;
    std::vector<double> input,ref;
    std::array<int,N> lengths{},ref_lengths{};
    std::array<uint64_t,N> states{},ref_states{},costs{};
    Packet(int k,int marker,int seed):kind(k),input(size_t(N)*IN[k]),ref(size_t(N)*OUT[k]){
        for(int i=0;i<N;++i){
            double* p=input.data()+size_t(i)*IN[k];
            p[0]=k==FACE?1.0:2.0;
            if(k==DM){p[1]=16.0;p[3]=0.0;}
            p[4]=double(marker); // consumed only by this host fake
            lengths[i]=k==FACE?IN[k]:20;ref_lengths[i]=USED[k];
            states[i]=uint64_t(seed+i);ref_states[i]=states[i]+1;costs[i]=1000000;
            for(int j=0;j<USED[k];++j)ref[size_t(i)*OUT[k]+j]=result_cell(k,states[i],j);
        }
    }
    int observe() const {
        return nr_hybrid_observe_wave(kind,input.data(),lengths.data(),states.data(),
               ref.data(),ref_lengths.data(),ref_states.data(),costs.data(),N);
    }
};
struct Offer {
    std::vector<double> output;
    std::array<int,N> lengths;
    std::array<uint64_t,N> next;
    int accepted=-1;
    explicit Offer(int kind):output(size_t(N)*OUT[kind],OutputSentinel){
        lengths.fill(-1);next.fill(NextSentinel);
    }
    void run(const Packet& p){
        accepted=nr_hybrid_offer_wave(p.kind,p.input.data(),p.lengths.data(),p.states.data(),
            N,output.data(),lengths.data(),next.data());
    }
    void no_publication() const {
        require(accepted==0,"rejected wave count");
        for(int i=0;i<N;++i)
            require(lengths[i]==0&&next[i]==NextSentinel,"rejected wave must preserve next RNG");
        require(std::all_of(output.begin(),output.end(),[](double x){return x==OutputSentinel;}),
                "rejected wave must not touch trace output");
    }
    void exact_publication(const Packet& p) const {
        require(accepted==N,"expected every healthy lane");
        for(int i=0;i<N;++i){
            require(lengths[i]==USED[p.kind]&&next[i]==p.ref_states[i],"healthy wave exact lengths/RNG per lane");
            for(int j=0;j<OUT[p.kind];++j){
                const size_t index=size_t(i)*OUT[p.kind]+j;
                require(output[index]==(j<USED[p.kind]?p.ref[index]:OutputSentinel),"healthy trace or slot order");
            }
        }
    }
};
// Hash actual ABI outputs after the per-slot assertions, independent of OS
// thread order and timing. Encode each 64-bit word low byte first.
void hash_word(uint64_t& hash,uint64_t word){
    for(int i=0;i<8;++i){
        hash^=word&0xffu;
        hash*=UINT64_C(1099511628211);
        word>>=8;
    }
}
void fingerprint(const char* label,const Offer& offer){
    static_assert(sizeof(double)==sizeof(uint64_t),"mock uses the FP64 ABI");
    uint64_t out=UINT64_C(14695981039346656037),rng=out;
    for(double value:offer.output){
        uint64_t bits=0;std::memcpy(&bits,&value,sizeof(bits));hash_word(out,bits);
    }
    for(int len:offer.lengths)hash_word(out,uint64_t(len));
    for(uint64_t state:offer.next)hash_word(rng,state);
    std::printf("MOCK_RECOVERY HASH %s trace_and_len=%016llx rng=%016llx\n",label,
                static_cast<unsigned long long>(out),static_cast<unsigned long long>(rng));
}
int mock_batch(int kind,const double* inputs,const int* input_lengths,const uint64_t* states,int count,
               double* outputs,int* lengths,uint64_t* next){
    require(count==N,"explicit wave must stay atomic");
    if(kind==FACE)++face_calls;else ++dm_calls;
    const int marker=int(inputs[4]);
    require(marker!=OTHER_FACE,"quarantined FACEIT work reached backend");
    for(int lane=0;lane<count;++lane){
        require(inputs[size_t(lane)*IN[kind]+4]==marker,"wave must not mix jobs from another wave");
        if(kind==DM)require(input_lengths[lane]==20,"DM slot length");
    }
    if(kind==FACE&&marker==BAD_FACE){
        fail_face.hold();
        throw std::bad_alloc(); // simulate a host-side coordinator failure, not a CUDA status code
    }
    if(kind==DM&&marker==HOLD_DM)hold_dm.hold();
    for(int lane=0;lane<count;++lane){
        lengths[lane]=USED[kind];
        next[lane]=states[lane]+1;
        for(int j=0;j<USED[kind];++j)outputs[size_t(lane)*OUT[kind]+j]=result_cell(kind,states[lane],j);
    }
    return 0;
}
void warm(int kind){
    for(int i=0;i<4;++i){
        require(Packet(kind,0,1000+i*N).observe()==N,"warm-up observation admission");
        wait_for([&]{return stats()[kind*12+Matched]==uint64_t((i+1)*N);},"warm-up parity");
    }
}
int check_off(){
    require(nr_hybrid_mode()==0&&!nr_hybrid_available(FACE)&&!nr_hybrid_available(DM),"off health");
    for(int k:{FACE,DM}){
        Packet p(k,0,1024);
        require(p.observe()==0,"off must not queue observations");
        Offer result(k);result.run(p);result.no_publication();
        fingerprint(k==FACE?"off-faceit":"off-dm",result);
    }
    nr_hybrid_shutdown();
    require(stats()[Queue]==0&&device_probes==0&&selects==0&&releases==0&&face_calls==0&&dm_calls==0,
            "off must not initialize a device or submit a job");
    std::puts("MOCK_RECOVERY OFF PASS");
    return 0;
}
int check_fault(){
    require(nr_hybrid_mode()==2&&nr_hybrid_available(FACE)&&nr_hybrid_available(DM),"mock hybrid mode");
    nr_hybrid_configure_cpu_workers(1);
    warm(FACE);warm(DM);
    for(int k:{FACE,DM}){
        Packet p(k,0,1729);
        Offer result(k);result.run(p);result.exact_publication(p);
        fingerprint(k==FACE?"normal-faceit":"normal-dm",result);
    }
    const Packet bad(FACE,BAD_FACE,6515), untaken(FACE,OTHER_FACE,1191), unaffected(DM,HOLD_DM,8404);
    Offer failed(FACE),queued(FACE),dm(DM);
    std::thread failing([&]{failed.run(bad);});
    fail_face.wait();
    std::thread unrelated([&]{dm.run(unaffected);});
    wait_for([&]{return stats()[Queue]==N;},"DM did not enqueue ahead of a second FACEIT wave");
    std::thread pending([&]{queued.run(untaken);});
    wait_for([&]{return stats()[Queue]==2*N;},"second active FACEIT wave did not enqueue");
    require(untaken.observe()==N&&stats()[Queue]==3*N,"older silent FACEIT observation did not enqueue");
    fail_face.go();
    hold_dm.wait();
    // The failed FACEIT batch is gone; DM has won the coordinator and is
    // blocked in the fake kernel. What still needs the worker to wake?
    const Stats blocked=stats();
    require(blocked[Quarantined]==1&&blocked[12+Quarantined]==0&&
            !nr_hybrid_available(FACE)&&nr_hybrid_available(DM),"only FACEIT should be quarantined");
    require(blocked[Accepted]==N&&blocked[12+Accepted]==N,"no failing output was accepted");
    hold_dm.go();
    failing.join();pending.join();unrelated.join();
    failed.no_publication();queued.no_publication();dm.exact_publication(unaffected);
    fingerprint("failed-faceit",failed);fingerprint("queued-faceit",queued);fingerprint("unaffected-dm",dm);
    wait_for([]{const auto s=stats();return s[Queue]==0&&s[Dropped]==N;},"queue cleanup or dropped shadow accounting");
    const Stats drained=stats();
    require(drained[Observed]==5*N&&drained[Matched]==4*N&&drained[Mismatch]==0&&
            drained[Offered]==3*N&&drained[Accepted]==N&&drained[Fallback]==2*N,"FACEIT exactly-once totals");
    require(drained[12+Observed]==4*N&&drained[12+Matched]==4*N&&drained[12+Mismatch]==0&&
            drained[12+Dropped]==0&&drained[12+Offered]==2*N&&drained[12+Accepted]==2*N&&drained[12+Fallback]==0,
            "independent DM must not be swept or counted twice");
    require(face_calls==6&&dm_calls==6,"one backend invocation per real wave, none after quarantine");
    require(untaken.observe()==0,"no more FACEIT observations after quarantine");
    Offer after(FACE);after.run(untaken);after.no_publication();
    fingerprint("post-quarantine-faceit",after);
    require(stats()[Queue]==0&&nr_hybrid_available(DM),"no FACEIT reactivation; DM still healthy");
    nr_hybrid_shutdown();
    require(selects==1&&releases==1,"one coordinator lifetime");
    std::printf("MOCK_RECOVERY decision queued_face=%llu shadow_drops=%llu face_fallback=%llu dm_accepted=%llu\n",
         static_cast<unsigned long long>(blocked[Queue]),static_cast<unsigned long long>(blocked[Dropped]),
         static_cast<unsigned long long>(drained[Fallback]),static_cast<unsigned long long>(drained[12+Accepted]));
    if(blocked[Queue]==2*N&&blocked[Dropped]==0){
        std::puts("MOCK_RECOVERY BASELINE_PENDING_NOT_DRAINED (expected only on unpatched source)");
        return 42;
    }
    require(blocked[Queue]==0&&blocked[Dropped]==N,"quarantine did not drain pending work using existing queues");
    std::puts("MOCK_RECOVERY FAULT PASS");
    return 0;
}
} // namespace

extern "C" int nr_cuda_device_compatible(int ordinal){++device_probes;return ordinal==0;}
extern "C" int nr_cuda_select_device(int ordinal){++selects;return ordinal==0;}
extern "C" int nr_cuda_abi_version(){return 2;}
extern "C" int nr_cuda_memory_stats(uint64_t* out,int count){
    if(count<4)return 1;
    std::fill_n(out,4,uint64_t(0));
    return 0;
}
extern "C" int nr_cuda_release(){++releases;return 0;}
extern "C" int nr_cuda_faceit_batch(const double* p,const uint64_t* s,int n,double* out,int* lens,uint64_t* next){
    return mock_batch(FACE,p,nullptr,s,n,out,lens,next);
}
extern "C" int nr_cuda_dm_batch(const double* p,const int* input_lens,const uint64_t* s,int n,double* out,int* lens,uint64_t* next){
    return mock_batch(DM,p,input_lens,s,n,out,lens,next);
}
int main(int argc,char** argv){
    require(argc==2,"pass --off or --fault");
    if(std::strcmp(argv[1],"--off")==0)return check_off();
    require(std::strcmp(argv[1],"--fault")==0,"unknown test scenario");
    return check_fault();
}
