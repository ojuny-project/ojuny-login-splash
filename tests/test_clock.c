#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <time.h>

#include "anim.h"
#include "util.h"

static struct timespec monotonic_time = {.tv_sec = 100, .tv_nsec = 0};
static struct timespec realtime_time = {.tv_sec = 1000, .tv_nsec = 0};
static clockid_t last_clock;
static int clock_fails;

int clock_gettime(clockid_t clock_id, struct timespec *value) {
    last_clock = clock_id;
    if (clock_fails) {
        return -1;
    }
    if (clock_id == CLOCK_MONOTONIC) {
        *value = monotonic_time;
    } else {
        *value = realtime_time;
    }
    return 0;
}

static void close_to(double actual, double expected) {
    if (fabs(actual - expected) > 1e-9) {
        fprintf(stderr, "expected %.9f, got %.9f\n", expected, actual);
        assert(0);
    }
}

/* INVENTORY: anim.7.1 */
static void test_monotonic_source(void) {
    clock_fails = 0;
    monotonic_time.tv_sec = 100;
    monotonic_time.tv_nsec = 0;
    close_to(now_monotonic(), 100.0);
    assert(last_clock == CLOCK_MONOTONIC);
}

/* INVENTORY: anim.7.2 */
static void test_clock_failure(void) {
    clock_fails = 1;
    assert(now_monotonic() == 0.0);
    clock_fails = 0;
}

/* INVENTORY: anim.7.3 */
static void test_realtime_jump_ignored(void) {
    clock_fails = 0;
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    monotonic_time.tv_sec = 100;
    monotonic_time.tv_nsec = 0;
    anim_start(&anim, now_monotonic());

    monotonic_time.tv_nsec = 500000000;
    AnimFrame first = anim_sample(&anim, now_monotonic());

    realtime_time.tv_sec = 999999;
    AnimFrame second = anim_sample(&anim, now_monotonic());

    close_to(first.angle, second.angle);
    close_to(first.alpha, second.alpha);
    close_to(first.scale, second.scale);
    assert(last_clock == CLOCK_MONOTONIC);
}

int main(void) {
    test_monotonic_source();
    test_clock_failure();
    test_realtime_jump_ignored();
    printf("clock tests passed\n");
    return 0;
}
