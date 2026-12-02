#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <libactivator/libactivator.h>

@interface SBBacklightController : NSObject
• (id)sharedInstance;
• (void)resetLockScreenIdleTimer;
• (void)turnOnScreenFullyWithBacklightSource:(int)source;
@end

@interface SBLockScreenManager : NSObject
• (id)sharedInstance;
• (void)unlockUIFromSource:(int)source withOptions:(id)options;
@end

static UIWindow *callWindow = nil;
static AVAudioPlayer *ringtonePlayer = nil;
static AVAudioPlayer *voicePlayer = nil;
static NSTimer *vibroTimer = nil;
static NSTimer *callDurationTimer = nil;
static UILabel *statusLabel = nil;
static int callSeconds = 0;

@interface FakeCallController : UIViewController
@end

@implementation FakeCallController

• (void)viewDidLoad {
[super viewDidLoad];
self.view.backgroundColor = [UIColor blackColor];

// Верхняя плашка в стиле iOS 6
UIView *topBar = [[UIView alloc] initWithFrame:CGRectMake(0, 20, self.view.bounds.size.width, 95)];
topBar.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.95];
[self.view addSubview:topBar];

UILabel *callerLabel = [[UILabel alloc] initWithFrame:CGRectMake(15, 12, self.view.bounds.size.width - 30, 42)];
callerLabel.text = @"Мама"; // Имя звонящего
callerLabel.textColor = [UIColor whiteColor];
callerLabel.font = [UIFont fontWithName:@"HelveticaNeue-Light" size:34];
callerLabel.textAlignment = NSTextAlignmentCenter;
callerLabel.backgroundColor = [UIColor clearColor];
[topBar addSubview:callerLabel];

statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(15, 56, self.view.bounds.size.width - 30, 24)];
statusLabel.text = @"мобильный";
statusLabel.textColor = [UIColor colorWithWhite:0.8 alpha:1.0];
statusLabel.font = [UIFont systemFontOfSize:17];
statusLabel.textAlignment = NSTextAlignmentCenter;
statusLabel.backgroundColor = [UIColor clearColor];
[topBar addSubview:statusLabel];

// Нижняя панель со слайдером "Ответить"
UIView *bottomBar = [[UIView alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 96, self.view.bounds.size.width, 96)];
bottomBar.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.95];
[self.view addSubview:bottomBar];

