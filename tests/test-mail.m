// Build only this unit with a fake composer. No OS mail service is requested.
#import <AppKit/AppKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
@interface DraftCapture : NSObject
@property(copy) NSArray *recipients;
@property(copy) NSString *subject;
@property(weak) id delegate;
@property(copy) NSArray *attachments;
@end
static DraftCapture *capture;
@implementation DraftCapture
+ (instancetype)sharingServiceNamed:(NSString *)name {
    assert([name isEqualToString:NSSharingServiceNameComposeEmail]);
    return capture;
}
- (BOOL)canPerformWithItems:(NSArray *)items { return items.count==1; }
- (void)performWithItems:(NSArray *)items { self.attachments=items; }
@end
// Capture the separate Open book and Show saved file requests.
static BOOL readerInstalled;
static NSURL *openedBook, *revealedBook;
@interface ReaderCapture : NSObject
@property(readonly) BOOL accessibilityDisplayShouldReduceMotion;
@end
@implementation ReaderCapture
+ (instancetype)sharedWorkspace { return [ReaderCapture new]; }
- (NSURL *)URLForApplicationToOpenURL:(NSURL *)file { return readerInstalled ? file : nil; }
- (BOOL)openURL:(NSURL *)file { openedBook=file; return YES; }
- (void)activateFileViewerSelectingURLs:(NSArray *)files { revealedBook=files.firstObject; }
@end
#define NSWorkspace ReaderCapture
#define NSSharingService DraftCapture
#include "../src/panels.m"
#undef NSSharingService
#undef NSWorkspace
int main(void) {
    @autoreleasepool {
        NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
        NSURL *folder=[root URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        assert([NSFileManager.defaultManager createDirectoryAtURL:folder withIntermediateDirectories:NO attributes:nil error:nil]);
        NSURL *file=[folder URLByAppendingPathComponent:@"Test Book.epub"];
        assert([@"test fixture" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        assert(!room_draft(file.path.UTF8String,"reader@kindle.com","Selected Book",12));
        NSString *book=[@"epub:" stringByAppendingString:file.path];
        assert(!room_open(book.UTF8String,0) && !openedBook);
        readerInstalled=YES;
        assert(room_open(book.UTF8String,0) && [openedBook.path isEqual:file.path] && !revealedBook);
        openedBook=nil;
        assert(room_open(file.path.UTF8String,0) && [revealedBook.path isEqual:file.path] && !openedBook);
        capture=[DraftCapture new];
        assert(!room_draft(file.path.UTF8String,"reader@kindle.com","Selected Book",11));
        assert(room_draft(file.path.UTF8String,"reader@kindle.com","Selected Book",12)==1);
        assert([capture.subject isEqualToString:@"Selected Book"]);
        assert([capture.recipients isEqualToArray:@[@"reader@kindle.com"]]);
        assert([[capture.attachments.firstObject path] isEqualToString:file.path]);
        [capture.delegate sharingService:capture didFailToShareItems:capture.attachments error:[NSError errorWithDomain:@"test" code:1 userInfo:nil]];
        assert(room_draft_result()==2);
        assert([NSFileManager.defaultManager removeItemAtURL:file error:nil]);
        assert([NSFileManager.defaultManager removeItemAtURL:folder error:nil]);
        puts("Mail recipient, subject, attachment and unavailable composer verified");
    }
}
