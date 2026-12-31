// Transport accepts fixed API operations, never an arbitrary credential destination.
#include <ctype.h>
// Slots cache only the active installation. The exact canonical descriptor
// and import origin are also checked before restoring any saved token.
typedef struct { char identity[8192],cookie[2400]; unsigned site; } RuntimeSession;
static RuntimeSession runtime_sessions[32], *rt_current;
static char descriptor[8192], *rt_cfg[33], *rt_sites[3];
#define rt_session_cookie rt_current->cookie
#define rt_session_site rt_current->site
static struct curl_slist *rt_account_headers;
static void rt_erase(void *ptr,size_t n){volatile unsigned char *p=ptr;while(n--)*p++=0;}
#ifdef __APPLE__
int rt_room_credentials(const char *,char *,size_t,char *,size_t);
int rt_scoped_keychain(const char*,const char*,int,char *,size_t);
#else
#include "runtime_platform.h"
#endif
// Catalog data can select only a validated account ID in the runtime service.
// Custom services are available only to locally compiled adapters.
static int rt_room_keychain(const char *identity,int op,char *buf,size_t len){
#ifdef _WIN32
    return rt_scoped_keychain("Bloodbound Direct/Runtime/v1/",identity,op,buf,len);
#else
    return rt_scoped_keychain("local.bloodbound.direct.runtime.v1",identity,op,buf,len);
#endif
}
static int bind_runtime(uint64_t slot,const uint8_t *data,size_t n){
    if(slot>=32||!n||n>=sizeof descriptor||memchr(data,0,n))return 0;
    memcpy(descriptor,data,n);descriptor[n]=0;
    char *p=descriptor;
    for(unsigned i=0;i<33;i++){
        p=strchr(p,'\t');if(!p)return 0;
        *p++=0;rt_cfg[i]=p;
    }
    if(strchr(p,'\t'))return 0;
    p=rt_cfg[3];
    for(unsigned i=0;i<3;i++){
        rt_sites[i]=p;
        if(p){p=strchr(p,' ');if(p)*p++=0;}
    }
    rt_current=&runtime_sessions[slot];
    if(strlen(rt_current->identity)!=n||memcmp(rt_current->identity,data,n)){
        rt_erase(rt_current,sizeof *rt_current);
        memcpy(rt_current->identity,data,n);
        // Removing an earlier source can change this one's slot. Move the
        // session so disconnect cannot leave an unlocked copy in the old slot.
        for(size_t i=0;i<32;i++){
            RuntimeSession *old=&runtime_sessions[i];
            if(old!=rt_current && !strcmp(old->identity,rt_current->identity)){
                *rt_current=*old;
                rt_erase(old,sizeof *old);
                break;
            }
        }
    }
    return 1;
}
static void rt_account_stop(void){
    if(account_job.data)rt_erase(account_job.data,account_job.length);
    stop_job(&account_job);account_status=0;
    curl_slist_free_all(rt_account_headers);rt_account_headers=NULL;
}
static size_t rt_account_read(uint8_t *out,size_t cap){
    size_t n=account_job.length;
    if(n>cap||!account_status)n=0;
    if(n)memcpy(out,account_job.data,n);
    rt_account_stop();return n;
}
static unsigned rt_apply_session(char *record){
    if(record[0]<'1'||record[0]>'3'||record[1]!='\t')return 0;
    char *id=record+2,*token=strchr(id,'\t');
    if(!token||token==id||token-id>20||*id=='0')return 0;
    if(!rt_sites[record[0]-'1'])return 0;
    *token++=0;
    if(!*token||strlen(token)>2048||strspn(id,"0123456789")!=strlen(id)||
       strspn(token,"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._~+/=-")!=strlen(token))return 0;
    snprintf(rt_session_cookie,sizeof rt_session_cookie,"%s; %s=%s; %s=%s",rt_cfg[10],rt_cfg[11],id,rt_cfg[12],token);
    token[-1]='\t';
    rt_session_site=record[0]-'0';return rt_session_site;
}
static int rt_account_start(unsigned op,unsigned site,char *arg){
    if(!site||site>3||account_job.handle||account_status)return 0;
    if(op>=53&&rt_session_site!=site)return 0;
    char url[1024],form[20000]="",email[512]="",password[4096]="";
    if(!rt_sites[site-1])return 0;
    char *body=strchr(arg,'\t');
    if(!body||arg[0]!='/')return 0;
    *body++=0;
    if(strlen(arg)>520||strspn(arg,"/abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")!=strlen(arg))return 0;
    snprintf(url,sizeof url,"https://%s%s",rt_sites[site-1],arg);
    if(op==50||op==53){
        if(!*body||strlen(body)>=sizeof form)return 0;
        strcpy(form,body);
    }else if(*body)return 0;
    if(op==52){
        if(strcmp(arg,rt_cfg[7]))return 0;
        int confirmed=rt_room_credentials(rt_sites[site-1],email,sizeof email,password,sizeof password);
        char *a=confirmed?curl_easy_escape(NULL,email,0):NULL,*b=confirmed?curl_easy_escape(NULL,password,0):NULL;
        if(a&&b)snprintf(form,sizeof form,"%s=%s&%s=%s",rt_cfg[8],a,rt_cfg[9],b);
        rt_erase(password,sizeof password);rt_erase(email,sizeof email);
        if(b)rt_erase(b,strlen(b));
        curl_free(a);curl_free(b);
        if(!*form)return 0;
    }
    int ok=begin_job(&account_job,url);
    if(ok){
        CURL *c=account_job.handle;
        rt_account_headers=curl_slist_append(NULL,"Accept: application/json");
        ok=rt_account_headers&&!curl_easy_setopt(c,CURLOPT_HTTPHEADER,rt_account_headers)&&
           !curl_easy_setopt(c,CURLOPT_TIMEOUT,op<=51?6L:25L);
        if(*form)ok=ok&&!curl_easy_setopt(c,CURLOPT_COPYPOSTFIELDS,form);
        if(op>=52)ok=ok&&!curl_easy_setopt(c,CURLOPT_COOKIE,op==52?rt_cfg[10]:rt_session_cookie);
    }
    rt_erase(form,sizeof form);
    if(!ok)rt_account_stop();
    return ok;
}
static uint64_t rt_account_action(uint64_t op,uint64_t site,const uint8_t *data,size_t n){
    if(!rt_current)return 0;
    if(getenv("BLOODBOUND_TEST")||getenv("BLOODBOUND_PROFILE_TEST"))return 0;
    if(op==56)return account_status;
    if(op==57){
        rt_account_stop();
        if(site==1){rt_erase(rt_session_cookie,sizeof rt_session_cookie);rt_session_site=0;}
        return 1;
    }
    if(op==59){
        rt_account_stop();rt_erase(rt_session_cookie,sizeof rt_session_cookie);rt_session_site=0;
        return rt_room_keychain(rt_cfg[1],59,NULL,0);
    }
    char text[16384]={0};
    if(n>=sizeof text||(n&&memchr(data,0,n)))return 0;
    if(n)memcpy(text,data,n);
    unsigned result=0;
    if(op==58){
        if(rt_session_site)result=rt_session_site;
        else if(rt_room_keychain(rt_cfg[1],58,text,sizeof text)){
            size_t len=strlen(rt_current->identity);
            if(strlen(text)>len && !memcmp(text,rt_current->identity,len) && text[len]=='|')
                result=rt_apply_session(text+len+1);
        }
    } else if(op==55){
        if(n<2200&&rt_apply_session(text)){
            size_t len=strlen(rt_current->identity);
            memmove(text+len+1,text,n+1);memcpy(text,rt_current->identity,len);text[len]='|';
            result=rt_room_keychain(rt_cfg[1],55,text,len+n+2)?1:2;
        }
    } else if(op>=50&&op<=54&&site>=1&&site<=3)result=rt_account_start(op,site,text);
    rt_erase(text,sizeof text);
    return result;
}

#undef rt_session_cookie
#undef rt_session_site