UISlider *answerSlider = [[UISlider alloc] initWithFrame:CGRectMake(25, 25, self.view.bounds.size.width - 50, 46)];
answerSlider.minimumValue = 0.0;
answerSlider.maximumValue = 1.0;
answerSlider.value = 0.0;
answerSlider.minimumTrackTintColor = [UIColor colorWithRed:0.2 green:0.8 blue:0.2 alpha:1.0];
[answerSlider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
[answerSlider addTarget:self action:@selector(sliderReleased:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
[bottomBar addSubview:answerSlider];

UILabel *slideHint = [[UILabel alloc] initWithFrame:CGRectMake(60, 25, self.view.bounds.size.width - 90, 46)];
slideHint.text = @"Ответить >";
slideHint.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
slideHint.font = [UIFont systemFontOfSize:20];
slideHint.textAlignment = NSTextAlignmentCenter;
slideHint.backgroundColor = [UIColor clearColor];
[bottomBar insertSubview:slideHint belowSubview:answerSlider];
}

• (void)sliderChanged:(UISlider *)sender {
if (sender.value >= 0.85) {
[sender removeTarget:nil action:NULL forControlEvents:UIControlEventAllEvents];
[self answerCall];
}
}

• (void)sliderReleased:(UISlider *)sender {
if (sender.value < 0.85) {
[UIView animateWithDuration:0.2 animations:^{
sender.value = 0.0;
}];
}
}

• (void)answerCall {
// Останавливаем рингтон и вибрацию
[ringtonePlayer stop];
[vibroTimer invalidate];
vibroTimer = nil;

// Убираем слайдер и ставим красную кнопку сброса
for (UIView *sub in self.view.subviews) {
if (sub.frame.origin.y > 200) {
[sub removeFromSuperview];
}
}

UIButton *endBtn = [UIButton buttonWithType:UIButtonTypeCustom];
endBtn.frame = CGRectMake(25, self.view.bounds.size.height - 80, self.view.bounds.size.width - 50, 52);
endBtn.backgroundColor = [UIColor colorWithRed:0.85 green:0.15 blue:0.15 alpha:1.0];
endBtn.layer.cornerRadius = 10.0;
[endBtn setTitle:@"Завершить" forState:UIControlStateNormal];
endBtn.titleLabel.font = [UIFont boldSystemFontOfSize:20];
[endBtn addTarget:self action:@selector(endCall) forControlEvents:UIControlEventTouchUpInside];
[self.view addSubview:endBtn];

// Запускаем таймер разговора
callSeconds = 0;
statusLabel.text = @"00:00";
callDurationTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(updateCallTimer) userInfo:nil repeats:YES];

// Переключаем звук в разговорный динамик (ухо) и играем запись голоса
AVAudioSession *session = [AVAudioSession sharedInstance];
[session setCategory:AVAudioSessionCategoryPlayAndRecord error:nil];
[session setActive:YES error:nil];

NSURL *voiceURL = [NSURL fileURLWithPath:@"/var/mobile/Media/voice.mp3"];
if (![[NSFileManager defaultManager] fileExistsAtPath:[voiceURL path]]) {
voiceURL = [NSURL fileURLWithPath:@"/var/mobile/Media/voice.m4a"];
}

if ([[NSFileManager defaultManager] fileExistsAtPath:[voiceURL path]]) {
voicePlayer = [[AVAudioPlayer alloc] initWithContentsOfURL:voiceURL error:nil];
[voicePlayer play];
}
}

• (void)updateCallTimer {
callSeconds++;
statusLabel.text = [NSString stringWithFormat:@"%02d:%02d", callSeconds / 60, callSeconds % 60];
}

• (void)endCall {
[ringtonePlayer stop];
[voicePlayer stop];
[vibroTimer invalidate];
[callDurationTimer invalidate];
callWindow.hidden = YES;
callWindow = nil;
}

@end

static void triggerFakeCall() {
// Будим заблокированный экран
id backlight = [%c(SBBacklightController) sharedInstance];
if ([backlight respondsToSelector:@selector(turnOnScreenFullyWithBacklightSource:)]) {
[backlight turnOnScreenFullyWithBacklightSource:1];
}

// Включаем громкий динамик для рингтона
AVAudioSession *session = [AVAudioSession sharedInstance];
[session setCategory:AVAudioSessionCategoryPlayback error:nil];
[session setActive:YES error:nil];

// Ищем рингтон: сначала /var/mobile/Media/ringtone.mp3, иначе первый .m4r из рингтонов iOS
NSURL *ringURL = [NSURL fileURLWithPath:@"/var/mobile/Media/ringtone.mp3"];
if (![[NSFileManager defaultManager] fileExistsAtPath:[ringURL path]]) {
NSString *ringDir = @"/var/mobile/Media/iTunes_Control/Ringtones";
NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:ringDir error:nil];
for (NSString *f in files) {
if ([f hasSuffix:@".m4r"]) {
ringURL = [NSURL fileURLWithPath:[ringDir stringByAppendingPathComponent:f]];
break;
}
}
}

if ([[NSFileManager defaultManager] fileExistsAtPath:[ringURL path]]) {
ringtonePlayer = [[AVAudioPlayer alloc] initWithContentsOfURL:ringURL error:nil];
ringtonePlayer.numberOfLoops = -1;
[ringtonePlayer play];
}

// Вибрация каждые 2 секунды
AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
vibroTimer = [NSTimer scheduledTimerWithTimeInterval:2.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
}];

// Показываем экран вызова поверх LockScreen
callWindow = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
callWindow.windowLevel = UIWindowLevelAlert + 100;
callWindow.rootViewController = [[FakeCallController alloc] init];
[callWindow makeKeyAndVisible];
}

@interface FakeCallActivatorListener : NSObject <LAListener>
@end

@implementation FakeCallActivatorListener
• (void)activator:(LAActivator *)activator receiveEvent:(LAEvent *)event {
[event setHandled:YES];
// Задержка 10 секунд после нажатия жеста, чтобы успеть заблокировать айфон
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
triggerFakeCall();
});
}
@end

%ctor {
[[%c(LAActivator) sharedInstance] registerListener:[FakeCallActivatorListener new] forName:@"com.uralmash.fakecall6"];
}