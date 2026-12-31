#import <WebKit/WebKit.h>

// One transient, isolated page at a time. A discarded page cannot deliver
// results to its replacement, even after a late WebKit callback.
static NSString *const probe = @
#include "store-dom.h"
;
static BOOL allowed(NSURL *url) {
    return [url.absoluteString hasPrefix:@"https://www.amazon.com/"] &&
        [url.host isEqual:@"www.amazon.com"] && !url.user && !url.password && !url.port;
}
@interface RoomStore : NSObject <WKNavigationDelegate>
@property(nonatomic,strong) WKWebView *web;
@property(nonatomic,copy) NSDictionary *args;
@property(nonatomic,copy) NSString *result;
@property(nonatomic) BOOL ready, pending;
@property(nonatomic) double next, first;
@end
static RoomStore *active;
@implementation RoomStore
- (void)webView:(WKWebView *)web decidePolicyForNavigationAction:(WKNavigationAction *)action
 decisionHandler:(void (^)(WKNavigationActionPolicy))finish {
    finish(action.targetFrame.isMainFrame && allowed(action.request.URL) ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
}
- (void)webView:(WKWebView *)web didFinishNavigation:(WKNavigation *)navigation { self.ready=YES; }
- (void)webView:(WKWebView *)web didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error { self.result=@"failed"; }
- (void)webView:(WKWebView *)web didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error { self.result=@"failed"; }
- (void)load:(NSURL *)url {
    NSString *rules=@"[{\"trigger\":{\"url-filter\":\".*\"},\"action\":{\"type\":\"block\"}},{\"trigger\":{\"url-filter\":\"^https://www[.]amazon[.]com/\"},\"action\":{\"type\":\"ignore-previous-rules\"}}]";
    [WKContentRuleListStore.defaultStore compileContentRuleListForIdentifier:@"DirectStoreOnlyV1" encodedContentRuleList:rules completionHandler:^(WKContentRuleList *list,NSError *error){
        if(active!=self)return;
        if(!list){self.result=@"failed";return;}
        WKWebViewConfiguration *config=[WKWebViewConfiguration new];
        config.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
        [config.userContentController addContentRuleList:list];
        self.web=[[WKWebView alloc] initWithFrame:NSMakeRect(0,0,1200,900) configuration:config];
        self.web.navigationDelegate=self;
        [self.web loadRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:8]];
    }];
}
- (void)poll {
    double now=NSProcessInfo.processInfo.systemUptime;
    if(!self.ready||self.pending||self.result||now<self.next||!allowed(self.web.URL))return;
    self.pending=YES;
    self.next=now+0.3;
    [self.web callAsyncJavaScript:probe arguments:@{@"target":self.args} inFrame:nil
     inContentWorld:WKContentWorld.defaultClientWorld completionHandler:^(id value,NSError *error){
        if(active!=self)return;
        self.pending=NO;
        if(error){self.result=@"failed";return;}
        if(![value isKindOfClass:NSString.class]||![value length]||[value length]>12)return;
        if([value isEqual:@"edition"]||[value isEqual:@"miss"]){
            if(!self.first)self.first=now;
            if(now-self.first<1.5)return;
        }
        self.result=value;
    }];
}
@end

int room_store(int op,const uint8_t *data,size_t size){
    @autoreleasepool {
        if(op==91){[active poll];return active.result!=nil;}
        [active.web stopLoading]; active=nil;
        if(op==92)return 1;
        if(!size||size>32768)return 0;
        NSArray *fields=[[[NSString alloc] initWithBytes:data length:size encoding:NSUTF8StringEncoding] componentsSeparatedByString:@"\t"];
        if(fields.count!=4)return 0;
        NSURL *url=[NSURL URLWithString:fields[0]];
        if(!allowed(url))return 0;
        active=[RoomStore new];
        active.args=@{@"title":fields[1],@"author":fields[2],@"asin":fields[3]};
        [active load:url];
        return 1;
    }
}
size_t room_store_read(uint8_t *out,size_t cap){
    NSData *bytes=[active.result dataUsingEncoding:NSUTF8StringEncoding];
    if(!bytes.length||bytes.length>cap)return 0;
    memcpy(out,bytes.bytes,bytes.length);
    return bytes.length;
}
