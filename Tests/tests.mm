// End-to-end tests: real InflectCallback + real engine -> simulated text field.
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#import <objc/runtime.h>
#include <string>
#include <vector>
#include <map>
#include <set>
#include "Engine.h"
using std::string; using std::vector;

// Settings normally defined in AppDelegate.m
int vLanguage=1,vInputType=0,vFreeMark=0,vCodeTable=0,vCheckSpelling=1,vUseModernOrthography=0,vQuickTelex=0;
int vSwitchKeyStatus=0x7A000206,vRestoreIfWrongSpelling=0,vFixRecommendBrowser=1,vUseMacro=1,vUseMacroInEnglishMode=0;
int vAutoCapsMacro=0,vSendKeyStepByStep=0,vUseSmartSwitchKey=1,vUpperCaseFirstChar=0,vTempOffSpelling=0;
int vAllowConsonantZFWJ=0,vQuickStartConsonant=0,vQuickEndConsonant=0,vRememberCode=1,vOtherLanguage=1,vTempOffOpenKey=0;
int vShowIconOnDock=0,vPerformLayoutCompat=0,vFixChromiumBrowser=0;
@class AppDelegate, ViewController;
AppDelegate *appDelegate; ViewController *viewController;
extern "C" {
void InflectInit(void);
void RequestNewSession(void);
CGEventRef InflectCallback(CGEventTapProxy, CGEventType, CGEventRef, void*);
void InflectSetTapDisabledHandler(void (*handler)(void));
}

// ---- simulated OS ----
@interface FakeApp : NSObject
@property (copy) NSString *bundleIdentifier;
@end
@implementation FakeApp
@end
static FakeApp *frontApp; static bool wholeLetter=false; static int emptyChars=0; //U+202F, typed to clear autocomplete suggestions
static vector<UniChar> text; static size_t sel=0;
static NSArray *langs=@[@"en"]; static bool spotlight=false; static int windowCalls=0;
static int sourceTag; static CFMutableStringRef fakeSource;
static void replaceSel(const UniChar*s,size_t n){ text.resize(text.size()-sel); sel=0; text.insert(text.end(),s,s+n); }
static void apply(CGEventRef e){
    if(CGEventGetType(e)!=kCGEventKeyDown) return;
    int kc=(int)CGEventGetIntegerValueField(e,kCGKeyboardEventKeycode); CGEventFlags f=CGEventGetFlags(e);
    if(kc==KEY_DELETE){ if(sel) replaceSel(NULL,0); else if(!text.empty()){
        //Apple and Chromium text fields delete a letter with its combining mark, others delete one code point
        bool mark=text.back()>=0x300&&text.back()<=0x36F; text.pop_back(); if(mark&&wholeLetter&&!text.empty()) text.pop_back(); } return; }
    if(kc==KEY_LEFT){ if((f&kCGEventFlagMaskShift)&&sel<text.size()) sel++; return; }
    UniChar b[64]; UniCharCount n=0; CGEventKeyboardGetUnicodeString(e,64,&n,b);
    if(kc!=0||n==0){ b[0]=keyCodeToCharacter(kc|((f&(kCGEventFlagMaskShift|kCGEventFlagMaskAlphaShift))?CAPS_MASK:0)); n=b[0]?1:0; if(kc==KEY_SPACE){b[0]=' ';n=1;} if(kc==KEY_RETURN){b[0]='\n';n=1;} }
    replaceSel(b,n);
}
void T_Post(CGEventTapProxy,CGEventRef e){
    UniChar c=0; UniCharCount n=0; CGEventKeyboardGetUnicodeString(e,1,&n,&c); if(c==0x202F&&CGEventGetType(e)==kCGEventKeyDown) emptyChars++;
    apply(e); }
