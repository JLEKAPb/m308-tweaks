/* wheeld STEPS LOCK PIDFILE - the volume wheel speed and the pocket lock.
 *
 * STEPS: how many volume steps one click of the wheel moves.
 * LOCK 1: while the screen is off, the wheel and the Up and Down buttons do nothing; Power always works.
 *
 * Without the lock the wheel is only read, and for each click the volume key is pressed STEPS-1 more times
 * on a virtual keyboard of our own ("m308-wheel").
 * With the lock the wheel and the keypad are grabbed, so Android gets nothing from them directly:
 *  - a wheel click is pressed STEPS times on "m308-wheel", if the screen is on;
 *  - keypad keys are repeated on a copy of the keypad. The copy is also named "mtk-kpd", so Android uses the
 *    same layout file for it (with the chosen Up and Down actions).
 * If this process ends for any reason, the kernel drops the grabs and the buttons work as before.
 * Virtual devices are never read, so the helper cannot feed itself. Between events it sleeps.
 *
 * Exit code of the caller's process: 0 = running in the background, 1 = failed, 2 = device not found.
 *
 * Build (static, 32 bit ARM, the result is committed as module/bin/wheeld):
 *   python3 -m ziglang cc -target arm-linux-musleabi -static -Os -s -o module/bin/wheeld tools/wheeld.c
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define MAXDEV 32
#define WHEEL_UP 163   /* KEY_NEXTSONG */
#define WHEEL_DOWN 165 /* KEY_PREVIOUSSONG */
#define BYTES (KEY_MAX / 8 + 1)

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
        exit(1); /* the grabs go away with us */
}

static void key(int fd, int code, int value)
{
    emit(fd, EV_KEY, code, value);
    emit(fd, EV_SYN, SYN_REPORT, 0);
}

static int has(const unsigned char *bits, int code)
{
    return bits[code / 8] >> (code % 8) & 1;
}

static int keyboard(const char *name, const unsigned char *keys)
{
    struct uinput_user_dev d;
    int code, fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
    if (fd < 0 || ioctl(fd, UI_SET_EVBIT, EV_KEY))
        return -1;
    for (code = 0; code < KEY_MAX; code++)
        if (has(keys, code) && ioctl(fd, UI_SET_KEYBIT, code))
            return -1;
    memset(&d, 0, sizeof d);
    strcpy(d.name, name);
    d.id.bustype = BUS_VIRTUAL;
    if (write(fd, &d, sizeof d) != sizeof d || ioctl(fd, UI_DEV_CREATE))
        return -1;
    return fd;
}

/* the backlight is 0 exactly when the screen is off; when in doubt the screen counts as on */
static int screen_on(void)
{
    const char *path = getenv("M308_SCREEN");
    char c[2] = "1";
    int fd = open(path ? path : "/sys/class/leds/lcd-backlight/brightness", O_RDONLY | O_CLOEXEC);
    if (fd < 0)
        return 1;
    if (read(fd, c, 1) != 1)
        c[0] = '1';
    close(fd);
    return c[0] != '0';
}

/* opens the input device with this in its name; virtual devices (ours) are skipped */
static int find(const char *want, unsigned char *keys)
{
    int i;
    for (i = 0; i < MAXDEV; i++) {
        char path[32], name[80] = "";
        struct input_id id;
        int fd;

        snprintf(path, sizeof path, "/dev/input/event%d", i);
        fd = open(path, O_RDONLY | O_CLOEXEC);
        if (fd < 0)
            continue;
        ioctl(fd, EVIOCGNAME(sizeof name - 1), name);
        memset(&id, 0, sizeof id);
        ioctl(fd, EVIOCGID, &id);
        memset(keys, 0, BYTES);
        ioctl(fd, EVIOCGBIT(EV_KEY, BYTES), keys);
        /* the keypad must be the real one, not a copy left by a previous helper */
        if (id.bustype != BUS_VIRTUAL || strcmp(want, "mtk-kpd")) {
            if (strstr(name, want) && strcmp(name, "m308-wheel")) {
                printf("watching %s (%s)\n", path, name);
                return fd;
            }
        }
        close(fd);
    }
    printf("no %s found\n", want);
    return -1;
}

