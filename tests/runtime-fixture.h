// Compiled into BloodRuntime only. No transfer is pumped or prompt opened.
static unsigned calls,clear_result=1;
static char vault[12000];
static int fake_store(const char *id,int op,char *buf,size_t n){
    if(op==59){if(clear_result==1)vault[0]=0;return clear_result;}
    if(op==55){if(strlen(buf)>=sizeof vault)abort();strcpy(vault,buf);return 1;}
    if(!*vault||strlen(vault)>=n)return 0;
    strcpy(buf,vault);calls++;return 1;
}
static int fake_prompt(const char *host,char *user,size_t un,char *pass,size_t pn){
    if(strcmp(host,rt_sites[0]))abort();
    strcpy(user,"reader+fixture");strcpy(pass,"a&b");return 1;
}
#define rt_room_credentials fake_prompt
#define rt_room_keychain fake_store
static void fixture_file(Transfer *job,const char *env){
    FILE *f=fopen(getenv(env),"rb");if(!f)abort();
    if(fseek(f,0,SEEK_END))abort();
    long size=ftell(f);
    if(size<=0||size>(job==&epub?64000000:512000)||fseek(f,0,SEEK_SET))abort();
    job->data=malloc((size_t)size);
    if(!job->data)abort();
    job->length=fread(job->data,1,(size_t)size,f);
    if(job->length!=(size_t)size||fgetc(f)!=EOF||ferror(f))abort();
    fclose(f);
}
static void fake_reply(unsigned op,const char *form,const char *url){
    if(!getenv("BLOODBOUND_PROFILE_TEST"))abort();
    calls++;
    if(strncmp(url,"https://",8)||strncmp(url+8,rt_sites[0],strlen(rt_sites[0])))abort();
    const char *path=url+8+strlen(rt_sites[0]);
    if(op<54 && strcmp(path,rt_cfg[op==50?4:op==51?6:op==52?7:13]))abort();
    if(op==50 && strcmp(form,rt_cfg[5]))abort();
    if(op==51 && *form)abort();
    const char *reply=NULL;
    char login[512];
    switch(op){
    case 50:reply="{\"success\":0,\"error\":\"Access denied\"}";break;
    case 51:reply="{\"success\":1,\"domains\":[\"ignored.example.org\"]}";break;
    case 52:
        if(strcmp(form,"email=reader%2Bfixture&password=a%26b"))abort();
        snprintf(login,sizeof login,"{\"success\":1,\"user\":{\"id\":123,\"%s\":\"fixture-only\"}}",rt_cfg[21]);
        reply=login;break;
    case 53:
        if(!strstr(rt_session_cookie,"fixture-only")||!strstr(form,"The%20Love%20Hypothesis")||
           !strstr(form,"languages%5B%5D=english"))abort();
        reply="{\"books\":[{\"id\":7,\"hash\":\"test\",\"title\":\"The Love Hypothesis\",\"author\":\"Ali Hazelwood\",\"extension\":\"epub\",\"language\":\"English\"}]}";break;
    case 54:
        if(!strstr(url,"/7/test/file"))abort();
        reply="{\"file\":{\"downloadLink\":\"https://files.example.org/title.epub\"}}";break;
    default:abort();
    }
    stop_job(&account_job);
    account_job.length=strlen(reply);account_job.data=malloc(account_job.length);
    memcpy(account_job.data,reply,account_job.length);
    account_status=op==50?400:200;
}
