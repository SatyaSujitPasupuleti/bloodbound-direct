// macOS smoke test. Cancel each panel without choosing or sending anything.
#import <AppKit/AppKit.h>
#include <unistd.h>
int room_panel(int,const char *,char *,size_t);
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp finishLaunching];
        int modes[]={30,31,32,43};
        for(int i=0;i<4;i++){
            __block BOOL cancelled=NO;
            NSTimer *timer=[NSTimer timerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *t){
                NSWindow *panel=NSApp.modalWindow;
                if([panel isKindOfClass:NSSavePanel.class]){
                    cancelled=YES;
                    [(NSSavePanel *)panel cancel:nil];
                }
            }];
            [[NSRunLoop currentRunLoop] addTimer:timer forMode:NSModalPanelRunLoopMode];
            char output[4096]={0};
            alarm(10);
            int result=room_panel(modes[i],modes[i]==32?"Example.epub":"",output,sizeof output);
            alarm(0);
            [timer invalidate];
            if(!cancelled||result||*output)return 1;
            printf("Cancelled panel %d\n",modes[i]);
        }
    }
    return 0;
}
