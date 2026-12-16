#include "hybrid_scheduler.h"
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#endif

namespace {
using Clock=std::chrono::steady_clock;
using Micros=std::chrono::microseconds;
constexpr int MAX_QUEUE=768, MAX_BATCH=NR_CUDA_FACEIT_WAVE_MAX, FACE_IN=934, FACE_OUT=384, DM_IN=516, DM_OUT=4416;
constexpr int batch_limit(int kind,bool wave=true){return kind==0&&wave?NR_CUDA_FACEIT_WAVE_MAX:NR_CUDA_DM_WAVE_MAX;}
constexpr int DM_JOB_EVENTS=8192, DM_BATCH_EVENTS=131072;
constexpr uint64_t MIN_PARITY=128;
constexpr auto COLLECT=std::chrono::milliseconds(2);
constexpr auto DEADLINE=std::chrono::milliseconds(35);
constexpr auto SHADOW_MAX_AGE=std::chrono::milliseconds(250);
constexpr size_t SHADOW_QUEUE_LIMIT=MAX_QUEUE-MAX_BATCH;
constexpr int MIN_BATCH[2]={8,4};
// FACEIT: seven models + mixed; DM: event tier x roster tier x ranked.
constexpr int PROFILE_COUNT=32;

int selected_device(){
#ifdef _WIN32
    char buffer[32]{};
    const DWORD len=GetEnvironmentVariableA("NR_CUDA_DEVICE",buffer,DWORD(sizeof(buffer)));
    if(!len)return 0;
    if(len>=sizeof(buffer))return -1;
    const char* value=buffer;
#else
    const char* value=std::getenv("NR_CUDA_DEVICE");
    if(!value)return 0;
#endif
    char* end=nullptr;const long ordinal=std::strtol(value,&end,10);
    return end!=value&&*end=='\0'&&ordinal>=0&&ordinal<64?int(ordinal):-1;
}
int configured_mode(){
#ifdef _WIN32
    // Godot may set the process environment after its own CRT initialized.
    // Read the OS environment, not this DLL's separate MSVC CRT snapshot.
    char mode_buffer[64]{};
    const DWORD len=GetEnvironmentVariableA("NR_CUDA_MODE",mode_buffer,DWORD(sizeof(mode_buffer)));
    if(!len||len>=sizeof(mode_buffer))return 0;
    const char* mode=mode_buffer;
#else
    const char* mode=std::getenv("NR_CUDA_MODE");
    if(!mode)return 0;
#endif
    if(std::strcmp(mode,"off")==0||!nr_cuda_device_compatible(selected_device()))return 0;
    if(std::strcmp(mode,"shadow")==0)return 1;
    // Explicit owner/developer opt-in, not offline qualification.
    // Exact shadow, profitability and quarantine gates remain mandatory.
    if(std::strcmp(mode,"hybrid-experimental")==0)return 2;
    if(std::strcmp(mode,"hybrid")==0){
#ifdef NR_CUDA_QUALIFIED
        return 2;
#else
        // Explicit hybrid request on unqualified build means compare only.
        return 1;
#endif
    }
    return 0;
}
double ewma(double old,double now){return old==0.0?now:old*0.85+now*0.15;}
struct Timing {
    double cpu_us=0.0,gpu_us=0.0,queue_us=0.0;
    uint64_t samples=0;
};
struct Counters {
    uint64_t observed=0,matched=0,mismatch=0,dropped=0,offered=0,accepted=0,fallback=0,batches=0,jobs=0;
    double cpu_mean=0.0,gpu_mean=0.0;
    bool quarantine=false;
    uint64_t wave_attempts=0;
    // Separate exact packet sizes and the two admission paths.
    std::array<std::array<std::array<Timing,MAX_BATCH+1>,PROFILE_COUNT>,2> by_size{};
};
struct Job {
    int kind=0,profile=0;
    bool shadow=false;
    std::vector<double> input,reference,result;
    uint64_t state=0,ref_state=0,next=0,cpu_us=0,wave=0,admission_epoch=0;
    Clock::time_point enqueued{},completed{};
    bool done=false,ok=false,abandoned=false;
    std::mutex lock;
    std::condition_variable ready;
};
using JobPtr=std::shared_ptr<Job>;
// Owned solely by the GPU coordinator. Retain the backing allocations
// across calls; only the used input rows are overwritten. Public CUDA
// functions read exactly the supplied lengths, not old padding.
struct BatchStorage {
    std::vector<double> inputs,outputs;
    std::array<int,MAX_BATCH> input_lengths{},lengths{};
    std::array<uint64_t,MAX_BATCH> states{},next{};
    void resize(int n,int in_stride,int out_stride){
        inputs.resize(size_t(n)*in_stride);
        outputs.resize(size_t(n)*out_stride);
        std::fill_n(lengths.begin(),n,0);
        std::fill_n(next.begin(),n,uint64_t(0));
    }
};
bool valid_input(int kind,int len){
    return kind==0?len==FACE_IN:kind==1&&len>=20&&len<=DM_IN;
}
bool admissible(int kind,const double* input,int len){
    if(!input||!valid_input(kind,len))return false;
    // Capacity guard applies only to the accelerator; exact CPU simulation
    // is still mandatory for a large slice. Never launch an unbounded kernel.
    if(kind==0)return std::isfinite(input[0])&&input[0]>=1&&input[0]<=7&&std::floor(input[0])==input[0];
    return std::isfinite(input[0])&&input[0]>=2&&input[0]<=64&&std::floor(input[0])==input[0]&&
           len==4+8*int(input[0])&&(input[3]==0||input[3]==1)&&
           std::isfinite(input[1])&&input[1]>=1&&input[1]<=DM_JOB_EVENTS&&std::floor(input[1])==input[1];
}
int workload_profile(int kind,const double* input){
    if(kind==0)return int(input[0])-1;
    const int events=int(input[1]), roster=int(input[0]);
    const int e=events<=256?0:events<=1024?1:events<=4096?2:3;
    const int n=roster<=8?0:roster<=16?1:roster<=32?2:3;
    return e*8+n*2+int(input[3]);
}
int combine_profile(int kind,int a,int b){
    if(kind==0)return a==b?a:7;
    // Keep the largest event and roster classes, plus ranked if present.
    return std::max(a/8,b/8)*8+std::max((a%8)/2,(b%8)/2)*2+std::max(a%2,b%2);
}
int batch_profile(const std::vector<JobPtr>& jobs){
    int profile=jobs.front()->profile;
    for(const auto& j:jobs)profile=combine_profile(j->kind,profile,j->profile);
    return profile;
}
bool valid_output(int kind,int len){
    return kind==0?len>=13&&len<=FACE_OUT&&(len-6)%7==0:
           kind==1&&len>=10&&len<=DM_OUT;
}

class Scheduler {
    std::mutex lock_;
    std::condition_variable work_;
    std::deque<JobPtr> queue_;
    std::array<Counters,2> stats_{};
    std::thread worker_;
    bool stopping_=false,pressure_=false,unavailable_=false;
    const int mode_=configured_mode();
    unsigned cpu_workers_=std::max(1u,std::thread::hardware_concurrency()>2?
        std::thread::hardware_concurrency()-2:1u);
    std::array<uint64_t,4> memory_{};
    uint64_t next_wave_=1,pressure_epoch_=0;
    std::array<BatchStorage,2> storage_{};
    bool healthy(int kind) const {
        return mode_!=0&&!stopping_&&!unavailable_&&!pressure_&&!stats_[kind].quarantine;
    }
    bool enqueue_many(const std::vector<JobPtr>& jobs){
        if(jobs.empty()||!healthy(jobs.front()->kind)||
           queue_.size()+jobs.size()>(jobs.front()->shadow?SHADOW_QUEUE_LIMIT:MAX_QUEUE))return false;
        if(!worker_.joinable()){
            try{worker_=std::thread([this]{loop();});}
            catch(...){unavailable_=true;return false;}
        }
        // Atomic admission under lock: a failed allocation must not leave
        // orphaned jobs or partially admitted waves.
        const size_t before=queue_.size();
        try{
            const auto now=Clock::now();
            for(const auto& j:jobs){j->enqueued=now;j->admission_epoch=pressure_epoch_;queue_.push_back(j);}
        }
        catch(...){while(queue_.size()>before)queue_.pop_back();return false;}
        work_.notify_one();return true;
    }
    bool enqueue(const JobPtr& j){return enqueue_many({j});}
    // Always compare at the actual batch size. Conservative CPU estimate
    // includes independent workers; a large sequential CPU sum is not fair.
    bool profitable(int kind,int count,bool ready_wave,int profile) const {
        const auto& c=stats_[kind];
        const auto& t=c.by_size[ready_wave?1:0][profile][count];
        const int minimum=kind==1&&ready_wave?2:MIN_BATCH[kind];
        if(count<minimum||t.samples<4||c.matched<MIN_PARITY||c.quarantine)return false;
        const double cpu=t.cpu_us*std::ceil(double(count)/double(cpu_workers_));
        const double collection=ready_wave?0.0:double(std::chrono::duration_cast<Micros>(COLLECT).count());
        return t.gpu_us+std::max(collection,t.queue_us)<cpu*0.85;
    }
    bool can_offer(int kind,int profile,bool ready_wave=false) const{
        const auto& c=stats_[kind];
        if(mode_!=2||stopping_||unavailable_||pressure_||c.quarantine||c.matched<MIN_PARITY)return false;
        for(int i=kind==1&&ready_wave?2:MIN_BATCH[kind];i<=batch_limit(kind,ready_wave);++i)if(profitable(kind,i,ready_wave,profile))return true;
        return false;
    }
    static void complete(const JobPtr&j,bool ok,const double*p=nullptr,int len=0,uint64_t state=0){
        std::lock_guard<std::mutex> g(j->lock);
        if(j->abandoned)return;
        j->completed=Clock::now();
        if(j->completed>j->enqueued+DEADLINE)ok=false;
        if(ok){j->result.assign(p,p+len);j->next=state;}
        j->ok=ok;j->done=true;j->ready.notify_one();
    }
    void reject(const std::vector<JobPtr>& batch){
        for(const auto& j:batch)if(!j->shadow)complete(j,false);
    }
    void execute(const std::vector<JobPtr>& batch){
        if(batch.empty())return;
        const int kind=batch.front()->kind,n=int(batch.size());
        const bool shadow=batch.front()->shadow,ready_wave=batch.front()->wave!=0;
        const int profile=batch_profile(batch);
        // A renderer-pressure event may arrive during the collection window.
        bool permitted=false;
        {
            std::lock_guard<std::mutex> g(lock_);
            permitted=!stopping_&&!unavailable_&&!pressure_&&!stats_[kind].quarantine&&
                      (shadow||(std::all_of(batch.begin(),batch.end(),[&](const JobPtr& j){return j->admission_epoch==pressure_epoch_;})&&profitable(kind,n,ready_wave,profile)));
            if(!permitted&&shadow)stats_[kind].dropped+=batch.size();
        }
        if(!permitted){reject(batch);return;}
        const auto before=Clock::now();
        double queue_us=0.0;
        for(const auto& j:batch)queue_us=std::max(queue_us,double(std::chrono::duration_cast<Micros>(before-j->enqueued).count()));
        // Do not launch work whose measured cost already exhausts the
        // deadline. CPU callers never need to wait for that GPU batch.
        if(!shadow){
            bool late=false;
            {
                std::lock_guard<std::mutex> g(lock_);
                const auto& timing=stats_[kind].by_size[ready_wave?1:0][profile][n];
                const double deadline_us=double(std::chrono::duration_cast<Micros>(DEADLINE).count());
                late=queue_us+timing.gpu_us>=deadline_us;
            }
            if(late){reject(batch);return;}
        }
        const int in_stride=kind==0?FACE_IN:DM_IN,out_stride=kind==0?FACE_OUT:DM_OUT;
        auto& store=storage_[kind];
        store.resize(n,in_stride,out_stride);
        auto& inputs=store.inputs;auto& outputs=store.outputs;
        auto& input_lengths=store.input_lengths;auto& lengths=store.lengths;
        auto& states=store.states;auto& next=store.next;
        double sum_cpu=0.0;
        for(int i=0;i<n;++i){
            const auto& j=batch[i];
            double* row=inputs.data()+size_t(i)*in_stride;
            std::copy(j->input.begin(),j->input.end(),row);
            // Fixed public pitches may transfer padding; never send stale
            // cells belonging to a previous job.
            std::fill(row+j->input.size(),row+in_stride,0.0);
            states[i]=j->state;input_lengths[i]=int(j->input.size());sum_cpu+=double(j->cpu_us);
        }
        const int rc=kind==0?
            nr_cuda_faceit_batch(inputs.data(),states.data(),n,outputs.data(),lengths.data(),next.data()):
            nr_cuda_dm_batch(inputs.data(),input_lengths.data(),states.data(),n,outputs.data(),lengths.data(),next.data());
        const double gpu_us=double(std::chrono::duration_cast<Micros>(Clock::now()-before).count());
        std::array<uint64_t,4> memory{};
        nr_cuda_memory_stats(memory.data(),int(memory.size()));
        bool consistent=rc==0;
        uint64_t equal=0,mismatch=0;
        if(consistent&&shadow){
            for(int i=0;i<n;++i){
                const auto& j=batch[i];const double* p=outputs.data()+size_t(i)*out_stride;
                const bool match=lengths[i]==int(j->reference.size())&&next[i]==j->ref_state&&
                    std::equal(j->reference.begin(),j->reference.end(),p);
                if(match)++equal;else ++mismatch;
            }
        }
        {
            std::lock_guard<std::mutex> g(lock_);
            auto& c=stats_[kind];
            memory_=memory;++c.batches;c.jobs+=n;
            c.gpu_mean=ewma(c.gpu_mean,gpu_us);
            if(!consistent&&rc!=9){c.quarantine=true;}
            if(shadow){
                c.matched+=equal;c.mismatch+=mismatch;
                if(mismatch)c.quarantine=true;
                if(consistent&&!mismatch){
                    auto& t=c.by_size[ready_wave?1:0][profile][n];
                    t.cpu_us=ewma(t.cpu_us,sum_cpu/n);t.gpu_us=ewma(t.gpu_us,gpu_us);
                    t.queue_us=ewma(t.queue_us,queue_us);++t.samples;
                    c.cpu_mean=ewma(c.cpu_mean,sum_cpu/n);
                }
            }
            if(!shadow&&consistent){
                auto& t=c.by_size[ready_wave?1:0][profile][n];
                t.gpu_us=ewma(t.gpu_us,gpu_us);t.queue_us=ewma(t.queue_us,queue_us);
            }
            // If renderer pressure or a shutdown arrived meanwhile, do not
            // publish candidates. All callers still own untouched RNG states.
            if(stopping_||pressure_||c.quarantine||(!shadow&&batch.front()->admission_epoch!=pressure_epoch_))consistent=false;
            if(c.quarantine)cancel_pending_locked(kind);
        }
        if(!shadow)for(int i=0;i<n;++i){
            const double*p=outputs.data()+size_t(i)*out_stride;
            const bool ok=consistent&&valid_output(kind,lengths[i])&&lengths[i]<=out_stride;
            complete(batch[i],ok,p,ok?lengths[i]:0,next[i]);
        }
    }
    void loop(){
        // Only this thread creates CUDA contexts, buffers and streams.
        if(nr_cuda_abi_version()!=2||!nr_cuda_select_device(selected_device())){
            std::deque<JobPtr> pending;
            {
                std::lock_guard<std::mutex> g(lock_);
                unavailable_=true;pending.swap(queue_);
                for(const auto& j:pending)if(j->shadow)++stats_[j->kind].dropped;
            }
            for(const auto& j:pending)if(!j->shadow)complete(j,false);
            return;
        }
        std::vector<JobPtr> batch;
        try{batch.reserve(MAX_QUEUE);}catch(...){
            std::deque<JobPtr> pending;
            {
                std::lock_guard<std::mutex> g(lock_);
                unavailable_=true;pending.swap(queue_);
                for(const auto&j:pending)if(j->shadow)++stats_[j->kind].dropped;
            }
            for(const auto&j:pending)if(!j->shadow)complete(j,false);
            return;
        }
        for(;;){
            batch.clear();
            {
                std::unique_lock<std::mutex> g(lock_);
                work_.wait(g,[this]{return stopping_||!queue_.empty();});
                if(stopping_&&queue_.empty())break;
                if(stopping_){
                    // Drain without starting new GPU work.
                    while(!queue_.empty()){batch.push_back(queue_.front());queue_.pop_front();}
                }else{
                    const auto until=Clock::now()+COLLECT;
                    // Authoritative candidates have priority over diagnostic work.
                    // Do not reorder slots inside one explicit wave.
                    const auto first=std::find_if(queue_.begin(),queue_.end(),[](const JobPtr&j){return !j->shadow;});
                    const auto chosen=first==queue_.end()?queue_.front():*first;
                    const int kind=chosen->kind;const bool shadow=chosen->shadow;
                    const uint64_t wave=chosen->wave;
                    const int profile=chosen->profile;
                    int dm_events=0;
                    auto gather=[&]{
                        for(auto it=queue_.begin();it!=queue_.end()&&batch.size()<size_t(batch_limit(kind,wave!=0));){
                            if((*it)->kind==kind&&(*it)->shadow==shadow&&(*it)->wave==wave&&
                               (wave!=0||(*it)->profile==profile)){
                                const int events=kind==1?int((*it)->input[1]):0;
                                if(dm_events+events>DM_BATCH_EVENTS){++it;continue;}
                                dm_events+=events;batch.push_back(*it);it=queue_.erase(it);
                            }else ++it;
                        }
                    };
                    gather();
                    // A complete explicit wave was admitted atomically: no collection
                    // delay and no mixing with another packet's slot order.
                    while(wave==0&&batch.size()<size_t(batch_limit(kind,false))&&!stopping_&&!pressure_&&Clock::now()<until){
                        if(shadow&&std::any_of(queue_.begin(),queue_.end(),[](const JobPtr&j){return !j->shadow;}))break;
                        work_.wait_until(g,until);gather();
                    }
                }
            }
            try{
                if(!batch.empty()){
                    // Remove requests already abandoned by timed-out callers.
                    batch.erase(std::remove_if(batch.begin(),batch.end(),[](const JobPtr&j){
                        std::lock_guard<std::mutex> g(j->lock);
                        if(j->abandoned)return true;
                        if(!j->shadow&&Clock::now()>=j->enqueued+DEADLINE){
                            j->done=true;j->ok=false;j->ready.notify_one();return true;
                        }
                        return false;
                    }),batch.end());
                    if(!batch.empty()&&batch.front()->shadow){
                        // Preserve the exact size of a diagnostic wave or drop
                        // it as a whole; stale measurements must not train routing.
                        const auto now=Clock::now();
                        if(std::any_of(batch.begin(),batch.end(),[&](const JobPtr&j){return now-j->enqueued>SHADOW_MAX_AGE;})){
                            std::lock_guard<std::mutex> g(lock_);
                            for(const auto& j:batch)++stats_[j->kind].dropped;
                            batch.clear();
                        }
                    }
                    execute(batch);
                }
            }catch(...){
                // Wake queued CPU fallbacks for this kind, even if another kind runs next.
                if(!batch.empty())quarantine(batch.front()->kind);
                reject(batch);
            }
        }
        nr_cuda_release();
    }
public:
    ~Scheduler(){shutdown();}
    int mode() const{return mode_;}
    void configure_cpu_workers(int workers){
        if(workers<1)return;
        std::lock_guard<std::mutex> g(lock_);
        cpu_workers_=static_cast<unsigned>(workers);
    }
    int available(int kind){
        if(kind<0||kind>1)return 0;
        std::lock_guard<std::mutex> g(lock_);
        return healthy(kind)?1:0;
    }
    int observe(int kind,const double*input,int len,uint64_t state,const double*ref,int ref_len,uint64_t next,uint64_t cpu_us){
        if(mode_==0||!ref||!admissible(kind,input,len)||!valid_output(kind,ref_len))return 0;
        auto j=std::make_shared<Job>();j->kind=kind;j->shadow=true;j->profile=workload_profile(kind,input);
        j->input.assign(input,input+len);j->reference.assign(ref,ref+ref_len);
        j->state=state;j->ref_state=next;j->cpu_us=std::max(uint64_t(1),cpu_us);
        std::lock_guard<std::mutex> g(lock_);
        ++stats_[kind].observed;
        if(!enqueue(j)){++stats_[kind].dropped;return 0;}return 1;
    }
    int offer(int kind,const double*input,int len,uint64_t state,double*out,int capacity,int*length,uint64_t*next){
        if(mode_!=2||!out||!length||!next||!admissible(kind,input,len)||capacity<(kind==0?FACE_OUT:DM_OUT))return 0;
        JobPtr j;
        {
            std::lock_guard<std::mutex> g(lock_);
            ++stats_[kind].offered;
            // Periodic CPU reference sample even after qualification.
            if(!can_offer(kind,workload_profile(kind,input))||stats_[kind].offered%32==0){++stats_[kind].fallback;return 0;}
            j=std::make_shared<Job>();j->kind=kind;j->profile=workload_profile(kind,input);j->input.assign(input,input+len);j->state=state;
            j->result.reserve(kind==0?FACE_OUT:DM_OUT);
            if(!enqueue(j)){++stats_[kind].fallback;return 0;}
        }
        bool ok=false;
        {
            std::unique_lock<std::mutex> g(j->lock);
            if(!j->ready.wait_until(g,j->enqueued+DEADLINE,[&]{return j->done;}))j->abandoned=true;
            else ok=j->ok&&j->result.size()<=size_t(capacity);
        }
        // No publication after an intervening quarantine/pressure event.
        // Completed jobs are immutable, so the job mutex can stay released.
        std::lock_guard<std::mutex> g(lock_);
        if(ok&&healthy(kind)&&j->admission_epoch==pressure_epoch_){
            std::copy(j->result.begin(),j->result.end(),out);
            *length=int(j->result.size());*next=j->next;++stats_[kind].accepted;
            return 1;
        }
        ++stats_[kind].fallback;return 0;
    }
    int observe_wave(int kind,const double* input,const int* lengths,const uint64_t* states,
                     const double* refs,const int* ref_lengths,const uint64_t* ref_states,
                     const uint64_t* cpu_us,int count){
        if(mode_==0||kind<0||kind>1||count<1||count>batch_limit(kind)||
           !input||!lengths||!states||!refs||!ref_lengths||!ref_states||!cpu_us)return 0;
        const int in_stride=kind==0?FACE_IN:DM_IN,out_stride=kind==0?FACE_OUT:DM_OUT;
        std::vector<JobPtr> jobs;jobs.reserve(count);
        int dm_events=0;
        for(int i=0;i<count;++i){
            const double*p=input+size_t(i)*in_stride,*r=refs+size_t(i)*out_stride;
            if(!admissible(kind,p,lengths[i])||!valid_output(kind,ref_lengths[i]))return 0;
            // Never train a different packet-size bucket by splitting a wave.
            if(kind==1){dm_events+=int(p[1]);if(dm_events>DM_BATCH_EVENTS)return 0;}
            auto j=std::make_shared<Job>();j->kind=kind;j->shadow=true;j->profile=workload_profile(kind,p);
            j->input.assign(p,p+lengths[i]);j->reference.assign(r,r+ref_lengths[i]);
            j->state=states[i];j->ref_state=ref_states[i];j->cpu_us=std::max(uint64_t(1),cpu_us[i]);
            jobs.push_back(std::move(j));
        }
        std::lock_guard<std::mutex> g(lock_);
        stats_[kind].observed+=count;
        const uint64_t wave=next_wave_++;
        for(auto& j:jobs)j->wave=wave;
        if(!enqueue_many(jobs)){stats_[kind].dropped+=count;return 0;}
        return count;
    }
    int offer_wave(int kind,const double* input,const int* lengths,const uint64_t* states,int count,
                   double*out,int*out_lengths,uint64_t*next){
        if(kind<0||kind>1||count<1||count>batch_limit(kind)||!input||!lengths||!states||!out||!out_lengths||!next)return 0;
        // A zero length is the explicit per-slot CPU fallback. Never publish
        // output or RNG for a slot that has not passed the CUDA validator.
        std::fill_n(out_lengths,count,0);
        if(mode_!=2)return 0;
        const int in_stride=kind==0?FACE_IN:DM_IN,out_stride=kind==0?FACE_OUT:DM_OUT;
        int dm_events=0,profile=0;
        for(int i=0;i<count;++i){
            const double*p=input+size_t(i)*in_stride;
            if(!admissible(kind,p,lengths[i]))return 0;
            const int current=workload_profile(kind,p);
            profile=i==0?current:combine_profile(kind,profile,current);
            if(kind==1){dm_events+=int(p[1]);if(dm_events>DM_BATCH_EVENTS)return 0;}
        }
        std::vector<JobPtr> jobs;jobs.reserve(count);
        {
            std::lock_guard<std::mutex> g(lock_);
            auto& c=stats_[kind];c.offered+=count;++c.wave_attempts;
            if(!can_offer(kind,profile,true)||!profitable(kind,count,true,profile)||c.wave_attempts%8==0){c.fallback+=count;return 0;}
            const uint64_t wave=next_wave_++;
            for(int i=0;i<count;++i){
                const double*p=input+size_t(i)*in_stride;
                auto j=std::make_shared<Job>();j->kind=kind;j->profile=workload_profile(kind,p);j->input.assign(p,p+lengths[i]);j->state=states[i];j->wave=wave;
                j->result.reserve(out_stride);
                jobs.push_back(std::move(j));
            }
            if(!enqueue_many(jobs)){c.fallback+=count;return 0;}
        }
        // One absolute deadline for the entire wave, not N consecutive waits.
        const auto until=jobs.front()->enqueued+DEADLINE;
        std::array<bool,MAX_BATCH> ready{};
        for(int i=0;i<count;++i){
            const auto& j=jobs[i];
            std::unique_lock<std::mutex> g(j->lock);
            if(!j->ready.wait_until(g,until,[&]{return j->done;}))j->abandoned=true;
            else ready[i]=j->ok&&j->result.size()<=size_t(out_stride);
        }
        int accepted=0;
        std::lock_guard<std::mutex> g(lock_);
        if(healthy(kind)&&jobs.front()->admission_epoch==pressure_epoch_)for(int i=0;i<count;++i){
            if(!ready[i])continue;
            const auto&j=jobs[i];
            std::copy(j->result.begin(),j->result.end(),out+size_t(i)*out_stride);
            out_lengths[i]=int(j->result.size());next[i]=j->next;++accepted;
        }
        stats_[kind].accepted+=accepted;stats_[kind].fallback+=count-accepted;
        return accepted;
    }
    // Cancel only unlaunched candidates and diagnostics. In-flight GPU
    // jobs still own detached inputs; the final health gate rejects them.
    // No queue allocation, CUDA API, or GPU synchronization on the UI path.
    void cancel_pending_locked(int kind){
        for(auto it=queue_.begin();it!=queue_.end();){
            const auto&j=*it;
            if(kind>=0&&j->kind!=kind){++it;continue;}
            if(j->shadow)++stats_[j->kind].dropped;
            else complete(j,false);
            it=queue_.erase(it);
        }
    }
    void quarantine(int kind){
        if(kind<0||kind>1)return;
        std::lock_guard<std::mutex> g(lock_);
        stats_[kind].quarantine=true;
        cancel_pending_locked(kind);
        work_.notify_one();
    }
    void pressure(int busy){
        std::lock_guard<std::mutex> g(lock_);
        const bool next=busy!=0;
        if(next!=pressure_)++pressure_epoch_;
        pressure_=next;
        if(pressure_)cancel_pending_locked(-1);
        work_.notify_one();
    }
    int metrics(uint64_t*out,int count){
        if(!out||count<30)return 1;
        std::lock_guard<std::mutex> g(lock_);
        for(int i=0;i<2;++i){
            const auto& c=stats_[i];
            uint64_t row[]={c.observed,c.matched,c.mismatch,c.dropped,c.offered,c.accepted,c.fallback,
                c.batches,c.jobs,uint64_t(c.cpu_mean),uint64_t(c.gpu_mean),uint64_t(c.quarantine||unavailable_)};
            std::copy(row,row+12,out+i*12);
        }
        out[24]=queue_.size();out[25]=pressure_;
        std::copy(memory_.begin(),memory_.end(),out+26);return 0;
    }
    void shutdown(){
        std::deque<JobPtr> pending;
        {
            std::lock_guard<std::mutex> g(lock_);
            if(stopping_)return;
            stopping_=true;pending.swap(queue_);work_.notify_all();
        }
        for(const auto&j:pending)if(!j->shadow)complete(j,false);
        if(worker_.joinable())worker_.join();
    }
};
Scheduler& scheduler(){static Scheduler instance;return instance;}
}
extern "C" int nr_hybrid_mode(){return scheduler().mode();}
extern "C" void nr_hybrid_configure_cpu_workers(int workers){scheduler().configure_cpu_workers(workers);}
extern "C" int nr_hybrid_available(int kind){return scheduler().available(kind);}
extern "C" int nr_hybrid_observe(int k,const double*p,int n,uint64_t s,const double*r,int m,uint64_t t,uint64_t us){
    try{return scheduler().observe(k,p,n,s,r,m,t,us);}catch(...){return 0;}
}
extern "C" int nr_hybrid_offer(int k,const double*p,int n,uint64_t s,double*out,int cap,int*len,uint64_t*next){
    try{return scheduler().offer(k,p,n,s,out,cap,len,next);}catch(...){return 0;}
}
extern "C" void nr_hybrid_pressure(int busy){scheduler().pressure(busy);}
extern "C" int nr_hybrid_metrics(uint64_t*out,int n){return scheduler().metrics(out,n);}
extern "C" void nr_hybrid_shutdown(){scheduler().shutdown();}

extern "C" int nr_hybrid_observe_wave(int k,const double*p,const int*n,const uint64_t*s,const double*r,const int*m,const uint64_t*t,const uint64_t*us,int count){
    try{return scheduler().observe_wave(k,p,n,s,r,m,t,us,count);}catch(...){return 0;}
}
extern "C" int nr_hybrid_offer_wave(int k,const double*p,const int*n,const uint64_t*s,int count,double*out,int*len,uint64_t*next){
    try{return scheduler().offer_wave(k,p,n,s,count,out,len,next);}catch(...){if(len&&count>0&&count<=MAX_BATCH)std::fill_n(len,count,0);return 0;}
}
extern "C" void nr_hybrid_quarantine(int kind){scheduler().quarantine(kind);}
