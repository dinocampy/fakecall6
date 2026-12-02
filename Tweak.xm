
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <libactivator/libactivator.h>
#import <dispatch/dispatch.h>

@interface SBBacklightController : NSObject
+ (id)sharedInstance;
- (void)turnOnScreenFullyWithBacklightSource:(int)source;
@end

static UIWindow *callWindow = nil;
static UIWindow *previousWindow = nil;

static AVAudioPlayer *ringtonePlayer = nil;
static AVAudioPlayer *voicePlayer = nil;

static NSTimer *vibrationTimer = nil;
static NSTimer *durationTimer = nil;

static UILabel *statusLabel = nil;

static BOOL callPending = NO;
static BOOL callActive = NO;

static int callSeconds = 0;

static NSString *const kRingtonePath =
    @"/var/mobile/Media/ringtone.mp3";

static NSString *const kVoicePath =
    @"/var/mobile/Media/voice.mp3";

@interface FakeCallController : UIViewController
- (void)sliderChanged:(UISlider *)sender;
- (void)sliderReleased:(UISlider *)sender;
- (void)answerCall;
- (void)endCall;
- (void)updateCallTimer;
- (void)repeatVibration;
@end

@implementation FakeCallController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.view.backgroundColor = [UIColor blackColor];

    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;

    // Caller information

    UIView *topBar = [[UIView alloc]
        initWithFrame:CGRectMake(0, 20, width, 100)];

    topBar.backgroundColor =
        [UIColor colorWithWhite:0.08 alpha:1.0];

    [self.view addSubview:topBar];

    UILabel *callerLabel = [[UILabel alloc]
        initWithFrame:CGRectMake(15, 10, width - 30, 45)];

    callerLabel.text = @"Мама";
    callerLabel.textColor = [UIColor whiteColor];
    callerLabel.font =
        [UIFont fontWithName:@"HelveticaNeue-Light" size:34];

    callerLabel.textAlignment = NSTextAlignmentCenter;
    callerLabel.backgroundColor = [UIColor clearColor];

    [topBar addSubview:callerLabel];

    statusLabel = [[UILabel alloc]
        initWithFrame:CGRectMake(15, 58, width - 30, 25)];

    statusLabel.text = @"мобильный";
    statusLabel.textColor =
        [UIColor colorWithWhite:0.8 alpha:1.0];

    statusLabel.font = [UIFont systemFontOfSize:17];
    statusLabel.textAlignment = NSTextAlignmentCenter;
    statusLabel.backgroundColor = [UIColor clearColor];

    [topBar addSubview:statusLabel];

    // Answer slider

    UIView *bottomBar = [[UIView alloc]
        initWithFrame:CGRectMake(0, height - 100, width, 100)];

    bottomBar.backgroundColor =
        [UIColor colorWithWhite:0.08 alpha:1.0];

    bottomBar.tag = 1001;

    [self.view addSubview:bottomBar];

    UILabel *hint = [[UILabel alloc]
        initWithFrame:CGRectMake(25, 28, width - 50, 40)];

    hint.text = @"Ответить >";
    hint.textColor = [UIColor whiteColor];
    hint.font = [UIFont systemFontOfSize:20];
    hint.textAlignment = NSTextAlignmentCenter;
    hint.backgroundColor = [UIColor clearColor];

    [bottomBar addSubview:hint];

    UISlider *slider = [[UISlider alloc]
        initWithFrame:CGRectMake(25, 25, width - 50, 45)];

    slider.minimumValue = 0.0;
    slider.maximumValue = 1.0;
    slider.value = 0.0;

    [slider addTarget:self
        action:@selector(sliderChanged:)
        forControlEvents:UIControlEventValueChanged];

    [slider addTarget:self
        action:@selector(sliderReleased:)
        forControlEvents:UIControlEventTouchUpInside |
                        UIControlEventTouchUpOutside];

    [bottomBar addSubview:slider];

    // Initial vibration

    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);

    vibrationTimer =
        [NSTimer scheduledTimerWithTimeInterval:2.0
            target:self
            selector:@selector(repeatVibration)
            userInfo:nil
            repeats:YES];
}

- (void)repeatVibration {
    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
}

- (void)sliderChanged:(UISlider *)sender {
    if (sender.value >= 0.85) {
        [sender removeTarget:self
            action:@selector(sliderChanged:)
            forControlEvents:UIControlEventValueChanged];

        [self answerCall];
    }
}

- (void)sliderReleased:(UISlider *)sender {
    if (sender.value < 0.85) {
        [UIView animateWithDuration:0.2 animations:^{
            sender.value = 0.0;
        }];
    }
}

