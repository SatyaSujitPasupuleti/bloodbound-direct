// One replaceable search and separate visible and background cover transfers. Pump from the window loop.
#ifdef _WIN32
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#else
#include <arpa/inet.h>
#include <sys/socket.h>
#endif
#include <curl/curl.h>
#include <time.h>
#define LIMIT 1100000
typedef struct {
    CURL *handle;
    unsigned char *data;
    size_t length;
    char redirect[4096];
} Transfer;
static Transfer search_job, jacket, priority_jacket, epub, account_job, repo_job;
static long account_status;
static int epub_status;
static CURLM *multi;
static int ready;
static uint64_t millis(void) {
#ifdef _WIN32
    return GetTickCount64();
#else
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC,&t);
    return (uint64_t)t.tv_sec*1000+t.tv_nsec/1000000;
#endif
}
static size_t collect(char *p,size_t size,size_t count,void *ctx) {
    Transfer *t=ctx;
    size_t n=size*count;
    if(n>(t==&epub ? 64000000 : t==&repo_job ? 512000 : LIMIT)-t->length)return 0;
    unsigned char *buf=realloc(t->data,t->length+n);
    if(!buf)return 0;
    t->data=buf;
    memcpy(buf+t->length,p,n);
    t->length+=n;
    return n;
}
static void stop_job(Transfer *t) {
    if(t->handle){
        curl_multi_remove_handle(multi,t->handle);
        curl_easy_cleanup(t->handle);
    }
    free(t->data);
    memset(t,0,sizeof *t);
}
// Check the actual address chosen by curl, including DNS retries. Use a
// fresh direct connection so an unrelated connection cannot bypass this check.
static curl_socket_t public_socket(void *ctx,curlsocktype purpose,struct curl_sockaddr *addr){
    (void)ctx;
    if(purpose!=CURLSOCKTYPE_IPCXN)return CURL_SOCKET_BAD;
    const unsigned char *p;
    if(addr->family==AF_INET){
        p=(const unsigned char *)&((struct sockaddr_in *)&addr->addr)->sin_addr;
        if(!p[0]||p[0]==10||p[0]==127||p[0]>=224||
           (p[0]==100&&p[1]>=64&&p[1]<128)||(p[0]==169&&p[1]==254)||
           (p[0]==172&&p[1]>=16&&p[1]<=31)||(p[0]==192&&((p[1]==0&&(p[2]==0||p[2]==2))||p[1]==168||(p[1]==88&&p[2]==99)))||
           (p[0]==198&&(p[1]==18||p[1]==19||(p[1]==51&&p[2]==100)))||
           (p[0]==203&&p[1]==0&&p[2]==113))return CURL_SOCKET_BAD;
    }else if(addr->family==AF_INET6){
        p=(const unsigned char *)&((struct sockaddr_in6 *)&addr->addr)->sin6_addr;
        if((p[0]&0xe0)!=0x20||(p[0]==0x20&&(p[1]==2||
            (p[1]==1&&((p[2]==0&&p[3]==0)||(p[2]==13&&p[3]==184))))))return CURL_SOCKET_BAD;
    }else return CURL_SOCKET_BAD;
    return socket(addr->family,addr->socktype,addr->protocol);
}
static int begin_job(Transfer *t,const char *url) {
    if(!multi)multi=curl_multi_init();
    CURL *c=t->handle=curl_easy_init();
    if(!multi||!c)return 0;
#ifdef _WIN32
    // The standalone Windows curl build has no default CA file. Only load
    // a bundled Mozilla trust store next to the executable, never from CWD.
    char bundle[4096];
    DWORD len=GetModuleFileNameA(NULL,bundle,sizeof bundle);
    if(len && len<sizeof bundle){
        char *name=strrchr(bundle,'\\');
        if(name && (size_t)(name-bundle)+sizeof "\\curl-ca-bundle.crt"<=sizeof bundle){
            strcpy(name+1,"curl-ca-bundle.crt");
            if(GetFileAttributesA(bundle)!=INVALID_FILE_ATTRIBUTES)
                curl_easy_setopt(c,CURLOPT_CAINFO,bundle);
        }
    }
#endif
    if((t==&account_job||t==&epub) &&
       (curl_easy_setopt(c,CURLOPT_PROXY,"")||curl_easy_setopt(c,CURLOPT_FRESH_CONNECT,1L)||
        curl_easy_setopt(c,CURLOPT_OPENSOCKETFUNCTION,public_socket)))return 0;
    curl_easy_setopt(c,CURLOPT_URL,url);
    curl_easy_setopt(c,CURLOPT_NOSIGNAL,1L);
    // Decode HTTP content coding before the bounded EPUB collector.
    if(t==&epub && curl_easy_setopt(c,CURLOPT_ACCEPT_ENCODING,"gzip, deflate"))return 0;
    curl_easy_setopt(c,CURLOPT_TIMEOUT,t==&epub?90L:12L);
    curl_easy_setopt(c,CURLOPT_USERAGENT,"BloodboundReadingRoom/0.1");
    curl_easy_setopt(c,CURLOPT_WRITEFUNCTION,collect);
    curl_easy_setopt(c,CURLOPT_WRITEDATA,t);
    curl_easy_setopt(c,CURLOPT_PRIVATE,t);
    return curl_multi_add_handle(multi,c)==CURLM_OK;
}
static int start_search(const uint8_t *q,size_t n) {
    stop_job(&search_job);
    ready=0;
    char url[4096];
    const char origin[]="https://openlibrary.org/";
    if(n<sizeof origin||n>=sizeof url||getenv("BLOODBOUND_TEST")||
       memcmp(q,origin,sizeof origin-1)||memchr(q,0,n))return 0;
    memcpy(url,q,n);url[n]=0;
    if(begin_job(&search_job,url))return 1;
    stop_job(&search_job);return 0;
}
static int pump(void) {
    if(!multi)return ready;
    int active,left,changed=0;
    curl_multi_perform(multi,&active);
    CURLMsg *m;
    while((m=curl_multi_info_read(multi,&left))){
        if(m->msg!=CURLMSG_DONE)continue;
        Transfer *t=NULL;
        long status=0;
        curl_easy_getinfo(m->easy_handle,CURLINFO_PRIVATE,&t);
        curl_easy_getinfo(m->easy_handle,CURLINFO_RESPONSE_CODE,&status);
        int success=m->data.result==CURLE_OK;
        if(success&&(t==&jacket||t==&priority_jacket)&&status>=300&&status<400){
            char *url=NULL;
            curl_easy_getinfo(t->handle,CURLINFO_REDIRECT_URL,&url);
            if(url&&strlen(url)<sizeof t->redirect)strcpy(t->redirect,url);
        }
        curl_multi_remove_handle(multi,t->handle);
        curl_easy_cleanup(t->handle);
        t->handle=NULL;
        if(t==&account_job){account_status=success&&status?status:599;continue;}
        if(!success||status!=200)t->length=0;
        if(t==&epub)epub_status=t->length?2:3;
        else if(t==&search_job)ready=1;
        else if(t!=&repo_job)changed=2;
    }
    return ready|changed;
}
static Transfer *cover_lane(uint64_t mode) {
    return mode==11 ? &priority_jacket : &jacket;
}
static int start_cover(Transfer *job,const uint8_t *data,size_t size) {
    char url[4096];
    int redirect=size>8 && size==strlen(job->redirect) && !memcmp(data,job->redirect,size) &&
                 !memcmp(data,"https://",8);
    stop_job(job);
    if(getenv("BLOODBOUND_TEST") || size>=sizeof url)return 0;
    memcpy(url,data,size);
    url[size]=0;
    if(!redirect && strncmp(url,"https://covers.openlibrary.org/",strlen("https://covers.openlibrary.org/")) &&
       strncmp(url,"https://www.gutenberg.org/",strlen("https://www.gutenberg.org/")))return 0;
    if(begin_job(job,url))return 1;
    stop_job(job);
    return 0;
}
static size_t online_read(uint64_t mode,uint64_t id,uint8_t *out,size_t cap) {
    if(mode==13||mode==14){
        const char *url=cover_lane(mode-2)->redirect;
        size_t n=strlen(url);
        if(n>cap)return 0;
        memcpy(out,url,n);return n;
    }
    if(mode<10 || mode>12)return 0;
    Transfer *job=mode==10 ? &search_job : cover_lane(mode);
    if(job->handle)return 0;
    size_t n=job->length;
    if(n>cap)n=0;
    if(n)memcpy(out,job->data,n);
    stop_job(job);
    if(mode==10)ready=0;
    return n;
}
