// Synthetic flat covers keep UI tests deterministic without distributing jackets.
static int fixture_enabled(uint64_t index) {
    const char *page=getenv("BLOODBOUND_PAGE");
    return getenv("BLOODBOUND_TEST") &&
        !(index==4 && page && atoi(page)>=52 && atoi(page)<=54);
}
static size_t fixture_cover(uint8_t *out,size_t cap,uint64_t index) {
    const size_t bytes=360*540*4;
    if(cap<bytes)return 0;
    for(size_t i=0;i<bytes;i+=4){
        out[i]=48+index*12;
        out[i+1]=i/(360*4)%120<8 ? 168 : 72;
        out[i+2]=95;
        out[i+3]=255;
    }
    return bytes;
}