TISInputSourceRef T_CopySource(void){ CFRetain(fakeSource); return (TISInputSourceRef)fakeSource; }
void *T_GetProperty(TISInputSourceRef,CFStringRef k){ return CFEqual(k,kTISPropertyInputSourceLanguages)?(__bridge void*)langs:NULL; }
CFArrayRef T_CopyWindows(CGWindowListOption,CGWindowID){ windowCalls++;
    return (CFArrayRef)CFBridgingRetain(spotlight?@[@{(id)kCGWindowOwnerName:@"Spotlight"}]:@[]); }

// ---- driving ----
static void ev(CGEventType t,int kc,CGEventFlags f=0){
    CGEventRef e=CGEventCreateKeyboardEvent(NULL,kc,t!=kCGEventKeyUp); CGEventSetType(e,t); CGEventSetFlags(e,f);
    if(t==kCGEventKeyDown&&kc==0){ UniChar a=(f&kCGEventFlagMaskShift)?'A':'a'; CGEventKeyboardSetUnicodeString(e,1,&a); }
    CGEventRef r=InflectCallback(NULL,t,e,NULL); if(r) apply(r); CFRelease(e);
}
static void key(int kc,CGEventFlags f=0){ ev(kCGEventKeyDown,kc,f); ev(kCGEventKeyUp,kc,f); }
static void mouse(){ CGEventRef e=CGEventCreateMouseEvent(NULL,kCGEventLeftMouseDown,CGPointZero,kCGMouseButtonLeft); InflectCallback(NULL,kCGEventLeftMouseDown,e,NULL); CFRelease(e); }
static void type(const string&s){ for(char c:s){
    if(c==' '){key(KEY_SPACE);continue;} if(c=='<'){key(KEY_DELETE);continue;} if(c=='\n'){key(KEY_RETURN);continue;}
    Uint32 k=_characterMap[(Uint32)(unsigned char)c]; key(k&0xFFFF,(k&CAPS_MASK)?kCGEventFlagMaskShift:0);} }
static string get(){ return [[NSString alloc] initWithCharacters:text.data() length:text.size()].precomposedStringWithCanonicalMapping.UTF8String; }
static void reset(){ text.clear(); sel=0; mouse(); }
static string run(const string&s){ reset(); type(s); return get(); }
static int fails=0,checks=0;
static void eq(const char*name,const string&got,const string&want){ checks++; if(got!=want){fails++; printf("  FAIL %-46s got '%s' want '%s'\n",name,got.c_str(),want.c_str());} }

// ---- syllable generator ----
struct V{const char*u;const char*base;char mod;};
static NSString* const TONES[]={@"",@"\u0301",@"\u0300",@"\u0309",@"\u0303",@"\u0323"};
static const char TK[]={0,'s','f','r','x','j'};
static bool isV(unichar c){ return [@"aăâeêioôơuưy" rangeOfString:[NSString stringWithCharacters:&c length:1]].length>0; }
static int tonePos(NSString*r,bool modern){ int n=0; while(n<(int)r.length&&isV([r characterAtIndex:n]))n++;
    int d=-1; for(int i=0;i<n;i++) if([@"ăâêôơ" containsString:[r substringWithRange:NSMakeRange(i,1)]]) d=i;
    if(d<0) for(int i=0;i<n;i++) if([r characterAtIndex:i]==L'ư'){d=i;break;}
    if(d>=0) return d; if(n==1) return 0; if((int)r.length>n) return n-1; if(n==3) return 1;
    if(modern&&[@[@"oa",@"oe",@"uy"] containsObject:r]) return 1; return 0; }
static string plain(NSString*s){ string o; for(NSUInteger i=0;i<s.length;i++){unichar c=[s characterAtIndex:i];
    o+= c==L'ă'||c==L'â'?'a':c==L'ê'?'e':c==L'ô'||c==L'ơ'?'o':c==L'ư'?'u':c==L'đ'?'d':(char)c;} return o; }
