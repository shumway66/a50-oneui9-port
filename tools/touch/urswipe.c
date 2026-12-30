// Exact, repeatable swipes for measuring scroll smoothness. Makes a virtual touch screen (uinput), so the kernel's touch booster reacts
// like it does to a finger ("input swipe" does not reach it).   urswipe <wait ms> <swipes> <gap ms>
//   urswipe -     reads commands: "s x y0 y1 ms" swipe, "t x y" tap, "q" quit; answers "ok" after each
// Build: aarch64-linux-gnu-gcc -static -O2 -o urswipe urswipe.c
#include <fcntl.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>
#define W 1080
#define H 2340
static int fd;
static void ev(int t, int c, int v) { struct input_event e; memset(&e, 0, sizeof e); e.type = t; e.code = c; e.value = v; if (write(fd, &e, sizeof e) != sizeof e) { perror("write"); exit(1); } }
static struct timespec T;
static void tick(long us) { T.tv_nsec += us * 1000L; while (T.tv_nsec >= 1000000000L) { T.tv_nsec -= 1000000000L; T.tv_sec++; } clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &T, 0); }
static void sw(int id, int x, int y0, int y1, int steps) {       // one point every 8.3 ms
    for (int i = 0; i <= steps; i++) {
        ev(EV_ABS, ABS_MT_SLOT, 0);
        if (!i) { ev(EV_ABS, ABS_MT_TRACKING_ID, id); ev(EV_KEY, BTN_TOUCH, 1); ev(EV_ABS, ABS_MT_TOUCH_MAJOR, 8); }
        ev(EV_ABS, ABS_MT_POSITION_X, x); ev(EV_ABS, ABS_MT_POSITION_Y, y0 + (y1 - y0) * i / steps); ev(EV_SYN, SYN_REPORT, 0); tick(8333);
    }
    ev(EV_ABS, ABS_MT_SLOT, 0); ev(EV_ABS, ABS_MT_TRACKING_ID, -1); ev(EV_KEY, BTN_TOUCH, 0); ev(EV_SYN, SYN_REPORT, 0);
}
int main(int c, char **a) {
    int cmd = c == 2 && !strcmp(a[1], "-"); if (c < 4 && !cmd) { fprintf(stderr, "urswipe <wait ms> <swipes> <gap ms>\n"); return 2; }
    fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK); if (fd < 0) { perror("/dev/uinput"); return 1; }
    ioctl(fd, UI_SET_EVBIT, EV_SYN); ioctl(fd, UI_SET_EVBIT, EV_KEY); ioctl(fd, UI_SET_EVBIT, EV_ABS); ioctl(fd, UI_SET_KEYBIT, BTN_TOUCH); ioctl(fd, UI_SET_PROPBIT, INPUT_PROP_DIRECT);
    struct uinput_user_dev d; memset(&d, 0, sizeof d); strcpy(d.name, "ur_swipe_test"); d.id.bustype = BUS_I2C;
    int ab[] = {ABS_MT_SLOT, ABS_MT_TRACKING_ID, ABS_MT_POSITION_X, ABS_MT_POSITION_Y, ABS_MT_TOUCH_MAJOR}, mx[] = {9, 65535, W - 1, H - 1, 255};
    for (int i = 0; i < 5; i++) { ioctl(fd, UI_SET_ABSBIT, ab[i]); d.absmax[ab[i]] = mx[i]; }
    if (write(fd, &d, sizeof d) != sizeof d || ioctl(fd, UI_DEV_CREATE)) { perror("create"); return 1; }
    clock_gettime(CLOCK_MONOTONIC, &T);
    if (cmd) {
        char l[100]; int id = 1, x, y0, y1, ms;
        while (fgets(l, sizeof l, stdin) && l[0] != 'q') {
            clock_gettime(CLOCK_MONOTONIC, &T);
            if (sscanf(l, "s %d %d %d %d", &x, &y0, &y1, &ms) == 4) sw(id++, x, y0, y1, ms > 16 ? ms * 1000 / 8333 : 2);
            else if (sscanf(l, "t %d %d", &x, &y0) == 2) sw(id++, x, y0, y0, 6);
            printf("ok\n"); fflush(stdout);
        }
        ioctl(fd, UI_DEV_DESTROY); return 0;
    }
    tick(atol(a[1]) * 1000L);
    int n = atoi(a[2]);
    for (int s = 0; s < n; s++) {
        int up = (s / 3) % 2 == 0, y0 = up ? 1650 : 850, y1 = up ? 850 : 1650, steps = 24;     // 3 up, 3 down; 200 ms each at 120 points a second
        sw(100 + s, W / 2, y0, y1, steps); tick(atol(a[3]) * 1000L);
    }
    ioctl(fd, UI_DEV_DESTROY); printf("swipes %d\n", n); return 0;
}
