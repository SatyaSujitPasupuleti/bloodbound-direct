// Exercise the production isolated-world probe in WebKit with offline pages.
#import "../src/store.m"
#include <assert.h>
static NSString *readPage(NSString *html, NSString *asin, NSString *url) {
    RoomStore *page=[RoomStore new];
    active=page;
    page.args=@{@"title":@"Fourth Wing",@"author":@"Rebecca Yarros",@"asin":asin};
    WKWebViewConfiguration *config=[WKWebViewConfiguration new];
    config.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
    page.web=[[WKWebView alloc] initWithFrame:NSMakeRect(0,0,900,700) configuration:config];
    page.web.navigationDelegate=page;
    [page.web loadHTMLString:html baseURL:[NSURL URLWithString:url]];
    NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:8];
    while(!page.result && limit.timeIntervalSinceNow>0) {
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        room_store(91,NULL,0);
    }
    uint8_t out[32]={0};
    room_store_read(out,sizeof out);
    room_store(92,NULL,0);
    assert(!active);
    return [NSString stringWithUTF8String:(char *)out];
}
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        assert(!allowed([NSURL URLWithString:@"https://www.amazon.com.example.org/s"]));
        assert(!allowed([NSURL URLWithString:@"http://www.amazon.com/s"]));
        NSString *row=@"<div data-component-type='s-search-result' data-asin='B000000001'><h2>Fourth Wing</h2>Rebecca Yarros Kindle Edition</div>";
        NSString *asin=readPage(row,@"",@"https://www.amazon.com/s");
        assert([asin isEqual:@"B000000001"]);
        NSString *url=@"https://www.amazon.com/dp/B000000001";
        NSString *book=@"<title>Fourth Wing eBook</title><h1 id=productTitle>Fourth Wing (The Empyrean Book 1)</h1><div id=bylineInfo>Rebecca Yarros</div><input id=ASIN value=B000000001>";
        for(NSString *label in @[@"Kindle Unlimited Read for Free",@"Kindle+ Read and Listen for Free",@"Kindle Unlimited Learn More · Prime Reading Read for Free",@"Read for Free"]){
            NSString *html=[book stringByAppendingFormat:@"<div id=buybox>%@</div>",label];
            NSString *expected=[label hasPrefix:@"Kindle Unlimited Read"]||[label hasPrefix:@"Kindle+"]?@"included":@"edition";
            assert([readPage(html,asin,url) isEqual:expected]);
        }
        for(NSString *suffix in @[@": Book 2",@" (Vol. 3)",@" – Part II"]){
            NSString *wrong=[book stringByReplacingOccurrencesOfString:@" (The Empyrean Book 1)" withString:suffix];
            NSString *offer=[wrong stringByAppendingString:@"<div id=buybox>Kindle Unlimited Read for Free</div>"];
            assert([readPage(offer,asin,url) isEqual:@"unknown"]);
        }
        assert([readPage(book,@"B000000002",url) isEqual:@"unknown"]);
        puts("WebKit offline search, matching and subscription offers passed");
    }
}
