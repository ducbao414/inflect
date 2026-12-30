//
//  OpenKeyManager.h
//  ModernKey
//
//  Created by Tuyen on 1/27/19.
//  Copyright © 2019 Tuyen Mai. All rights reserved.
//

#ifndef InflectManager_h
#define InflectManager_h

#import <Cocoa/Cocoa.h>

@interface InflectManager : NSObject
+(BOOL)isInited;
+(BOOL)initEventTap;
+(BOOL)stopEventTap;
+(BOOL)ensureEventTap;
+(void)startWatchdog:(void (^)(void))onTick;
+(NSString*)pausedReason;

+(NSArray*)getTableCodes;

+(NSString*)getBuildDate;
+(void)showMessage:(NSWindow*)window message:(NSString*)msg subMsg:(NSString*)subMsg;

+(BOOL)quickConvert;
@end

#endif /* InflectManager_h */
