// Included only in BloodPanels. Emulate a missing bundled cover and a delayed JPEG.
static int warmed, delivered;
static int delayed_cover(void) {
    const char *p=getenv("BLOODBOUND_PAGE");
    return getenv("BLOODBOUND_TEST") && p && (atoi(p)==52 || atoi(p)==53 || atoi(p)==54);
}
static size_t fixture_jpeg(uint8_t *out,size_t cap) {
    if(!delivered)return 0;
    FILE *file=fopen("blood-0.0.25/pkg/image/fixtures/jpeg/baseline.jpg","rb");
    if(!file)return 0;
    size_t n=fread(out,1,cap,file);
    fclose(file);
    return n;
}