static int grab(int fd)
{
    int try;
    for (try = 0; try < 20; try++) { /* a previous helper may still be on its way out */
        if (!ioctl(fd, EVIOCGRAB, 1))
            return 0;
        usleep(100000);
    }
    perror("grab");
    return -1;
}

static void watch(int ep, int fd)
{
    struct epoll_event e = { .events = EPOLLIN | EPOLLWAKEUP, .data.fd = fd };
    if (epoll_ctl(ep, EPOLL_CTL_ADD, fd, &e))
        exit(1);
}

int main(int argc, char **argv)
{
    unsigned char wheel_keys[BYTES], pad_keys[BYTES], volume[BYTES] = { 0 }, down[BYTES] = { 0 };
    int wheel, pad = -1, wheel_out, pad_out = -1, steps, lock, ep, null, i;
    pid_t pid;
    FILE *f;

    if (argc != 4 || (steps = atoi(argv[1])) < 1 || steps > 10)
        return 64;
    lock = atoi(argv[2]) != 0;
    if (steps == 1 && !lock)
        return 64;

    wheel = find("rotary", wheel_keys);
    if (wheel < 0 || (!has(wheel_keys, WHEEL_UP) && !has(wheel_keys, WHEEL_DOWN)))
        return 2;
    if (lock) {
        pad = find("mtk-kpd", pad_keys);
        if (pad < 0)
            return 2;
    }
    volume[KEY_VOLUMEUP / 8] |= 1 << (KEY_VOLUMEUP % 8);
    volume[KEY_VOLUMEDOWN / 8] |= 1 << (KEY_VOLUMEDOWN % 8);
    wheel_out = keyboard("m308-wheel", volume);
    if (lock)
        pad_out = keyboard("mtk-kpd", pad_keys);
    if (wheel_out < 0 || (lock && pad_out < 0)) {
        perror("uinput");
        return 1;
    }
    /* grab only once the copy exists, then Power is never without a way to Android */
    if (lock) {
        usleep(500000); /* give Android the time to open the new keyboards */
        if (grab(wheel) || grab(pad))
            return 1;
    }

    /* everything is set up: go to the background */
    fflush(stdout);
    pid = fork();
    if (pid < 0)
        return 1;
    if (pid > 0) {
        f = fopen(argv[3], "w");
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

    /* EPOLLWAKEUP keeps the player awake until the event is passed on */
    ep = epoll_create1(EPOLL_CLOEXEC);
    watch(ep, wheel);
    if (lock)
        watch(ep, pad);

    for (;;) {
        struct epoll_event ready[2];
        int r, n = epoll_wait(ep, ready, 2, -1);
        if (n < 0) {
            if (errno == EINTR)
                continue;
            return 1;
        }
        for (r = 0; r < n; r++) {
            struct ev e[16];
            int fd = ready[r].data.fd, k;
            ssize_t got = read(fd, e, sizeof e);

            if (got <= 0)
                return 1; /* the device is gone */
            for (k = 0; k < (int)(got / sizeof e[0]); k++) {
                int code = e[k].code, value = e[k].value;
                if (e[k].type != EV_KEY || code >= KEY_MAX)
                    continue;
                if (fd == wheel) {
                    int s, out = code == WHEEL_UP ? KEY_VOLUMEUP : KEY_VOLUMEDOWN;
                    if (value != 1 || (code != WHEEL_UP && code != WHEEL_DOWN) || (lock && !screen_on()))
                        continue;
                    for (s = lock ? 0 : 1; s < steps; s++) {
                        key(wheel_out, out, 1);
                        key(wheel_out, out, 0);
                    }
                } else if (value == 1) {
                    if (code == KEY_POWER || screen_on()) {
                        down[code / 8] |= 1 << (code % 8);
                        key(pad_out, code, 1);
                    }
                } else if (has(down, code)) { /* release or repeat of a key that was passed on */
                    if (value == 0)
                        down[code / 8] &= ~(1 << (code % 8));
                    key(pad_out, code, value);
                }
            }
        }
    }
}
