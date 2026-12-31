#import <AppKit/AppKit.h>
#import <Security/Security.h>

// Credentials stay in secure native controls until the user confirms the discovered host.
int rt_room_credentials(const char *host,char *email,size_t en,char *password,size_t pn) {
    @autoreleasepool {
        NSAlert *dialog=[NSAlert new];
        dialog.messageText=[NSString stringWithFormat:@"Sign in to %s?",host];
        dialog.informativeText=@"Continue only if you recognize this host. Your password goes only to this host. Bloodbound saves the session in Keychain.";
        NSTextField *user=[NSTextField textFieldWithString:@""];
        user.placeholderString=@"Email";
        NSSecureTextField *secret=[[NSSecureTextField alloc] initWithFrame:NSZeroRect];
        secret.placeholderString=@"Password";
        NSView *box=[[NSView alloc] initWithFrame:NSMakeRect(0,0,340,70)];
        user.frame=NSMakeRect(0,40,340,26);
        secret.frame=NSMakeRect(0,4,340,26);
        [box addSubview:user]; [box addSubview:secret];
        dialog.accessoryView=box;
        [dialog addButtonWithTitle:@"Sign in"];
        [dialog addButtonWithTitle:@"Cancel"];
        dialog.window.initialFirstResponder=user;
        user.nextKeyView=secret;
        BOOL ok=[dialog runModal]==NSAlertFirstButtonReturn && user.stringValue.length && secret.stringValue.length &&
            [user.stringValue getCString:email maxLength:en encoding:NSUTF8StringEncoding] &&
            [secret.stringValue getCString:password maxLength:pn encoding:NSUTF8StringEncoding];
        secret.stringValue=@"";
        return ok;
    }
}
int rt_scoped_keychain(const char *service,const char *identity,int op,char *buf,size_t size) {
    @autoreleasepool {
        NSMutableDictionary *q=[@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
          (__bridge id)kSecAttrService:[NSString stringWithUTF8String:service],
          (__bridge id)kSecAttrAccount:[NSString stringWithUTF8String:identity],(__bridge id)kSecAttrSynchronizable:@NO} mutableCopy];
        if(op==59){
            OSStatus status=SecItemDelete((__bridge CFDictionaryRef)q);
            return status==errSecSuccess||status==errSecItemNotFound;
        }
        if(op==58){
            q[(__bridge id)kSecReturnData]=@YES;
            CFTypeRef value=NULL;
            OSStatus status=SecItemCopyMatching((__bridge CFDictionaryRef)q,&value);
            NSData *data=CFBridgingRelease(value);
            if(status!=errSecSuccess||!data.length||data.length>=size||memchr(data.bytes,0,data.length))return 0;
            memcpy(buf,data.bytes,data.length);buf[data.length]=0;return 1;
        }
        NSDictionary *fields=@{(__bridge id)kSecValueData:[NSData dataWithBytes:buf length:strlen(buf)],
                  (__bridge id)kSecAttrLabel:@"Bloodbound Direct · account session"};
        OSStatus status=SecItemUpdate((__bridge CFDictionaryRef)q,(__bridge CFDictionaryRef)fields);
        if(status==errSecItemNotFound){
            [q addEntriesFromDictionary:fields];
            q[(__bridge id)kSecAttrAccessible]=(__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
            status=SecItemAdd((__bridge CFDictionaryRef)q,NULL);
        }
        return status==errSecSuccess;
    }
}
