#import "IOSToolsInternal.h"
#import <AVFoundation/AVFoundation.h>

@interface IOSToolsAudioObserver : NSObject
@end

@implementation IOSToolsAudioObserver

- (instancetype)init
{
	self = [super init];

	if (self)
	{
		NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
		AVAudioSession *session = [AVAudioSession sharedInstance];
		[center addObserver:self selector:@selector(interrupted:) name:AVAudioSessionInterruptionNotification object:session];
		[center addObserver:self selector:@selector(routeChanged:) name:AVAudioSessionRouteChangeNotification object:session];
	}

	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)interrupted:(NSNotification *)notification
{
	NSUInteger type = [notification.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue];
	NSUInteger options = [notification.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue];
	bool began = type == AVAudioSessionInterruptionTypeBegan;
	bool shouldResume = !began && (options & AVAudioSessionInterruptionOptionShouldResume) != 0;

	iostools_emit(@"audio_interruption", @{@"began": @(began), @"shouldResume": @(shouldResume)});
}

- (void)routeChanged:(NSNotification *)notification
{
	NSUInteger reason = [notification.userInfo[AVAudioSessionRouteChangeReasonKey] unsignedIntegerValue];
	iostools_emit(@"audio_route", @{@"reason": @(reason), @"headphones": @(iostools_audio_headphones_connected())});
}

@end

static IOSToolsAudioObserver *iostools_audio_observer = nil;

bool iostools_audio_set_category(int category, bool mixWithOthers)
{
	AVAudioSessionCategory value = AVAudioSessionCategoryAmbient;

	switch (category)
	{
		case 1:
			value = AVAudioSessionCategorySoloAmbient;
			break;
		case 2:
			value = AVAudioSessionCategoryPlayback;
			break;
		case 3:
			value = AVAudioSessionCategoryRecord;
			break;
		case 4:
			value = AVAudioSessionCategoryPlayAndRecord;
			break;
		default:
			break;
	}

	AVAudioSessionCategoryOptions options = 0;

	if (mixWithOthers && value != AVAudioSessionCategoryAmbient && value != AVAudioSessionCategorySoloAmbient)
		options |= AVAudioSessionCategoryOptionMixWithOthers;

	if (value == AVAudioSessionCategoryPlayAndRecord)
		options |= AVAudioSessionCategoryOptionDefaultToSpeaker;

	return [[AVAudioSession sharedInstance] setCategory:value withOptions:options error:nil];
}

bool iostools_audio_set_active(bool active)
{
	return [[AVAudioSession sharedInstance] setActive:active withOptions:active ? 0 : AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:nil];
}

bool iostools_audio_other_audio_playing(void)
{
	return [AVAudioSession sharedInstance].isOtherAudioPlaying;
}

double iostools_audio_output_volume(void)
{
	return [AVAudioSession sharedInstance].outputVolume;
}

bool iostools_audio_headphones_connected(void)
{
	for (AVAudioSessionPortDescription *output in [AVAudioSession sharedInstance].currentRoute.outputs)
	{
		NSString *port = output.portType;

		if ([port isEqualToString:AVAudioSessionPortHeadphones] || [port isEqualToString:AVAudioSessionPortBluetoothA2DP] || [port isEqualToString:AVAudioSessionPortBluetoothHFP] || [port isEqualToString:AVAudioSessionPortBluetoothLE] || [port isEqualToString:AVAudioSessionPortUSBAudio])
			return true;
	}

	return false;
}

void iostools_audio_start_monitoring(void)
{
	iostools_main(^{
		if (iostools_audio_observer == nil)
			iostools_audio_observer = [[IOSToolsAudioObserver alloc] init];
	});
}

char *iostools_audio_latency_info(void)
{
	AVAudioSession *session = [AVAudioSession sharedInstance];
	NSString *route = @"unknown";
	NSString *routeName = @"";
	BOOL bluetooth = NO;
	BOOL wired = NO;
	BOOL speaker = NO;
	BOOL usb = NO;
	BOOL airplay = NO;

	AVAudioSessionPortDescription *output = session.currentRoute.outputs.firstObject;
	if (output != nil)
	{
		NSString *port = output.portType;
		routeName = output.portName ?: @"";
		if ([port isEqualToString:AVAudioSessionPortBuiltInSpeaker] || [port isEqualToString:AVAudioSessionPortBuiltInReceiver])
		{
			route = @"speaker";
			speaker = YES;
		}
		else if ([port isEqualToString:AVAudioSessionPortHeadphones])
		{
			route = @"wired";
			wired = YES;
		}
		else if ([port isEqualToString:AVAudioSessionPortBluetoothA2DP] || [port isEqualToString:AVAudioSessionPortBluetoothHFP] || [port isEqualToString:AVAudioSessionPortBluetoothLE])
		{
			route = @"bluetooth";
			bluetooth = YES;
		}
		else if ([port isEqualToString:AVAudioSessionPortUSBAudio])
		{
			route = @"usb";
			usb = YES;
		}
		else if ([port isEqualToString:AVAudioSessionPortAirPlay])
		{
			route = @"airplay";
			airplay = YES;
		}
		else if ([port isEqualToString:AVAudioSessionPortHDMI])
		{
			route = @"hdmi";
		}
		else if ([port isEqualToString:AVAudioSessionPortCarAudio])
		{
			route = @"car";
		}
	}

	double outputLatency = session.outputLatency;
	double buffer = session.IOBufferDuration;
	NSDictionary *info = @{
		@"route": route,
		@"routeName": routeName,
		@"bluetooth": @(bluetooth),
		@"wired": @(wired),
		@"speaker": @(speaker),
		@"usb": @(usb),
		@"airplay": @(airplay),
		@"sampleRate": @(session.sampleRate),
		@"outputLatencyMs": @(outputLatency * 1000.0),
		@"inputLatencyMs": @(session.inputLatency * 1000.0),
		@"bufferMs": @(buffer * 1000.0),
		@"estimatedMs": @((outputLatency + buffer) * 1000.0),
		@"outputChannels": @(session.outputNumberOfChannels)
	};
	NSData *data = [NSJSONSerialization dataWithJSONObject:info options:0 error:nil];
	return iostools_copy(data != nil ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"{}");
}

bool iostools_audio_set_preferred_buffer(double seconds)
{
	NSError *error = nil;
	return [[AVAudioSession sharedInstance] setPreferredIOBufferDuration:MAX(0.001, seconds) error:&error] && error == nil;
}

bool iostools_audio_set_preferred_sample_rate(double rate)
{
	NSError *error = nil;
	return [[AVAudioSession sharedInstance] setPreferredSampleRate:rate error:&error] && error == nil;
}