static string telexInline(NSString*r,char tone,int tonePosn){ string o; for(NSUInteger i=0;i<r.length;i++){unichar c=[r characterAtIndex:i];
    if(c==L'ư'&&i+1<r.length&&[r characterAtIndex:i+1]==L'ơ') o+="u";
    else if(c==L'ă')o+="aw"; else if(c==L'â')o+="aa"; else if(c==L'ê')o+="ee"; else if(c==L'ô')o+="oo"; else if(c==L'ơ')o+="ow"; else if(c==L'ư')o+="uw"; else o+=(char)c;
    if((int)i==tonePosn&&tone)o+=tone;} return o; }
static void corpus(bool modern){
    vUseModernOrthography=modern;
    NSArray*all=[@"a ai am an ang anh ao ap at au ay ac ach ăc ăm ăn ăng ăp ăt âc âm ân âng âp ât âu ây e ec em en eng eo ep et ê êch êm ên ênh êp êt êu i ia ich iêc iêm iên iêng iêp iêt iêu im in inh ip it iu o oa oac oach oai oam oan oang oanh oao oat oay oăc oăm oăn oăng oăt oc oe oen oeo oet oi om on ong op ot ô ôc ôi ôm ôn ông ôp ôt ơ ơi ơm ơn ơp ơt u ua uân uâng uât uây uc uê uêch uênh ui um un ung uôc uôi uôm uôn uông uôt up ut uy uya uych uyên uyêt uynh uyt uyu ư ưa ưc ưi ưng ươc ươi ươm ươn ương ươp ươt ươu ưt ưu ưm ưn" componentsSeparatedByString:@" "];
    NSArray*ons=[@" b c ch d đ g gh gi h k kh l m n ng ngh nh p ph qu r s t th tr v x" componentsSeparatedByString:@" "];
    NSArray*quR=[@"a ai an ang anh ao ac ach at au ay ăc ăm ăn ăng ăp ăt ân âng ât ây e en eo et ê ên ênh êch êt y ych yên yêt ynh yt ơ" componentsSeparatedByString:@" "];
    NSArray*giR=[@"a ac ai am an ang anh ao ap at au ay ăc ăm ăn ăng ăt âc âm ân âp ât âu ây e em en eo ep et êng êt o oc oi on ong ô ôi ông ôn ôt ơ ơi ơn u ua uc ui um un uôc uôn uôi up ư ưa ưng ưt ươc ương" componentsSeparatedByString:@" "];
    map<string,vector<string>> bad; map<string,int> tot;
    for(NSString*o in ons){ NSArray*rs=[o isEqual:@"qu"]?quR:[o isEqual:@"gi"]?giR:all;
      for(NSString*r in rs){ unichar f=[r characterAtIndex:0]; bool front=[@"eêi" rangeOfString:[r substringToIndex:1]].length>0;
        if([@[@"k",@"gh",@"ngh"] containsObject:o]&&!(front||f=='y')) continue;
        if([@[@"c",@"g",@"ng"] containsObject:o]&&front) continue;
        if([o isEqual:@"c"]&&([r hasPrefix:@"oa"]||[r hasPrefix:@"oe"]||[r hasPrefix:@"oă"]||[r hasPrefix:@"uy"]||[r hasPrefix:@"uâ"]||[r hasPrefix:@"uê"])) continue;
        bool stop=[r hasSuffix:@"c"]||[r hasSuffix:@"ch"]||[r hasSuffix:@"p"]||[r hasSuffix:@"t"];
        for(int t=0;t<6;t++){ if(stop&&t!=1&&t!=5) continue;
          int p=tonePos(r,modern); NSString*w=[NSString stringWithFormat:@"%@%@%@%@",o,[r substringToIndex:p+1],TONES[t],[r substringFromIndex:p+1]];
          string want=w.precomposedStringWithCanonicalMapping.UTF8String; string on=[o isEqual:@"đ"]?"dd":o.UTF8String; string T=TK[t]?string(1,TK[t]):"";
          string mods; bool w_=false; for(NSUInteger i=0;i<r.length;i++){unichar c=[r characterAtIndex:i]; if(c==L'â')mods+="a"; if(c==L'ê')mods+="e"; if(c==L'ô')mods+="o"; if(c==L'ă'||c==L'ơ'||c==L'ư')w_=true;} if(w_)mods+="w";
          std::pair<string,string> vs[]={{"tone-last",on+telexInline(r,0,-1)+T},{"tone-inline",on+telexInline(r,TK[t],p)},{"marks-last",on+plain(r)+mods+T}};
          for(auto&v:vs){ tot[v.first]++; string g=run(v.second+" "); if(g!=want+" ") bad[v.first].push_back(v.second+"→"+g+"≠"+want); } } } }
    for(auto&t:tot){ auto&b=bad[t.first]; printf("  corpus %s %-12s %d syllables, %zu wrong\n",modern?"modern":"old   ",t.first.c_str(),t.second,b.size()); size_t lim=getenv("V")?100000:12; for(size_t i=0;i<b.size()&&i<lim;i++)printf("      %s\n",b[i].c_str()); checks++; if(b.size())fails++; }
    vUseModernOrthography=0;
}

