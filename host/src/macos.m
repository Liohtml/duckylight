// ScreenCaptureKit delivers samples on a dispatch queue. Keep only the newest image,
// or a short backlog of mono audio. No callback borrows memory from the Rust caller.
#import <AppKit/AppKit.h>
#import <CoreAudio/CoreAudio.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>

@interface DLStream : NSObject <SCStreamOutput, SCStreamDelegate>
@property (nonatomic, strong) NSCondition *lock;
@property (nonatomic, strong) SCStream *stream;
@property (nonatomic, strong) NSMutableData *data;
@property (nonatomic) BOOL stopped;
@end

@implementation DLStream
- (void)stop {
    [_lock lock];
    _stopped = YES;
    SCStream *stream = _stream;
    _stream = nil;
    [_lock signal];
    [_lock unlock];
    [stream stopCaptureWithCompletionHandler:nil];
}

- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    [self stop];
}

- (void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sample
        ofType:(SCStreamOutputType)type {
    if (!CMSampleBufferIsValid(sample)) return;
    if (type == SCStreamOutputTypeAudio) {
        const AudioStreamBasicDescription *format =
            CMAudioFormatDescriptionGetStreamBasicDescription(CMSampleBufferGetFormatDescription(sample));
        CMBlockBufferRef block = CMSampleBufferGetDataBuffer(sample);
        if (!block || !format || format->mFormatID != kAudioFormatLinearPCM ||
            !(format->mFormatFlags & kAudioFormatFlagIsFloat) || format->mBitsPerChannel != 32 ||
            format->mChannelsPerFrame != 1 || format->mSampleRate != 48000) {
            [self stop];
            return;
        }
        size_t bytes = CMBlockBufferGetDataLength(block);
        if (!bytes || bytes > 48000 || bytes % sizeof(float)) return;
        [_lock lock];
        // At most a quarter of a second of 48 kHz float samples.
        if (_data.length + bytes > 48000) _data.length = 0;
        size_t start = _data.length;
        [_data increaseLengthBy:bytes];
        if (CMBlockBufferCopyDataBytes(block, 0, bytes, (uint8_t *)_data.mutableBytes + start))
            _data.length = start;
        [_lock signal];
        [_lock unlock];
    } else if (type == SCStreamOutputTypeScreen) {
        NSArray *attachments = (__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample, false);
        NSNumber *status = attachments.firstObject[SCStreamFrameInfoStatus];
        CVPixelBufferRef pixels = CMSampleBufferGetImageBuffer(sample);
        if (!pixels || !status || status.integerValue != SCFrameStatusComplete ||
            CVPixelBufferGetPixelFormatType(pixels) != kCVPixelFormatType_32BGRA ||
            CVPixelBufferLockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly)) return;
        size_t row = CVPixelBufferGetWidth(pixels) * 4, height = CVPixelBufferGetHeight(pixels);
        size_t stride = CVPixelBufferGetBytesPerRow(pixels);
        const uint8_t *base = CVPixelBufferGetBaseAddress(pixels);
        if (base && row <= stride) {
            [_lock lock];
            _data.length = row * height;
            uint8_t *dest = _data.mutableBytes;
            for (size_t y = 0; y < height; y++) memcpy(dest + y * row, base + y * stride, row);
            [_lock signal];
            [_lock unlock];
        }
        CVPixelBufferUnlockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly);
    }
}
@end

// Called before the mode starts, so permission is never requested just for opening the app.
bool dl_permission(void) {
    return CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess();
}