- (void)answerCall {
    [ringtonePlayer stop];

    [vibrationTimer invalidate];
    vibrationTimer = nil;

    UIView *bottomBar =
        [self.view viewWithTag:1001];

    [bottomBar removeFromSuperview];

    callSeconds = 0;

    statusLabel.text = @"00:00";

    UIButton *endButton =
        [UIButton buttonWithType:UIButtonTypeCustom];

    endButton.frame = CGRectMake(
        25,
        self.view.bounds.size.height - 80,
        self.view.bounds.size.width - 50,
        52
    );

    endButton.backgroundColor =
        [UIColor colorWithRed:0.85
                        green:0.15
                         blue:0.15
                        alpha:1.0];

    [endButton setTitle:@"Завершить"
        forState:UIControlStateNormal];

    endButton.titleLabel.font =
        [UIFont boldSystemFontOfSize:20];

    [endButton addTarget:self
        action:@selector(endCall)
        forControlEvents:UIControlEventTouchUpInside];

    [self.view addSubview:endButton];

    durationTimer =
        [NSTimer scheduledTimerWithTimeInterval:1.0
            target:self
            selector:@selector(updateCallTimer)
            userInfo:nil
            repeats:YES];

    // Voice playback

    AVAudioSession *session =
        [AVAudioSession sharedInstance];

    [session setCategory:AVAudioSessionCategoryPlayAndRecord
        error:nil];

    [session setActive:YES error:nil];

    NSString *voicePath = kVoicePath;

    if (![[NSFileManager defaultManager]
        fileExistsAtPath:voicePath]) {

        voicePath = @"/var/mobile/Media/voice.m4a";
    }

    if ([[NSFileManager defaultManager]
        fileExistsAtPath:voicePath]) {

        NSURL *voiceURL =
            [NSURL fileURLWithPath:voicePath];

        voicePlayer =
            [[AVAudioPlayer alloc]
                initWithContentsOfURL:voiceURL
                error:nil];

        [voicePlayer prepareToPlay];
        [voicePlayer play];
    }
}

- (void)updateCallTimer {
    callSeconds++;

    statusLabel.text =
        [NSString stringWithFormat:@"%02d:%02d",
            callSeconds / 60,
            callSeconds % 60];
}

- (void)endCall {
    [ringtonePlayer stop];
    [voicePlayer stop];

    [vibrationTimer invalidate];
    [durationTimer invalidate];

    vibrationTimer = nil;
    durationTimer = nil;

    ringtonePlayer = nil;
    voicePlayer = nil;

    [[AVAudioSession sharedInstance]
        setActive:NO error:nil];

    callActive = NO;

    callWindow.hidden = YES;
    callWindow = nil;

    statusLabel = nil;

    if (previousWindow != nil) {
        [previousWindow makeKeyWindow];
        previousWindow = nil;
    }
}

@end

// MARK: - Call engine

static void triggerFakeCall(void) {
    if (callActive || callWindow != nil) {
        return;
    }

    callPending = NO;
    callActive = YES;

    // Wake display

    Class backlightClass =
        %c(SBBacklightController);

    if (backlightClass != nil) {
        id backlight =
            [backlightClass sharedInstance];

        if ([backlight respondsToSelector:
            @selector(turnOnScreenFullyWithBacklightSource:)]) {

            [backlight
                turnOnScreenFullyWithBacklightSource:1];
        }
    }

    // Ringtone

    AVAudioSession *session =
        [AVAudioSession sharedInstance];

    [session setCategory:AVAudioSessionCategoryPlayback
        error:nil];

    [session setActive:YES error:nil];

    NSString *ringPath = kRingtonePath;

    if (![[NSFileManager defaultManager]
        fileExistsAtPath:ringPath]) {

        ringPath = nil;

        NSString *ringDirectory =
            @"/var/mobile/Media/iTunes_Control/Ringtones";

        NSArray *files =
            [[NSFileManager defaultManager]
                contentsOfDirectoryAtPath:ringDirectory
                error:nil];

        for (NSString *file in files) {
            if ([[file lowercaseString] hasSuffix:@".m4r"]) {
                ringPath =
                    [ringDirectory stringByAppendingPathComponent:file];
                break;
            }
        }
    }

    if (ringPath != nil) {
        NSURL *ringURL =
            [NSURL fileURLWithPath:ringPath];

        ringtonePlayer =
            [[AVAudioPlayer alloc]
                initWithContentsOfURL:ringURL
                error:nil];

        ringtonePlayer.numberOfLoops = -1;

        [ringtonePlayer prepareToPlay];
        [ringtonePlayer play];
    }

    // Create call window

    previousWindow =
        [[UIApplication sharedApplication] keyWindow];

    callWindow =
        [[UIWindow alloc]
            initWithFrame:[[UIScreen mainScreen] bounds]];

    callWindow.windowLevel = UIWindowLevelAlert + 100;

    FakeCallController *controller =
        [[FakeCallController alloc] init];

    callWindow.rootViewController = controller;

    [callWindow makeKeyAndVisible];
}

// MARK: - Activator

@interface FakeCallActivatorListener : NSObject <LAListener>
@end

@implementation FakeCallActivatorListener

+ (NSString *)localizedTitle {
    return @"FakeCall6";
}

+ (NSString *)localizedGroup {
    return @"FakeCall6";
}

+ (BOOL)isEnabled {
    return YES;
}

- (void)activator:(LAActivator *)activator
    receiveEvent:(LAEvent *)event {

    [event setHandled:YES];

    if (callPending || callActive) {
        return;
    }

    callPending = YES;

    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(10.0 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{

            if (!callPending || callActive) {
                return;
            }

            triggerFakeCall();
        }
    );
}

@end

// MARK: - Initialization

%ctor {
    @autoreleasepool {
        [[%c(LAActivator) sharedInstance]
            registerListener:[FakeCallActivatorListener new]
            forName:@"com.uralmash.fakecall6"];
    }
}
