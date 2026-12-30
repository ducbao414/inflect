// Force-included when compiling OpenKey.mm for tests. Replaces only the OS edges
// (posting events, current input source, window list) so the real code can run
// without Accessibility permission and without touching the user's session.
#ifdef __OBJC__
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#ifdef __cplusplus
extern "C" {
#endif
void T_Post(CGEventTapProxy proxy, CGEventRef event);
TISInputSourceRef T_CopySource(void);
void *T_GetProperty(TISInputSourceRef source, CFStringRef key);
CFArrayRef T_CopyWindows(CGWindowListOption option, CGWindowID relativeTo);
#ifdef __cplusplus
}
#endif
#define CGEventTapPostEvent T_Post
#define TISCopyCurrentKeyboardInputSource T_CopySource
#define TISGetInputSourceProperty T_GetProperty
#define CGWindowListCopyWindowInfo T_CopyWindows
#endif
