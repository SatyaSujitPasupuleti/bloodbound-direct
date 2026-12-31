// Exercise the Linux binding offline, including on the macOS CI host.
#include <assert.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <spawn.h>
#include <sys/socket.h>
#ifndef SOCK_CLOEXEC
#define SOCK_CLOEXEC 0
#endif
#ifndef MSG_NOSIGNAL
#define MSG_NOSIGNAL 0
#endif
static int reason;
static int missing(const char *path,int flags){
    assert(!strcmp(path,"/usr/bin/secret-tool") && flags==F_OK);
    errno=reason;
    return -1;
}
static void rt_erase(void *p,size_t size){memset(p,0,size);}
#define access missing
static int deny_spawn(void){return EACCES;}
#define posix_spawn(...) deny_spawn()
#include "../src/runtime_platform.h"
int main(void){
    reason=ENOENT;
    assert(rt_scoped_keychain("test","test",59,NULL,0)==2);
    reason=EACCES;
    assert(rt_scoped_keychain("test","test",59,NULL,0)==0);
    puts("Missing and denied credential helpers distinguished");
}
