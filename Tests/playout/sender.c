// Local test fixture. Link against the sibling project's test build of TailRTC.
// Keep the RTP bounds at 0..20 ms, the same as a normal low-RTT desktop session.
#include "tailrtc_internal.h"
#include <stdio.h>
#include <unistd.h>

int main(int argc, char **argv) {
    if (argc != 3) return 1;
    const char *ips[] = {argv[1]};
    FILE *file = fopen(argv[2], "rb");
    if (!file) return 2;
    unsigned char data[8192];
    size_t len = fread(data, 1, sizeof(data), file);
    fclose(file);
    if (!len || len == sizeof(data)) return 3;

    char sdp[65536] = {0}, answer[65536] = {0};
    if (!fread(sdp, 1, sizeof(sdp) - 1, stdin)) return 4;
    tailrtc_config_t config = {0};
    tailrtc_t *rtc = tailrtc_create(&config);
    if (!rtc || tailrtc_handle_offer(rtc, sdp, ips, 1, answer, sizeof(answer)) < 0) return 5;
    printf("%sEND\n", answer);
    fflush(stdout);
    for (int i = 0; i < 800 && !atomic_load(&rtc->connected); ++i) usleep(10000);
    if (!atomic_load(&rtc->connected)) return 6;

    tailrtc_video_frame_t frame = {
        .codec = TAILRTC_CODEC_H264, .data = data, .len = len, .is_keyframe = 1
    };
    for (int i = 0; i < 320; ++i) {
        frame.rtp_timestamp_90khz = 2000000u + 4500u * i;
        tailrtc_rtp_sender_set_playout_delay_bounds(&rtc->rtp_sender, 0, 2);
        if (tailrtc_send_video_frame_ex(rtc, &frame) <= 0) return 7;
        usleep(50000);
    }
    tailrtc_destroy(rtc);
    return 0;
}
