//
//  OpenKeyManager.m
//  OpenKey
//
//  Created by Tuyen on 1/27/19.
//  Copyright © 2019 Tuyen Mai. All rights reserved.
//

#import "InflectManager.h"
#import <Carbon/Carbon.h>

extern void InflectInit(void);

extern CGEventRef InflectCallback(CGEventTapProxy proxy,
                                  CGEventType type,
                                  CGEventRef event,
                                  void *refcon);

extern NSString* ConvertUtil(NSString* str);
extern void RequestNewSession(void);
extern void InflectSetTapDisabledHandler(void (*handler)(void));
extern BOOL InflectIsOtherLanguageActive(void);
extern int vLanguage;
extern int vOtherLanguage;

@interface InflectManager ()

@end

@implementation InflectManager {

}
static BOOL _isInited = NO;
static BOOL _engineReady = NO;

static CFMachPortRef      eventTap;
static CGEventMask        eventMask;
static CFRunLoopSourceRef runLoopSource;
static NSTimer*           watchdog;

static void onTapDisabled(void) {
    //Accessibility may have just been revoked; forcing an untrusted tap back on can block the keyboard
    if (eventTap && AXIsProcessTrusted())
        CGEventTapEnable(eventTap, true);
}

+(BOOL)isInited {
    return _isInited;
}

+(BOOL)initEventTap {
    if (_isInited)
        return true;
    
    if (!_engineReady) { //settings are loaded once, not on every wake
        InflectInit();
        InflectSetTapDisabledHandler(onTapDisabled);
        _engineReady = YES;
    }
    
    if (!AXIsProcessTrusted())
        return NO;
    
    // Create an event tap. We are interested in key presses.
    eventMask = (CGEventMaskBit(kCGEventKeyDown) |
                 CGEventMaskBit(kCGEventKeyUp) |
                 CGEventMaskBit(kCGEventFlagsChanged) |
                 CGEventMaskBit(kCGEventLeftMouseDown) |
                 CGEventMaskBit(kCGEventRightMouseDown) |
                 CGEventMaskBit(kCGEventLeftMouseDragged) |
                 CGEventMaskBit(kCGEventRightMouseDragged));
    
    eventTap = CGEventTapCreate(kCGSessionEventTap,
                                kCGHeadInsertEventTap,
                                kCGEventTapOptionDefault,
                                eventMask,
                                InflectCallback,
                                NULL);
    if (!eventTap)
        return NO; //the watchdog tries again
    
    runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0);
    CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, kCFRunLoopCommonModes);
    CGEventTapEnable(eventTap, true);
    
    _isInited = YES;
    RequestNewSession();
    return YES;
}

+(BOOL)stopEventTap {
    if (_isInited) { //release all object
        CGEventTapEnable(eventTap, false);
        CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, kCFRunLoopCommonModes);
        CFRelease(runLoopSource);
        runLoopSource = NULL;
        
        CFMachPortInvalidate(eventTap);
        CFRelease(eventTap);
        eventTap = NULL;
        
        _isInited = NO;
    }
    return YES;
}

//Is the tap receiving keys? Repairs it when it is not.
+(BOOL)ensureEventTap {
    if (_isInited) {
        if (!AXIsProcessTrusted()) {
            [self stopEventTap];
            return NO;
        }
        if (CFMachPortIsValid(eventTap)) {
            if (CGEventTapIsEnabled(eventTap))
                return YES;
            CGEventTapEnable(eventTap, true);
            if (CGEventTapIsEnabled(eventTap)) {
                RequestNewSession(); //keys were missed
                return YES;
            }
        }
        [self stopEventTap];
    }
    return [self initEventTap];
}

+(void)startWatchdog:(void (^)(void))onTick {
    [watchdog invalidate];
    watchdog = [NSTimer timerWithTimeInterval:2.0 repeats:YES block:^(NSTimer* timer) {
        [InflectManager ensureEventTap];
        onTick();
    }];
    watchdog.tolerance = 0.5;
    [[NSRunLoop mainRunLoop] addTimer:watchdog forMode:NSRunLoopCommonModes];
}

//Why keys are currently not converted, nil when Inflect is able to work
+(NSString*)pausedReason {
    if (!AXIsProcessTrusted())
        return @"Chưa có quyền Trợ năng (Accessibility)";
    if (!_isInited || !CGEventTapIsEnabled(eventTap))
        return @"Không nhận được bàn phím, đang thử lại...";
    if (IsSecureEventInputEnabled()) { //macOS hides the keyboard from every tap, by design
        NSDictionary* session = CFBridgingRelease(CGSessionCopyCurrentDictionary());
        pid_t pid = [session[@"kCGSSessionSecureInputPID"] intValue];
        NSString* name = pid > 0 ? [NSRunningApplication runningApplicationWithProcessIdentifier:pid].localizedName : nil;
        return [NSString stringWithFormat:@"%@ đang bật nhập liệu bảo mật (mật khẩu)", name ?: @"Một ứng dụng"];
    }
    if (vLanguage == 1 && vOtherLanguage && InflectIsOtherLanguageActive()) {
        TISInputSourceRef source = TISCopyCurrentKeyboardInputSource();
        NSString* name = source ? [(__bridge NSString*)TISGetInputSourceProperty(source, kTISPropertyLocalizedName) copy] : nil;
        if (source) CFRelease(source);
        return [NSString stringWithFormat:@"macOS đang dùng bộ gõ \"%@\", hãy chuyển về ABC", name ?: @"?"];
    }
    return nil;
}

+(NSArray*)getTableCodes {
    return [[NSArray alloc] initWithObjects:
            @"Unicode",
            @"TCVN3 (ABC)",
            @"VNI Windows",
            @"Unicode tổ hợp",
            @"Vietnamese Locale CP 1258", nil];
}

+(NSString*)getBuildDate {
    return [NSString stringWithUTF8String:__DATE__];
}

#pragma mark -Convert feature
+(BOOL)quickConvert {
    NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
    NSString *htmlString = [pasteboard stringForType:NSPasteboardTypeHTML];
    NSString *rawString = [pasteboard stringForType:NSPasteboardTypeString];
    bool converted = false;
    if (htmlString != nil) {
        htmlString = ConvertUtil(htmlString);
        converted = true;
    }
    if (rawString != nil) {
        rawString = ConvertUtil(rawString);
        converted = true;
    }
    if (converted) {
        [pasteboard clearContents];
        if (htmlString != nil)
            [pasteboard setString:htmlString forType:NSPasteboardTypeHTML];
        if (rawString != nil)
            [pasteboard setString:rawString forType:NSPasteboardTypeString];
        
        return YES;
    }
    return NO;
}

+(void)showMessage:(NSWindow*)window message:(NSString*)msg subMsg:(NSString*)subMsg {
    NSAlert *alert = [[NSAlert alloc] init];
    [alert setMessageText:msg];
    [alert setInformativeText:subMsg];
    [alert addButtonWithTitle:@"OK"];
    if (window) {
        [alert beginSheetModalForWindow:window completionHandler:^(NSModalResponse returnCode) {
        }];
    } else {
        [alert runModal];
    }
}
@end
