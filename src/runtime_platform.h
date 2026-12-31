#ifdef _WIN32
#include <wincred.h>
#include <wchar.h>
static wchar_t rt_account_name[]=L"Bloodbound Direct/Runtime/v1";
static int rt_room_credentials(const char *host,char *email,size_t en,char *password,size_t pn) {
    wchar_t message[512],user[CREDUI_MAX_USERNAME_LENGTH+1]={0},pass[CREDUI_MAX_PASSWORD_LENGTH+1]={0};
    swprintf(message,512,L"Sign in to %hs only if you recognize this host. Only the session will be saved.",host);
    CREDUI_INFOW ui={sizeof ui,GetActiveWindow(),message,L"Bloodbound Direct",NULL};
    BOOL store=FALSE;
    DWORD result=CredUIPromptForCredentialsW(&ui,rt_account_name,NULL,0,user,CREDUI_MAX_USERNAME_LENGTH+1,
        pass,CREDUI_MAX_PASSWORD_LENGTH+1,&store,CREDUI_FLAGS_GENERIC_CREDENTIALS|CREDUI_FLAGS_ALWAYS_SHOW_UI|CREDUI_FLAGS_DO_NOT_PERSIST);
    int ok=result==NO_ERROR&&*user&&*pass&&
        WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,user,-1,email,(int)en,NULL,NULL)>0&&
        WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,pass,-1,password,(int)pn,NULL,NULL)>0;
    rt_erase(pass,sizeof pass);rt_erase(user,sizeof user);
    return ok;
}
static int rt_scoped_keychain(const char *service,const char *identity,int op,char *buf,size_t len) {
    wchar_t rt_account_name[160];
    int count=swprintf(rt_account_name,160,L"%hs%hs",service,identity);
    if(count<=0||count>=160)return 0;
    if(op==59)return CredDeleteW(rt_account_name,CRED_TYPE_GENERIC,0)||GetLastError()==ERROR_NOT_FOUND;
    if(op==58){
        PCREDENTIALW value=NULL;
        if(!CredReadW(rt_account_name,CRED_TYPE_GENERIC,0,&value))return 0;
        size_t n=value->CredentialBlobSize;
        int ok=n&&n<len&&!memchr(value->CredentialBlob,0,n);
        if(ok){memcpy(buf,value->CredentialBlob,n);buf[n]=0;}
        CredFree(value);return ok;
    }
    CREDENTIALW value={0};
    value.Type=CRED_TYPE_GENERIC;value.TargetName=rt_account_name;value.UserName=L"active";
    value.CredentialBlob=(LPBYTE)buf;value.CredentialBlobSize=(DWORD)strlen(buf);
    value.Persist=CRED_PERSIST_LOCAL_MACHINE;
    return CredWriteW(&value,0);
}
#else
#include <errno.h>
#include <sys/socket.h>
#include <spawn.h>
#include <sys/wait.h>
extern char **environ;
// Secrets go through private descriptors, never command arguments or environment.
static int rt_helper(char *const argv[],const char *in,char *out,size_t cap) {
    int fd[2],status=0;
    if(socketpair(AF_UNIX,SOCK_STREAM|SOCK_CLOEXEC,0,fd))return 0;
    posix_spawn_file_actions_t actions;
    if(posix_spawn_file_actions_init(&actions)){close(fd[0]);close(fd[1]);return 0;}
    pid_t pid;
    int error=posix_spawn_file_actions_adddup2(&actions,fd[1],STDIN_FILENO)||
        posix_spawn_file_actions_adddup2(&actions,fd[1],STDOUT_FILENO)||
        posix_spawn(&pid,argv[0],&actions,NULL,argv,environ);
    posix_spawn_file_actions_destroy(&actions);
    close(fd[1]);
    if(error){close(fd[0]);return 0;}
    if(in&&send(fd[0],in,strlen(in),MSG_NOSIGNAL)!=(ssize_t)strlen(in))error=1;
    shutdown(fd[0],SHUT_WR);
    size_t used=0;
    while(used<cap-1){
        ssize_t n=read(fd[0],out+used,cap-1-used);
        if(n<0&&errno==EINTR)continue;
        if(n<0)error=1;
        if(n<=0)break;
        used+=(size_t)n;
    }
    close(fd[0]);
    while(waitpid(pid,&status,0)<0)if(errno!=EINTR)return 0;
    if(error||used>=cap-1||!WIFEXITED(status)||WEXITSTATUS(status)!=0||memchr(out,0,used))return 0;
    if(used&&out[used-1]=='\n')used--;
    out[used]=0;
    return 1;
}
static int rt_room_credentials(const char *host,char *email,size_t en,char *password,size_t pn){
    char prompt[512],result[5000]={0};
    snprintf(prompt,sizeof prompt,"--text=Sign in to %s only if you recognize this host. Only the session will be saved.",host);
    char *args[]={"/usr/bin/zenity","--forms","--title=Bloodbound Direct",prompt,"--add-entry=Email","--add-password=Password","--separator=\t","--ok-label=Sign in",NULL};
    int ok=rt_helper(args,NULL,result,sizeof result);
    char *sep=strchr(result,'\t');
    ok=ok&&sep&&sep!=result&&sep[1]&&(size_t)(sep-result)<en&&strlen(sep+1)<pn;
    if(ok){*sep=0;strcpy(email,result);strcpy(password,sep+1);}
    rt_erase(result,sizeof result);
    return ok;
}
static int rt_scoped_keychain(const char *service,const char *identity,int op,char *buf,size_t len){
    char *tool="/usr/bin/secret-tool";
    char *args[]={tool,op==58?"lookup":"clear","service",(char*)service,"account",(char*)identity,NULL};
    char *store[]={tool,"store","--label=Bloodbound Direct account","service",(char*)service,"account",(char*)identity,NULL};
    char out[128]={0};
    if(op==58)return rt_helper(args,NULL,buf,len);
    // Distinguish a missing optional helper from an actual vault failure.
    if(op==59 && access(tool,F_OK)<0 && errno==ENOENT)return 2;
    if(op==59)return rt_helper(args,NULL,out,sizeof out);
    return rt_helper(store,buf,out,sizeof out);
}
#endif