// A width of zero selects system audio. Only register the output the mode actually uses.
void *dl_open(CGDirectDisplayID displayID, uint32_t width, uint32_t height) {
    @autoreleasepool {
        DLStream *sink = [DLStream new];
        sink.lock = [NSCondition new];
        sink.data = [NSMutableData data];
        [SCShareableContent getShareableContentExcludingDesktopWindows:YES onScreenWindowsOnly:YES
            completionHandler:^(SCShareableContent *content, NSError *error) {
                if (error) { [sink stop]; return; }
                SCDisplay *display = nil;
                for (SCDisplay *d in content.displays) {
                    if (d.displayID == displayID) { display = d; break; }
                }
                if (!display) { [sink stop]; return; }
                SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:display excludingWindows:@[]];
                SCStreamConfiguration *cfg = [SCStreamConfiguration new];
                cfg.width = width ?: 2;
                cfg.height = height ?: 2;
                cfg.minimumFrameInterval = CMTimeMake(1, width ? 30 : 1);
                cfg.showsCursor = NO;
                cfg.pixelFormat = kCVPixelFormatType_32BGRA;
                cfg.colorSpaceName = kCGColorSpaceSRGB;
                cfg.capturesAudio = width == 0;
                cfg.channelCount = 1;
                cfg.sampleRate = 48000;
                SCStream *stream = [[SCStream alloc] initWithFilter:filter configuration:cfg delegate:sink];
                SCStreamOutputType type = width ? SCStreamOutputTypeScreen : SCStreamOutputTypeAudio;
                dispatch_queue_t queue = dispatch_queue_create("duckylight.capture", DISPATCH_QUEUE_SERIAL);
                if (![stream addStreamOutput:sink type:type sampleHandlerQueue:queue error:nil]) {
                    [sink stop];
                    return;
                }
                [sink.lock lock];
                // The user may already have switched modes while displays were enumerated.
                if (!sink.stopped) {
                    sink.stream = stream;
                    [stream startCaptureWithCompletionHandler:^(NSError *err) {
                        if (err) [sink stop];
                    }];
                }
                [sink.lock unlock];
            }];
        return (__bridge_retained void *)sink;
    }
}

// Return bytes copied, zero on timeout, or -1 on failure. Static screens may not send
// another frame for minutes, so reading an image does not consume it.
intptr_t dl_read(void *handle, void *dest, size_t capacity, bool audio) {
    @autoreleasepool {
        DLStream *sink = (__bridge DLStream *)handle;
        [sink.lock lock];
        if (!sink.data.length && !sink.stopped) {
            NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:audio ? 0.1 : 2.0];
            while (!sink.data.length && !sink.stopped && [sink.lock waitUntilDate:deadline]) {}
        }
        intptr_t result = -1;
        if (!sink.stopped && sink.data.length <= capacity) {
            result = sink.data.length;
            if (result) memcpy(dest, sink.data.bytes, result);
            if (audio) sink.data.length = 0;
        }
        [sink.lock unlock];
        return result;
    }
}

void dl_close(void *handle) {
    @autoreleasepool {
        DLStream *sink = (__bridge_transfer DLStream *)handle;
        [sink stop];
    }
}

uint32_t dl_output_device(void) {
    AudioObjectPropertyAddress addr = { kAudioHardwarePropertyDefaultOutputDevice,
        kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain };
    AudioDeviceID device = kAudioObjectUnknown;
    UInt32 size = sizeof(device);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &addr, 0, NULL, &size, &device))
        return kAudioObjectUnknown;
    return device;
}

// The status item listener is off the main thread. A hidden NSWindow might never draw
// the next egui frame, so bring it forward on AppKit's queue.
void dl_show_window(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        for (NSWindow *window in NSApp.windows) {
            if ([window.title isEqualToString:@"duckylight"] && window.canBecomeKeyWindow) {
                [NSApp activateIgnoringOtherApps:YES];
                [window makeKeyAndOrderFront:nil];
                break;
            }
        }
    });
}

// tray-icon handles physical mouse events in an NSView over the button. VoiceOver
// and other accessibility clients invoke the underlying button's action directly.
@interface DLStatusAction : NSObject
@end
@implementation DLStatusAction
+ (void)show:(id)sender {
    dl_show_window();
}
@end

void dl_configure_status_item(const void *item) {
    NSStatusItem *status = (__bridge NSStatusItem *)item;
    status.button.target = DLStatusAction.class;
    status.button.action = @selector(show:);
    status.button.accessibilityLabel = @"duckylight öffnen";
}
