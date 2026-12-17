// Feed Core Media samples through the real ScreenCaptureKit delegate without recording
// the desktop or microphone. Run on macOS, see docs/releasing.md.
#import "../src/macos.m"
#include <assert.h>

static DLStream *newSink(void) {
    DLStream *sink = [DLStream new];
    sink.lock = [NSCondition new];
    sink.data = [NSMutableData data];
    return sink;
}

static void screen(void) {
    DLStream *sink = newSink();
    CVPixelBufferRef pixels;
    NSDictionary *attrs = @{(id)kCVPixelBufferBytesPerRowAlignmentKey: @64};
    assert(CVPixelBufferCreate(NULL, 2, 2, kCVPixelFormatType_32BGRA, (__bridge CFDictionaryRef)attrs, &pixels) == 0);
    assert(CVPixelBufferLockBaseAddress(pixels, 0) == 0);
    uint8_t *base = CVPixelBufferGetBaseAddress(pixels);
    size_t stride = CVPixelBufferGetBytesPerRow(pixels);
    assert(stride > 8);
    const uint8_t bgra[] = {0,0,255,255, 0,255,0,255, 255,0,0,255, 0,0,0,255};
    memcpy(base, bgra, 8);
    memcpy(base + stride, bgra + 8, 8);
    CVPixelBufferUnlockBaseAddress(pixels, 0);
    CMVideoFormatDescriptionRef desc;
    assert(CMVideoFormatDescriptionCreateForImageBuffer(NULL, pixels, &desc) == 0);
    CMSampleTimingInfo timing = { CMTimeMake(1, 30), kCMTimeZero, kCMTimeInvalid };
    CMSampleBufferRef sample;
    assert(CMSampleBufferCreateReadyWithImageBuffer(NULL, pixels, desc, &timing, &sample) == 0);
    NSArray *attachments = (__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample, true);
    attachments.firstObject[SCStreamFrameInfoStatus] = @(SCFrameStatusComplete);
    [sink stream:sink.stream didOutputSampleBuffer:sample ofType:SCStreamOutputTypeScreen];
    CFRelease(sample);
    CFRelease(desc);
    CVPixelBufferRelease(pixels);
    uint8_t out[sizeof(bgra)];
    for (int i = 0; i < 2; i++) {
        assert(dl_read((__bridge void *)sink, out, sizeof(out), false) == sizeof(out));
        assert(memcmp(out, bgra, sizeof(out)) == 0);
    }
    puts("screen: padded rows, complete frame and static replay OK");
}

static void audio(void) {
    DLStream *sink = newSink();
    const float mono[] = {0, 0.5, 1, -0.5};
    AudioStreamBasicDescription fmt = {
        .mSampleRate = 48000, .mFormatID = kAudioFormatLinearPCM,
        .mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved,
        .mBytesPerPacket = 4, .mFramesPerPacket = 1, .mBytesPerFrame = 4, .mChannelsPerFrame = 1, .mBitsPerChannel = 32
    };
    CMAudioFormatDescriptionRef desc;
    assert(CMAudioFormatDescriptionCreate(NULL, &fmt, 0, NULL, 0, NULL, NULL, &desc) == 0);
    CMBlockBufferRef block;
    assert(CMBlockBufferCreateWithMemoryBlock(NULL, (void *)mono, sizeof(mono), kCFAllocatorNull,
                                            NULL, 0, sizeof(mono), 0, &block) == 0);
    CMSampleBufferRef sample;
    assert(CMAudioSampleBufferCreateReadyWithPacketDescriptions(NULL, block, desc, 4, kCMTimeZero, NULL, &sample) == 0);
    [sink stream:sink.stream didOutputSampleBuffer:sample ofType:SCStreamOutputTypeAudio];
    CFRelease(sample);
    CFRelease(block);
    CFRelease(desc);
    float out[4];
    assert(dl_read((__bridge void *)sink, out, sizeof(out), true) == sizeof(out));
    assert(memcmp(out, mono, sizeof(out)) == 0);
    assert(dl_read((__bridge void *)sink, out, sizeof(out), true) == 0);
    [sink stop];
    assert(dl_read((__bridge void *)sink, out, sizeof(out), true) == -1);
    puts("audio: float samples, consumption, timeout and stop OK");
}

int main(void) {
    @autoreleasepool {
        screen();
        audio();
    }
}