static int tapDisabled=0; static void onDisabled(){tapDisabled++;}
int main(int argc,char**argv){ @autoreleasepool{
    setvbuf(stdout,NULL,_IONBF,0);
    fakeSource=CFStringCreateMutable(NULL,0);
    NSDictionary*d=@{@"Spelling":@1,@"FixRecommendBrowser":@1,@"UseMacro":@1,@"UseSmartSwitchKey":@1,@"vRememberCode":@1,@"vOtherLanguage":@1};
    [[NSUserDefaults standardUserDefaults] registerDefaults:d];
    //never depend on the app that is really in front
    frontApp=[FakeApp new]; frontApp.bundleIdentifier=@"org.example.editor";
    method_setImplementation(class_getInstanceMethod([NSWorkspace class],@selector(frontmostApplication)),imp_implementationWithBlock(^id(id){ return frontApp; }));
    InflectInit();
    printf("basic\n");
    eq("sentence",run("Tieesng Vieejt raats hay "),"Tiếng Việt rất hay ");
    eq("undo tone",run("ass "),"as "); eq("undo circumflex",run("aaa "),"aa "); eq("dd",run("DDaf Nawngx "),"Đà Nẵng ");
    eq("backspace then retype",run("vieet<<eetj "),run("vieetj "));
    eq("space, backspace, add tone",run("viet <ej"),"việt");
    eq("backspace a word, edit previous",run("vieet nam<<<<j"),"việt");
    printf("input source\n");
    langs=@[@"vi"]; eq("steps aside for other language",run("vieejt "),"vieejt ");
    langs=@[@"en"]; eq("resumes",run("vieejt "),"việt ");
    langs=@[@"en-AU"]; eq("regional English",run("vieejt "),"việt ");
    langs=@[]; eq("source without languages",run("vieejt "),"việt ");
    langs=@[@"en"]; reset(); type("vie"); langs=@[@"vi"]; type("abc"); langs=@[@"en"]; type("s "); eq("no stale word after source switch",get(),"vieabcs ");
    printf("chromium fix\n");
    { vFixChromiumBrowser=1;
      for(NSString*app in @[@"com.google.Chrome",@"com.brave.Browser",@"com.microsoft.edgemac",@"com.microsoft.edgemac.Beta"]){
        frontApp.bundleIdentifier=app; emptyChars=0;
        eq(app.UTF8String,run("Tieesng Vieejt "),"Tiếng Việt "); eq("  uses selection, not the empty character",std::to_string(emptyChars),"0"); }
      frontApp.bundleIdentifier=@"org.mozilla.firefox"; emptyChars=0; run("vieejt "); eq("other browsers unaffected",emptyChars>0?"empty":"none","empty");
      vFixChromiumBrowser=0; frontApp.bundleIdentifier=@"org.example.editor"; }
    printf("spotlight\n");
    spotlight=true; eq("types in Spotlight",run("vieejt nam "),"việt nam "); spotlight=false;
    reset(); windowCalls=0; type("nguwowif vieejt nam "); printf("  window-list queries for one phrase: %d\n",windowCalls);
    eq("few window-list queries",windowCalls<=2?"ok":"many","ok");
    printf("tap disabled\n");
    InflectSetTapDisabledHandler(onDisabled);
    InflectCallback(NULL,kCGEventTapDisabledByTimeout,NULL,NULL); InflectCallback(NULL,kCGEventTapDisabledByUserInput,NULL,NULL);
    eq("handler called",std::to_string(tapDisabled),"2");
    eq("still types",run("vieejt "),"việt ");
    printf("other tables\n");
    vCodeTable=3; eq("compound unicode",run("Tieesng Vieejt "),"Tiếng Việt ");
    eq("compound: backspace",run("vieejt<<"),"vi");
    wholeLetter=true; frontApp.bundleIdentifier=@"com.apple.TextEdit"; eq("compound: backspace in Apple apps",run("vieejt<<"),"vi"); eq("compound in Apple apps",run("Tieesng Vieejt "),"Tiếng Việt ");
    frontApp.bundleIdentifier=@"com.microsoft.edgemac"; eq("compound: backspace in Edge",run("vieejt<<"),"vi");
    wholeLetter=false; frontApp.bundleIdentifier=@"org.example.editor"; vCodeTable=0;
    printf("long words\n"); vRestoreIfWrongSpelling=1;
    { string s="as"; for(int i=0;i<30;i++) s+="b"; string want=s+" "; eq("restore 32-key word",run(s+" "),want); } vRestoreIfWrongSpelling=0;
    vRestoreIfWrongSpelling=1; reset(); type("bieesgg"); { string left=get(); mouse(); text.clear(); type("vieejt "); eq("click after a misspelled word starts fresh",get(),"việt "); }
    eq("restore does not eat a reopened word",run("vieejt n<<zzz "),"viêtzz "); vRestoreIfWrongSpelling=0;
    vSetCheckSpelling();
    printf("macro\n"); { string big; for(int i=0;i<50;i++) big+=char('a'+i%26); addMacro("zz",big); eq("50-char macro",run("zz "),big+" "); addMacro("vn","Việt Nam"); eq("macro",run("vn "),"Việt Nam "); addMacro("as","done"); eq("macro after undoing a tone",run("ass "),"done ");
      vCodeTable=3; onTableCodeChange(); string vs; for(int i=0;i<12;i++) vs+="ấệ"; addMacro("yy",vs); eq("compound macro >16 units",run("yy "),vs+" "); vCodeTable=0; onTableCodeChange(); }
    printf("convert\n"); eq("convert keeps case",convertUtil("Việt NAM"),"Việt NAM");
    corpus(false); corpus(true);
    printf("fuzz\n"); srand(getenv("SEED")?atoi(getenv("SEED")):1); const char*ks="aaeeoouuiyywwssffrrxxjjddnnggttcchhpmzklvbq[]<<<  .,1\n";
    for(int c=0;c<5;c++) for(int o=0;o<8;o++){ vCodeTable=c; vRestoreIfWrongSpelling=o&1; vQuickStartConsonant=vQuickEndConsonant=vQuickTelex=(o>>1)&1; vCheckSpelling=!(o&4); vSetCheckSpelling(); vUseModernOrthography=o&1; vSendKeyStepByStep=(o>>1)&1;
        for(int i=0;i<4000;i++){ char ch=ks[rand()%strlen(ks)]; if(rand()%40==0) ch=toupper(ch); type(string(1,ch)); if(rand()%500==0) reset(); if(text.size()>5000) text.clear(); } }
    printf("  survived\n");
    printf("\n%d checks, %d failed\n",checks,fails); return fails?1:0;
}}
