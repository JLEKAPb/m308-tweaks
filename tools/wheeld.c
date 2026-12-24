/* wheeld STEPS PIDFILE - one click of the volume wheel moves STEPS volume steps.
 *
 * It reads the wheel and, for each click, presses the volume key STEPS-1 more times on a virtual keyboard
 * of its own ("m308-wheel"). That keyboard is never read back, so the helper cannot feed itself.
 * Between clicks it sleeps in poll() and uses no CPU.
 *
 * Exit code of the caller's process: 0 = running in the background, 1 = no uinput, 2 = no wheel found.
 *
 * Build (static, 32 bit ARM, the result is committed as module/bin/wheeld):
 *   python3 -m ziglang cc -target arm-linux-musleabi -static -Os -s -o module/bin/wheeld tools/wheeld.c
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define NAME "m308-wheel"
#define MAXDEV 32

/* the layout of the kernel's struct input_event; the one in the headers breaks with a 64 bit time_t */
struct ev {
    unsigned long sec, usec;
    uint16_t type, code;
    int32_t value;
};

static void emit(int fd, int type, int code, int value)
{
    struct ev e = { 0, 0, type, code, value };
    if (write(fd, &e, sizeof e) != sizeof e)
        exit(1);
}

static void click(int fd, int code)
{
    emit(fd, EV_KEY, code, 1);
    emit(fd, EV_SYN, SYN_REPORT, 0);
    emit(fd, EV_KEY, code, 0);
    emit(fd, EV_SYN, SYN_REPORT, 0);
}

static int keyboard(void)
{
    struct uinput_user_dev d;
    int fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
    if (fd < 0)
        return -1;
    memset(&d, 0, sizeof d);
    strcpy(d.name, NAME);
    d.id.bustype = BUS_VIRTUAL;
    if (ioctl(fd, UI_SET_EVBIT, EV_KEY) || ioctl(fd, UI_SET_KEYBIT, KEY_VOLUMEUP) ||
        ioctl(fd, UI_SET_KEYBIT, KEY_VOLUMEDOWN) || write(fd, &d, sizeof d) != sizeof d ||
        ioctl(fd, UI_DEV_CREATE))
        return -1;
    return fd;
}

static int has(const unsigned char *bits, int code)
{
    return bits[code / 8] >> (code % 8) & 1;
}

int main(int argc, char **argv)
{
    struct pollfd p[MAXDEV];
    int up[MAXDEV], down[MAXDEV], n = 0, i, k, out, null, steps;
    pid_t pid;
    FILE *f;

    if (argc != 3 || (steps = atoi(argv[1])) < 2 || steps > 10)
        return 64;

    for (i = 0; i < MAXDEV; i++) {
        char path[32], name[80] = "";
        unsigned char bits[KEY_MAX / 8 + 1] = { 0 };
        int fd, kpd;

        snprintf(path, sizeof path, "/dev/input/event%d", i);
        fd = open(path, O_RDONLY | O_CLOEXEC);
        if (fd < 0)
            continue;
        ioctl(fd, EVIOCGNAME(sizeof name - 1), name);
        ioctl(fd, EVIOCGBIT(EV_KEY, sizeof bits), bits);
        /* on the keypad the wheel is 163/165 (see mtk-kpd.kl), its 115/114 are the Up and Down buttons */
        kpd = !strcmp(name, "mtk-kpd");
        up[n] = kpd ? 163 : KEY_VOLUMEUP;
        down[n] = kpd ? 165 : KEY_VOLUMEDOWN;
        if (!strcmp(name, NAME) || (!has(bits, up[n]) && !has(bits, down[n]))) {
            close(fd);
            continue;
        }
        printf("watching %s (%s) %d/%d\n", path, name, up[n], down[n]);
        p[n].fd = fd;
        p[n].events = POLLIN;
        n++;
    }
    if (!n) {
        puts("no wheel found");
        return 2;
    }
    out = keyboard();
    if (out < 0) {
        perror("uinput");
        return 1;
    }

    /* everything is set up: go to the background */
    fflush(stdout);
    pid = fork();
    if (pid < 0)
        return 1;
    if (pid > 0) {
        f = fopen(argv[2], "w");
        if (f) {
            fprintf(f, "%d\n", (int)pid);
            fclose(f);
        }
        _exit(0);
    }
    setsid();
    null = open("/dev/null", O_RDWR);
    for (i = 0; i < 3; i++)
        dup2(null, i);

    for (;;) {
        if (poll(p, n, -1) < 0) {
            if (errno == EINTR)
                continue;
            return 1;
        }
        for (i = 0; i < n; i++) {
            struct ev e[16];
            ssize_t got;

            if (!p[i].revents)
                continue;
            got = read(p[i].fd, e, sizeof e);
            if (got <= 0) { /* the device is gone */
                p[i].fd = -1;
                continue;
            }
            for (k = 0; k < (int)(got / sizeof e[0]); k++) {
                int s, code;
                if (e[k].type != EV_KEY || e[k].value != 1)
                    continue;
                if (e[k].code == up[i])
                    code = KEY_VOLUMEUP;
                else if (e[k].code == down[i])
                    code = KEY_VOLUMEDOWN;
                else
                    continue;
                for (s = 1; s < steps; s++)
                    click(out, code);
            }
        }
    }
}
