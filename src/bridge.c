#include <stdio.h>
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#include <winsock2.h>
#include <windows.h>
#else
#include <unistd.h>
#include <sys/stat.h>
#include <sys/file.h>
#include <fcntl.h>
#endif
#include "font.h"
#include "network.h"
#include "runtime.h"
#include "account.h"
#include "download.h"
static int profile(char *path,size_t n) {
#ifdef _WIN32
    const char *home=getenv("LOCALAPPDATA");
#else
    const char *home=getenv("HOME");
#endif
    if(!home||!*home||getenv("BLOODBOUND_TEST")) return 0;
    return snprintf(path,n,"%s/.bloodbound-room.tsv",home)>0 && strlen(home)+40<n;
}
// Hold a stable sibling lock while Blood compares and replaces the profile.
#ifdef _WIN32
static HANDLE held=INVALID_HANDLE_VALUE;
#else
static int held=-1;
#endif
static int profile_lock(void){
    char path[4096],lock[4096];
    if(!profile(path,sizeof path))return 0;
    int n=snprintf(lock,sizeof lock,"%s.lock",path);
    if(n<0 || (size_t)n>=sizeof lock)return 0;
#ifdef _WIN32
    HANDLE handle=CreateFileA(lock,GENERIC_WRITE,0,NULL,OPEN_ALWAYS,FILE_FLAG_OPEN_REPARSE_POINT,NULL);
    if(handle==INVALID_HANDLE_VALUE)return GetLastError()==ERROR_SHARING_VIOLATION?2:0;
#else
    int handle=open(lock,O_CREAT|O_WRONLY|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK,0600);
    if(handle<0)return 0;
    struct stat st;
    if(fstat(handle,&st)!=0 || !S_ISREG(st.st_mode)){close(handle);return 0;}
    if(flock(handle,LOCK_EX|LOCK_NB)!=0){
        int result=errno==EWOULDBLOCK?2:0;
        close(handle);
        return result;
    }
#endif
    held=handle;
    return 1;
}
static void release_profile(void){
#ifdef _WIN32
    if(held!=INVALID_HANDLE_VALUE)CloseHandle(held);held=INVALID_HANDLE_VALUE;
#else
    if(held>=0)close(held);held=-1;
#endif
}

#ifdef __APPLE__
extern int room_store(int,const uint8_t*,size_t);
extern size_t room_store_read(uint8_t*,size_t);
#endif
uint64_t room_read(uint64_t mode,uint64_t index,uint8_t *out,uint64_t cap){
    char path[4096];
    if(mode==41&&getenv("BLOODBOUND_PROFILE_TEST")){
        if(!profile(path,sizeof path))return 0;
        char *slash=strrchr(path,47);if(!slash)return 0;strcpy(slash,"/Book Tests");
        size_t count=strlen(path);if(count>cap)return 0;memcpy(out,path,count);return count;
    }
    if(mode==73){
        if(repo_job.handle)return 0;
        size_t n=repo_job.length;
        if(n>cap)n=0;
        if(n)memcpy(out,repo_job.data,n);
        stop_job(&repo_job);
        return n;
    }
#ifdef __APPLE__
    if(mode==90)return room_store_read(out,cap);
#endif
    if(mode==80)return rt_account_read(out,cap);
    if(mode==50)return account_read(out,cap);
    if(mode>=30)return download_read(mode,out,cap);
    if(mode>=10)return online_read(mode,index,out,cap);
    if(mode==0) strcpy(path,"data/catalog.tsv");
    else if(mode==2) strcpy(path,"data/catalog.json");
    else if(mode==3){
        if(!profile(path,sizeof path)||strlen(path)>cap)return 0;
        memcpy(out,path,strlen(path));return strlen(path);
    }
    else snprintf(path,sizeof path,"data/%llu-%llu",(unsigned long long)index,(unsigned long long)mode);
    FILE *f=fopen(path,"rb");
    if(!f)return 0;
    size_t n=fread(out,1,cap,f);
    int complete=fgetc(f)==EOF && !ferror(f);
    if(fclose(f)!=0 || !complete)return 0;
    return n;
}
uint64_t room_action(uint64_t op,uint64_t arg,const uint8_t *data,uint64_t size){
#ifdef __APPLE__
    if(op>=90&&op<=92){
        if(getenv("BLOODBOUND_TEST")||getenv("BLOODBOUND_PROFILE_TEST"))return 0;
        return room_store((int)op,data,size);
    }
    if(op==63){extern int room_reduce_motion(void); return room_reduce_motion();}
#elif defined(_WIN32)
    if(op==63){BOOL enabled=TRUE; return SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION,0,&enabled,0) && !enabled;}
#else
    if(op==63)return 0;
#endif
    char path[4096];
    if(op==73){
        const char prefix[]="https://raw.githubusercontent.com/";
        if(getenv("BLOODBOUND_TEST") || getenv("BLOODBOUND_PROFILE_TEST") ||
           size>=sizeof path || size<sizeof prefix || memcmp(data,prefix,sizeof prefix-1))return 0;
        memcpy(path,data,size);
        path[size]=0;
        stop_job(&repo_job);
        if(begin_job(&repo_job,path))return 1;
        stop_job(&repo_job);
        return 0;
    }
    if(op==74)return !repo_job.handle;
    if(op==75){stop_job(&repo_job);return 1;}
    if(op==64 || op==66)return start_cover(op==64 ? &priority_jacket : &jacket,data,size);
    if(op==69){
        Transfer *job=cover_lane(arg);
        return job->handle?0:job->redirect[0]?2:1;
    }
    if(op==68){
        snprintf(path,sizeof path,"data/%llu-6",(unsigned long long)arg);
        FILE *cover=fopen(path,"rb");
        if(!cover)return 0;
        fclose(cover);
        return 1;
    }
#ifdef __APPLE__
    if(op==62)return 1;
#else
    if(op==62)return 0;
#endif
    if(op==78)return bind_runtime(arg,data,size);
    if(op>=80&&op<=89)return rt_account_action(op-30,arg,data,size);
    if(op==76)return account_select(arg);
    if(op>=50&&op<=59)return account_action(op,arg,data,size);
    if(op>=30)return download_action(op,arg,data,size);
    if(op==10)return start_search(data,size);
    if(op==13)return millis();
    if(op==11)return pump();
    if(op==12){
#ifdef _WIN32
        Sleep(25);
#else
        struct timespec duration={0,25000000};nanosleep(&duration,NULL);
#endif
        return 0;
    }
    if(op==0)return getenv("BLOODBOUND_TEST")!=NULL;
    if(op==2)return getenv("BLOODBOUND_PROFILE_TEST")!=NULL;
    if(op==4)return profile_lock();
    if(op==5){release_profile();return 1;}
    return 0;
}
