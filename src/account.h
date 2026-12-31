// No native account transport in the standalone build.
static size_t account_read(uint8_t *out,size_t cap){return 0;}
static uint64_t account_action(uint64_t op,uint64_t site,const uint8_t *data,size_t n){return 0;}
static int account_select(uint64_t slot){return 0;}
