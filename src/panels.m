#import <AppKit/AppKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

int room_panel(int mode,const char *title,char *out,size_t size) {
    @autoreleasepool {
        NSSavePanel *panel;
        if(mode==32) {
            panel=[NSSavePanel savePanel];
            panel.allowedContentTypes=@[[UTType typeWithFilenameExtension:@"epub"]];
            panel.nameFieldStringValue=[NSString stringWithUTF8String:title];
        } else {
            NSOpenPanel *open=[NSOpenPanel openPanel];
            open.canChooseDirectories=mode==30;
            open.canChooseFiles=mode==31||mode==43;
            if(mode==43){
                open.allowedContentTypes=@[[UTType typeWithFilenameExtension:@"epub"]];
                if(*title)open.directoryURL=[NSURL fileURLWithPath:[NSString stringWithUTF8String:title] isDirectory:YES];
            }
            open.allowsMultipleSelection=NO;
            if(mode==31)open.allowedContentTypes=@[UTTypeJSON];
            open.prompt=mode==30?@"Use Folder":mode==43?@"Choose EPUB":@"Import";
            panel=open;
        }
        panel.canCreateDirectories=YES;
        if([panel runModal]!=NSModalResponseOK || !panel.URL.isFileURL)return 0;
        return [panel.URL.path getCString:out maxLength:size encoding:NSUTF8StringEncoding];
    }
}
int room_open(const char *path,int browser) {
    @autoreleasepool {
        NSString *s=[NSString stringWithUTF8String:path];
        if(!s)return 0;
        if(browser)return [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:s]];
        // A typed local-file request distinguishes opening a book from
        // revealing its absolute path. Never parse the path as a URL.
        if([s hasPrefix:@"epub:/"]) {
            NSString *book=[s substringFromIndex:5];
            if(![book.pathExtension.lowercaseString isEqualToString:@"epub"])return 0;
            NSURL *file=[NSURL fileURLWithPath:book isDirectory:NO];
            NSNumber *regular=nil;
            if(![file getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue)return 0;
            NSWorkspace *workspace=NSWorkspace.sharedWorkspace;
            if(![workspace URLForApplicationToOpenURL:file])return 0;
            return [workspace openURL:file];
        }
        BOOL dir=NO;
        if(![[NSFileManager defaultManager] fileExistsAtPath:s isDirectory:&dir])return 0;
        NSURL *url=[NSURL fileURLWithPath:s];
        if(dir)return [[NSWorkspace sharedWorkspace] openURL:url];
        [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[url]];
        return 1;
    }
}
// macOS owns Mail composition. Nothing is sent by the app.
static NSSharingService *composer;
static int draftResult;
@interface RoomDraftDelegate : NSObject<NSSharingServiceDelegate>
@end
@implementation RoomDraftDelegate
- (void)sharingService:(NSSharingService *)service didFailToShareItems:(NSArray *)items error:(NSError *)error {
    if(service==composer){draftResult=2;composer=nil;}
}
- (void)sharingService:(NSSharingService *)service didShareItems:(NSArray *)items {
    if(service==composer){draftResult=1;composer=nil;}
}
@end
int room_draft_result(void){return draftResult;}
int room_draft(const char *path,const char *address,const char *subject,uint64_t validatedSize) {
    @autoreleasepool {
        static RoomDraftDelegate *observer;
        NSString *s=[NSString stringWithUTF8String:path];
        NSString *to=[NSString stringWithUTF8String:address];
        if(!s||!to)return 0;
        NSURL *file=[NSURL fileURLWithPath:s];
        NSNumber *length=nil;
        if(!validatedSize||![file getResourceValue:&length forKey:NSURLFileSizeKey error:nil]||
           length.unsignedLongLongValue!=validatedSize)return 0;
        composer=[NSSharingService sharingServiceNamed:NSSharingServiceNameComposeEmail];
        if(![composer canPerformWithItems:@[file]])return 0;
        if(!observer)observer=[RoomDraftDelegate new];
        composer.delegate=observer;draftResult=0;
        composer.recipients=@[to];
        composer.subject=[NSString stringWithUTF8String:subject];
        [composer performWithItems:@[file]];
        return 1;
    }
}

int room_reduce_motion(void) {
    return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
}
