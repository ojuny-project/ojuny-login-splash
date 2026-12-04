#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

#include "anim.h"
#include "util.h"

#define TEST_PI 3.14159265358979323846

/* INVENTORY: build.9.3 */
static void close_to(double actual, double expected, double tolerance) {
    if (fabs(actual - expected) > tolerance) {
        fprintf(stderr, "expected %.6f, got %.6f\n", expected, actual);
        assert(0);
    }
}

/* INVENTORY: build.9.1 */
static void test_rotation(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 100.0);

    /* INVENTORY: anim.2.4 */
    /* INVENTORY: anim.4.2 */
    AnimFrame frame = anim_sample(&anim, 100.0);
    close_to(frame.angle, 0.0, 1e-9);
    close_to(frame.alpha, 0.0, 1e-9);
    close_to(frame.scale, 1.0, 1e-9);
    assert(!frame.done);

    /* INVENTORY: anim.4.1 */
    frame = anim_sample(&anim, 100.15);
    close_to(frame.alpha, 0.5, 1e-9);

    /* INVENTORY: anim.3.1 */
    /* INVENTORY: anim.3.3 */
    frame = anim_sample(&anim, 100.35);
    close_to(frame.angle, TEST_PI / 6.0, 1e-9);
    close_to(frame.alpha, 1.0, 1e-9);

    /* INVENTORY: anim.3.2 */
    /* INVENTORY: anim.3.4 */
    /* INVENTORY: anim.3.8 */
    /* INVENTORY: anim.4.3 */
    frame = anim_sample(&anim, 100.7);
    close_to(frame.angle, TEST_PI / 3.0, 1e-9);
    close_to(frame.alpha, 1.0, 1e-9);

    frame = anim_sample(&anim, 100.9);
    close_to(frame.angle, TEST_PI / 3.0, 1e-9);

    frame = anim_sample(&anim, 101.0);
    close_to(frame.angle, TEST_PI / 3.0, 1e-9);

    frame = anim_sample(&anim, 101.35);
    close_to(frame.angle, TEST_PI / 2.0, 1e-9);
}

/* INVENTORY: build.9.2 */
static void test_fade(void) {
    Anim anim;
    anim_init(&anim, 2.0, 0.0);
    anim_start(&anim, 50.0);

    /* INVENTORY: anim.5.2 */
    /* INVENTORY: anim.5.3 */
    /* INVENTORY: anim.5.4 */
    AnimFrame frame = anim_sample(&anim, 50.0);
    close_to(frame.alpha, 0.0, 1e-9);
    close_to(frame.scale, 0.85, 1e-9);
    assert(!frame.done);

    frame = anim_sample(&anim, 51.0);
    close_to(frame.alpha, 0.5, 1e-9);
    close_to(frame.scale, 0.925, 1e-9);
    assert(!frame.done);

    /* INVENTORY: anim.5.7 */
    frame = anim_sample(&anim, 52.0);
    close_to(frame.alpha, 1.0, 1e-9);
    close_to(frame.scale, 1.0, 1e-9);
    assert(frame.done);
}

/* INVENTORY: anim.1.1 */
static void test_init(void) {
    Anim anim;
    memset(&anim, 0x5a, sizeof(anim));
    anim_init(&anim, 2.0, 0.4);
    assert(anim.start == 0.0);
    assert(anim.fade == 2.0);
    assert(anim.fade_in == 0.4);
    assert(!anim.started);
}

/* INVENTORY: anim.1.2 */
static void test_rotation_without_fades(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.0);
    anim_start(&anim, 10.0);
    AnimFrame frame = anim_sample(&anim, 10.0);
    close_to(frame.alpha, 1.0, 1e-9);
    close_to(frame.scale, 1.0, 1e-9);
    assert(!frame.done);
}

/* INVENTORY: anim.1.3 */
static void test_init_leaves_unstarted(void) {
    Anim anim;
    anim_init(&anim, 0.5, 0.5);
    assert(!anim.started);
}

/* INVENTORY: anim.2.1 */
static void test_before_start_with_fade(void) {
    Anim anim;
    anim_init(&anim, 0.5, 0.5);
    AnimFrame frame = anim_sample(&anim, 0.0);
    close_to(frame.alpha, 0.0, 1e-9);
    close_to(frame.scale, 1.0, 1e-9);
}

/* INVENTORY: anim.2.2 */
static void test_before_start_without_fade(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.0);
    AnimFrame frame = anim_sample(&anim, 0.0);
    close_to(frame.alpha, 1.0, 1e-9);
}

/* INVENTORY: anim.2.3 */
static void test_start_records_time(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 12.0);
    assert(anim.started);
    assert(anim.start == 12.0);
}

/* INVENTORY: anim.3.5 */
static void test_rotation_base_wrap(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 0.0);
    AnimFrame frame = anim_sample(&anim, 6.0);
    close_to(frame.angle, 0.0, 1e-9);
    frame = anim_sample(&anim, 7.0);
    close_to(frame.angle, TEST_PI / 3.0, 1e-9);
}

