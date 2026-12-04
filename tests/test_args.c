#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include "args.h"

static void parse(Options *options, int argc, char **argv) {
    options_init(options);
    assert(options_parse(options, argc, argv));
}

static void parse_fails(Options *options, int argc, char **argv) {
    options_init(options);
    assert(!options_parse(options, argc, argv));
}

static void usage_text(char *buffer, size_t size) {
    FILE *out = tmpfile();
    assert(out != NULL);
    options_usage(out);
    rewind(out);
    size_t length = fread(buffer, 1, size - 1, out);
    buffer[length] = '\0';
    fclose(out);
}

int main(void) {
    Options options;

    /* INVENTORY: cli.2.5 */
    /* INVENTORY: cli.3.1 */
    /* INVENTORY: cli.7.6 */
    /* INVENTORY: build.10.1 */
    {
        char *argv[] = {"splash", "--seconds", "1.5", "--fade", "2", NULL};
        parse(&options, 5, argv);
        assert(fabs(options.seconds - 1.5) < 1e-9);
        assert(fabs(options.fade - 2.0) < 1e-9);
        /* INVENTORY: cli.2.3 */
        assert(fabs(options.fade_in - 0.3) < 1e-9);
        assert(fabs(options.fade_out - 0.3) < 1e-9);
        assert(!options.quit);
    }
    /* INVENTORY: cli.4.1 */
    {
        char *argv[] = {"splash", "--fade", "2", NULL};
        parse(&options, 3, argv);
        assert(fabs(options.fade - 2.0) < 1e-9);
    }
    /* INVENTORY: cli.5.1 */
    {
        char *argv[] = {"splash", "--fade-in", "1", NULL};
        parse(&options, 3, argv);
        assert(fabs(options.fade_in - 1.0) < 1e-9);
        char *zero_in[] = {"splash", "--fade-in", "0", NULL};
        parse(&options, 3, zero_in);
        assert(options.fade_in == 0.0);
        char *positive_out[] = {"splash", "--fade-out", "1", NULL};
        parse(&options, 3, positive_out);
        assert(fabs(options.fade_out - 1.0) < 1e-9);
        char *zero_out[] = {"splash", "--fade-out", "0", NULL};
        parse(&options, 3, zero_out);
        assert(options.fade_out == 0.0);
    }
    /* INVENTORY: build.10.2 */
    {
        char *argv[] = {"splash", "--fade-in", "0", "--fade-out", "0.5", NULL};
        parse(&options, 5, argv);
        assert(options.fade_in == 0.0);
        assert(fabs(options.fade_out - 0.5) < 1e-9);
    }
    /* INVENTORY: cli.6.1 */
    /* INVENTORY: build.10.3 */
    {
        char *argv[] = {"splash", "--quit", NULL};
        parse(&options, 2, argv);
        assert(options.quit);
        assert(options.seconds < 0.0);
    }
    /* INVENTORY: cli.6.2 */
    /* INVENTORY: build.10.4 */
    {
        char *argv[] = {"splash", "--help", NULL};
        parse(&options, 2, argv);
        assert(options.help);
    }
    /* INVENTORY: build.10.5 */
    {
        char *argv[] = {"splash", "--seconds", "0", NULL};
        parse(&options, 3, argv);
        assert(options.seconds == 0.0);
    }
    /* INVENTORY: cli.4.4 */
    /* INVENTORY: build.10.6 */
    {
        char *argv[] = {"splash", "--fade", "0", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.7.1 */
    /* INVENTORY: build.10.7 */
    {
        char *argv[] = {"splash", "--unknown", NULL};
        parse_fails(&options, 2, argv);
    }
    /* INVENTORY: cli.3.8 */
    /* INVENTORY: build.10.8 */
    {
        char *argv[] = {"splash", "--seconds", NULL};
        parse_fails(&options, 2, argv);
    }
    /* INVENTORY: cli.1.1 */
    {
        char *argv[] = {"splash",  "--seconds", "1",    "--fade",    "2",
                        "--fade-in", "0.5",     "--fade-out", "0.4",
                        "--quit",    "--help",  "--version",  NULL};
        parse(&options, 12, argv);
        assert(fabs(options.seconds - 1.0) < 1e-9);
        assert(fabs(options.fade - 2.0) < 1e-9);
        assert(fabs(options.fade_in - 0.5) < 1e-9);
        assert(fabs(options.fade_out - 0.4) < 1e-9);
        assert(options.quit);
        assert(options.help);
        assert(options.version);
    }
    /* INVENTORY: cli.1.2 */
    {
        char *argv[] = {"splash", "-s", "1", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.1.3 */
    {
        char *argv[] = {"splash", "--sec", "5", NULL};
        parse(&options, 3, argv);
        assert(fabs(options.seconds - 5.0) < 1e-9);
    }
    /* INVENTORY: cli.1.4 */
    {
        char *argv[] = {"splash", "--fade-", "1", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.1.5 */
    {
        char *argv[] = {"splash", "--quit", "extra", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.1.6 */
    {
        char *argv[] = {"splash", "--", "extra", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.2.1 */
    {
        options_init(&options);
        assert(options.seconds == -1.0);
    }
    /* INVENTORY: cli.2.2 */
    {
        options_init(&options);
        assert(options.fade == 0.0);
    }
    /* INVENTORY: cli.2.4 */
    {
        options_init(&options);
        assert(!options.quit);
        assert(!options.help);
        assert(!options.version);
    }
    /* INVENTORY: cli.3.3 */
    {
        char *argv[] = {"splash", "--seconds", "-1", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.3.4 */
    {
        char *argv[] = {"splash", "--seconds", "5x", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.3.5 */
    {
        char *argv[] = {"splash", "--seconds", "", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.3.6 */
    {
        char *inf[] = {"splash", "--seconds", "inf", NULL};
        parse_fails(&options, 3, inf);
        char *negative_inf[] = {"splash", "--seconds", "-inf", NULL};
        parse_fails(&options, 3, negative_inf);
        char *nan[] = {"splash", "--seconds", "nan", NULL};
        parse_fails(&options, 3, nan);
    }
    /* INVENTORY: cli.3.7 */
    {
        char *argv[] = {"splash", "--seconds", "1e2", NULL};
        parse(&options, 3, argv);
        assert(fabs(options.seconds - 100.0) < 1e-9);
    }
    /* INVENTORY: cli.4.3 */
    {
        char *argv[] = {"splash", "--fade", "-1", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.4.5 */
    {
        char *argv[] = {"splash", "--fade", "abc", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.5.2 */
    {
        char *fade_in[] = {"splash", "--fade-in", "-1", NULL};
        parse_fails(&options, 3, fade_in);
        char *fade_out[] = {"splash", "--fade-out", "-1", NULL};
        parse_fails(&options, 3, fade_out);
    }
    /* INVENTORY: cli.5.3 */
    {
        char *argv[] = {"splash", "--fade-in", "1", "--fade-in", "2", NULL};
        parse(&options, 5, argv);
        assert(fabs(options.fade_in - 2.0) < 1e-9);
    }
    /* INVENTORY: cli.5.4 */
    {
        char *fade_in[] = {"splash", "--fade-in", NULL};
        parse_fails(&options, 2, fade_in);
        char *fade_out[] = {"splash", "--fade-out", NULL};
        parse_fails(&options, 2, fade_out);
    }
    /* INVENTORY: cli.5.5 */
    {
        char *argv[] = {"splash", "--fade-in", "nan", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.6.3 */
    {
        char *argv[] = {"splash", "--version", NULL};
        parse(&options, 2, argv);
        assert(options.version);
    }
    /* INVENTORY: cli.6.4 */
    {
        char *argv[] = {"splash", "--quit=1", NULL};
        parse_fails(&options, 2, argv);
    }
    /* INVENTORY: cli.6.5 */
    {
        char *argv[] = {"splash", "--help", "--version", NULL};
        parse(&options, 3, argv);
        assert(options.help);
        assert(options.version);
    }
    /* INVENTORY: cli.6.6 */
    {
        char *argv[] = {"splash", "--quit", "--quit", NULL};
        parse(&options, 3, argv);
        assert(options.quit);
    }
    /* INVENTORY: cli.7.2 */
    {
        char *argv[] = {"splash", "--unknown", NULL};
        fflush(stderr);
        int saved = dup(fileno(stderr));
        FILE *capture = tmpfile();
        assert(capture != NULL);
        dup2(fileno(capture), fileno(stderr));
        options_init(&options);
        assert(!options_parse(&options, 2, argv));
        fflush(stderr);
        dup2(saved, fileno(stderr));
        close(saved);
        rewind(capture);
        assert(fgetc(capture) == EOF);
        fclose(capture);
    }
    /* INVENTORY: cli.7.3 */
    {
        char *argv[] = {"splash", NULL};
        parse(&options, 1, argv);
        assert(options.seconds == -1.0);
        assert(options.fade == 0.0);
        assert(fabs(options.fade_in - 0.3) < 1e-9);
        assert(fabs(options.fade_out - 0.3) < 1e-9);
        assert(!options.quit);
        assert(!options.help);
        assert(!options.version);
    }
    /* INVENTORY: cli.7.4 */
    {
        char *argv[] = {"splash", "--seconds", "abc", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.7.5 */
    {
        char *argv[] = {"splash", "--seconds", "1e999", NULL};
        parse_fails(&options, 3, argv);
    }
    /* INVENTORY: cli.8.1 */
    {
        char text[2048];
        usage_text(text, sizeof(text));
        assert(strstr(text, "--seconds N"));
        assert(strstr(text, "--fade N"));
        assert(strstr(text, "--fade-in N"));
        assert(strstr(text, "--fade-out N"));
        assert(strstr(text, "--quit"));
        assert(strstr(text, "--help"));
        assert(strstr(text, "--version"));
    }
    /* INVENTORY: cli.8.2 */
    {
        char text[2048];
        usage_text(text, sizeof(text));
        assert(strncmp(text, "usage: ojuny-login-splash [options]\n", 36) == 0);
    }
    /* INVENTORY: cli.8.4 */
    {
        fflush(stdout);
        int saved = dup(fileno(stdout));
        FILE *capture = tmpfile();
        assert(capture != NULL);
        dup2(fileno(capture), fileno(stdout));
        char text[2048];
        usage_text(text, sizeof(text));
        fflush(stdout);
        dup2(saved, fileno(stdout));
        close(saved);
        rewind(capture);
        assert(fgetc(capture) == EOF);
        fclose(capture);
        assert(strstr(text, "usage: ojuny-login-splash [options]") == text);
    }
    /* INVENTORY: cli.8.5 */
    {
        char text[2048];
        usage_text(text, sizeof(text));
        assert(strstr(text, "--fade-in N   asset fade-in over N seconds (default 0.3)"));
        assert(strstr(text, "--fade-out N  fade out over N seconds before the timer exits "
                           "(default 0.3)"));
    }

    printf("args tests passed\n");
    return 0;
}
