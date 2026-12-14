// Offline mono mix of the eleven parts. Envelope times and levels come from
// the live instruments. Wrap release tails into the start of the loop.
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define RATE 22050
static double wave(int kind, double phase) {
    static uint32_t noise = 13;
    switch (kind) {
        case 0: return sin(phase * 6.283185307179586);
        case 1: return 1 - 4 * fabs(phase - 0.5);
        case 2: return phase * 2 - 1;
        case 3: return phase < 0.5 ? 1 : -1;
        default:
            noise = noise * 1664525u + 1013904223u;
            return noise / 2147483648.0 - 1;
    }
}

int main(void) {
    double steps, tempo;
    if (scanf("%lf%lf", &steps, &tempo) != 2 || tempo <= 0) return 1;
    int length = (int)lround(steps * RATE / tempo);
    if (length <= 0 || length > RATE * 300) return 1;
    float *mix = calloc(length, sizeof(float));
    if (!mix) return 1;
    for (int i = 0; i < 11; ++i) {
        double attack, decay, sustain, release, level;
        int kind, voices, notes;
        if (scanf("%d%lf%lf%lf%lf%lf%d%d", &kind, &attack, &decay, &sustain,
                  &release, &level, &voices, &notes) != 8) return 1;
        for (int n = 0; n < notes; ++n) {
            double start, pitch, duration, velocity;
            if (scanf("%lf%lf%lf%lf",&start,&pitch,&duration,&velocity) != 4 || start < 0) return 1;
            int offset = (int)lround(start * RATE / tempo);
            double hold = duration / tempo;
            double delta = (440.0 / RATE) * exp2((pitch - 69) / 12);
            double phase = 0;
            for (int j = 0; j < (hold + release) * RATE; ++j) {
                double t = (double)j / RATE, a = fmin(t, hold);
                double amp = a < attack ? a / attack :
                    a < attack + decay ? 1 - (1-sustain)*(a-attack)/decay : sustain;
                if (t > hold) amp *= 1 - (t - hold) / release;
                mix[(offset + j) % length] += level * velocity * amp * wave(kind, phase);
                phase += delta;
                phase -= floor(phase);
            }
        }
    }
    // Smooth peaks before quantization. Short edge fades avoid clicks
    // when the final ADPCM block includes padding.
    for (int i = 0; i < length; ++i) {
        double fade = fmin(1, fmin(i, length-1-i) / 80.0);
        int16_t sample = (int16_t)lround(29900 * fade * tanh(mix[i]));
        if (fwrite(&sample, sizeof sample, 1, stdout) != 1) return 1;
    }
    free(mix);
    return 0;
}