/* INVENTORY: anim.3.6 */
static void test_rotation_never_done(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 0.0);
    assert(!anim_sample(&anim, 0.35).done);
    assert(!anim_sample(&anim, 0.7).done);
    assert(!anim_sample(&anim, 1.35).done);
}

/* INVENTORY: anim.3.7 */
static void test_rotation_scale(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 0.0);
    close_to(anim_sample(&anim, 0.35).scale, 1.0, 1e-9);
    close_to(anim_sample(&anim, 0.7).scale, 1.0, 1e-9);
    close_to(anim_sample(&anim, 1.35).scale, 1.0, 1e-9);
}

/* INVENTORY: anim.4.4 */
static void test_rotation_without_fade_in(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.0);
    anim_start(&anim, 0.0);
    AnimFrame frame = anim_sample(&anim, 0.0);
    close_to(frame.alpha, 1.0, 1e-9);
}

/* INVENTORY: anim.5.1 */
static void test_fade_progress_clamped(void) {
    Anim anim;
    anim_init(&anim, 2.0, 0.0);
    anim_start(&anim, 0.0);
    AnimFrame frame = anim_sample(&anim, 3.0);
    close_to(frame.alpha, 1.0, 1e-9);
    close_to(frame.scale, 1.0, 1e-9);
    assert(frame.done);
}

/* INVENTORY: anim.5.5 */
static void test_fade_has_no_rotation(void) {
    Anim anim;
    anim_init(&anim, 2.0, 0.0);
    anim_start(&anim, 0.0);
    close_to(anim_sample(&anim, 0.0).angle, 0.0, 1e-9);
    close_to(anim_sample(&anim, 1.0).angle, 0.0, 1e-9);
    close_to(anim_sample(&anim, 2.0).angle, 0.0, 1e-9);
}

/* INVENTORY: anim.5.6 */
static void test_fade_ignores_fade_in(void) {
    Anim anim;
    anim_init(&anim, 2.0, 0.3);
    anim_start(&anim, 0.0);
    AnimFrame frame = anim_sample(&anim, 0.1);
    close_to(frame.alpha, smoothstep(0.1 / 2.0), 1e-9);
}

/* INVENTORY: anim.6.1 */
static void test_negative_elapsed_clamps(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 5.0);
    AnimFrame frame = anim_sample(&anim, 4.0);
    close_to(frame.angle, 0.0, 1e-9);
    close_to(frame.alpha, 0.0, 1e-9);
}

/* INVENTORY: anim.6.2 */
static void test_negative_elapsed_rotation(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 5.0);
    close_to(anim_sample(&anim, 4.0).angle, 0.0, 1e-9);
}

/* INVENTORY: anim.6.3 */
static void test_negative_elapsed_fade(void) {
    Anim anim;
    anim_init(&anim, 2.0, 0.0);
    anim_start(&anim, 5.0);
    AnimFrame frame = anim_sample(&anim, 4.0);
    close_to(frame.alpha, 0.0, 1e-9);
    close_to(frame.scale, 0.85, 1e-9);
}

/* INVENTORY: anim.6.4 */
static void test_negative_elapsed_angle_finite(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 5.0);
    double angle = anim_sample(&anim, 4.0).angle;
    assert(isfinite(angle));
    assert(angle >= 0.0);
}

/* INVENTORY: anim.7.4 */
static void test_repeated_sample_is_stable(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 0.0);
    AnimFrame first = anim_sample(&anim, 0.5);
    AnimFrame second = anim_sample(&anim, 0.5);
    close_to(first.angle, second.angle, 1e-9);
    close_to(first.alpha, second.alpha, 1e-9);
    close_to(first.scale, second.scale, 1e-9);
}

/* INVENTORY: anim.7.5 */
static void test_missed_frame_skips_ahead(void) {
    Anim anim;
    anim_init(&anim, 0.0, 0.3);
    anim_start(&anim, 0.0);
    anim_sample(&anim, 0.1);
    AnimFrame frame = anim_sample(&anim, 1.7);
    close_to(frame.angle, 2.0 * TEST_PI / 3.0, 1e-9);
}

int main(void) {
    test_rotation();
    test_fade();
    test_init();
    test_rotation_without_fades();
    test_init_leaves_unstarted();
    test_before_start_with_fade();
    test_before_start_without_fade();
    test_start_records_time();
    test_rotation_base_wrap();
    test_rotation_never_done();
    test_rotation_scale();
    test_rotation_without_fade_in();
    test_fade_progress_clamped();
    test_fade_has_no_rotation();
    test_fade_ignores_fade_in();
    test_negative_elapsed_clamps();
    test_negative_elapsed_rotation();
    test_negative_elapsed_fade();
    test_negative_elapsed_angle_finite();
    test_repeated_sample_is_stable();
    test_missed_frame_skips_ahead();
    printf("anim tests passed\n");
    return 0;
}
