static unsigned fake_calls, sessionNUMBER;
static uint64_t account_action(uint64_t op,uint64_t arg,const uint8_t *data,size_t n){
    if(op==58 && arg==40)sessionNUMBER=NUMBER;
    if(op==59)sessionNUMBER=0;
    return sessionNUMBER;
}
static size_t account_read(uint8_t *out,size_t cap){
    const char title[]="Library NUMBER";
    if(!sessionNUMBER || cap<sizeof title-1)abort();
    memcpy(out,title,sizeof title-1);
    return sizeof title-1;
}
