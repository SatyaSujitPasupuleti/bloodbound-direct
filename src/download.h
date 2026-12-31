// Native dialogs, file operations and transport. Blood selects and validates providers.
#include <errno.h>
#ifdef __APPLE__
int room_draft_result(void);
int room_draft(const char *,const char *,const char *,uint64_t);
int room_panel(int,const char *,char *,size_t);
int room_open(const char *,int);
#elif defined(_WIN32)
#include <direct.h>
#include <io.h>
#include <shellapi.h>
static int room_open(const char *p,int browser){
    return (INT_PTR)ShellExecuteA(NULL,"open",p,NULL,NULL,SW_SHOWNORMAL)>32;
}
#else
#include <spawn.h>
#include <sys/wait.h>
extern char **environ;
static int room_open(const char *p,int browser){
    pid_t pid;
    char *args[]={"xdg-open",(char *)p,NULL};
    if(posix_spawnp(&pid,"xdg-open",NULL,NULL,args,environ))return 0;
    waitpid(pid,NULL,WNOHANG);
    return 1;
}
#endif
static char selection[4096],destination[4096];
static int manual;
static int folder_ok(const char *s,int create){
    if(!s[0]||strpbrk(s,"\r\n\t"))return 0;
#ifdef _WIN32
    if(strlen(s)<3||s[1]!=':'||(s[2]!='/'&&s[2]!='\\'))return 0;
    if(create&&_mkdir(s)&&errno!=EEXIST)return 0;
    DWORD attr=GetFileAttributesA(s);
    return attr!=INVALID_FILE_ATTRIBUTES&&(attr&FILE_ATTRIBUTE_DIRECTORY)&&!_access(s,2);
#else
    if(s[0]!='/')return 0;
    if(create&&mkdir(s,0700)&&errno!=EEXIST)return 0;
    struct stat st;
    return !stat(s,&st)&&S_ISDIR(st.st_mode)&&!access(s,W_OK|X_OK);
#endif
}
static int prepare(char *folder,char *title){
    size_t n=strlen(title);
    if(!n||n>200||strpbrk(title,"/\\")||title[0]=='.')return 0;
    manual=!folder_ok(folder,0);
    if(!manual){
        if(strlen(folder)>=sizeof destination-256)return 0;
        snprintf(destination,sizeof destination,"%s/%s",folder,title);
        return 1;
    }
#ifdef __APPLE__
    if(getenv("BLOODBOUND_PROFILE_TEST"))return 0;
    char name[240];
    snprintf(name,sizeof name,"%s.epub",title);
    return room_panel(32,name,destination,sizeof destination);
#else
    return 2;
#endif
}
// Atomically publish a closed sibling file without replacing an existing name.
static int publish_new(char *source){
    char *target=strchr(source,9);
    if(!target)return 0;
    *target++=0;
#ifdef _WIN32
    wchar_t from[8192],to[8192];
    if(!MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,source,-1,from,8192)||
       !MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,target,-1,to,8192))return 0;
    if(MoveFileW(from,to))return 1;
    DWORD error=GetLastError();
    return error==ERROR_ALREADY_EXISTS||error==ERROR_FILE_EXISTS?2:0;
#else
    if(!link(source,target))return 1;
    return errno==EEXIST?2:0;
#endif
}
static size_t download_read(uint64_t mode,uint8_t *out,size_t cap){
    if(mode==35){
        if(epub_status!=2||epub.length>cap)return 0;
        memcpy(out,epub.data,epub.length);
        return epub.length;
    }
    const char *p=mode==36?destination:selection;
    size_t n=strlen(p);
    if(n>cap)return 0;
    memcpy(out,p,n);return n;
}
static uint64_t download_action(uint64_t op,uint64_t arg,const uint8_t *data,size_t n){
    if(getenv("BLOODBOUND_TEST")||n>=(op==41?32768:16384)||(n&&memchr(data,0,n)))return 0;
    char text[32768];
    if(n)memcpy(text,data,n);
    text[n]=0;
#ifdef __APPLE__
    if(op==46)return room_draft_result();
#endif
    if(op==45){
#ifdef __APPLE__
        if(getenv("BLOODBOUND_PROFILE_TEST"))return 0;
        return room_panel(43,text,selection,sizeof selection);
#else
        return 2;
#endif
    }
    if(op==44){
#ifdef __APPLE__
        if(getenv("BLOODBOUND_PROFILE_TEST"))return 0;
        char *path=strchr(text,9);if(!path)return 0;*path++=0;
        char *subject=strchr(path,9);if(!subject)return 0;*subject++=0;
        return room_draft(path,text,subject,arg);
#else
        return 0;
#endif
    }
    if(op==30||op==31){
#ifdef __APPLE__
        if(!getenv("BLOODBOUND_PROFILE_TEST"))return room_panel((int)op,"",selection,sizeof selection);
#endif
        return 2;
    }
    if(op==32){
        char *title=strchr(text,'\t');
        if(!title||epub_status)return 0;
        *title++=0;
        return prepare(text,title);
    }
    if(op==33){
        if(epub_status||!destination[0]||strncmp(text,"https://",8))return 0;
        if(!begin_job(&epub,text)){stop_job(&epub);return 0;}
        epub_status=1;
        return 1;
    }
    if(op==34)return epub_status==2?epub.length+3:epub_status;
    if(op==36)return manual;
    if(op==61)return publish_new(text);
    if(op==37){stop_job(&epub);epub_status=0;destination[0]=0;return 1;}
    if(op==38){
#ifndef __APPLE__
        if(arg==1){char *p=strrchr(text,47);if(!p)return 0;*p=0;}
#endif
        return room_open(text,0);
    }
    if(op==41)return !strncmp(text,"https://",8)&&room_open(text,1);
    if(op==40)return folder_ok(text,arg==1);
    return 0;
}
