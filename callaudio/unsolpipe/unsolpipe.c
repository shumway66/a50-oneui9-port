/* Ultimate Touch A50: relay libsecril-client unsolicited notifications into a pipe.
 * The callback runs on a bionic (libhybris) thread, where Python must not run, so it only does a raw
 * write(2) syscall: [u32 len][data...] to the fd set by ut-callaudio.py. No libc, so it is safe there.
 * Build: clang --target=aarch64-linux-gnu -O2 -fPIC -shared -nostdlib -ffreestanding -fno-stack-protector \
 *        -o libutunsol.so unsolpipe.c */
typedef unsigned long size_t;
int ut_unsol_fd = -1;

static long sys_write(int fd, const void *buf, size_t n)
{
    register long x0 __asm__("x0") = fd;
    register long x1 __asm__("x1") = (long)buf;
    register long x2 __asm__("x2") = (long)n;
    register long x8 __asm__("x8") = 64;   /* __NR_write on arm64 */
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
    return x0;
}

int ut_unsol_cb(void *client, const void *data, size_t len)
{
    unsigned char hdr[4];
    unsigned int n = len > 4096 ? 4096 : (unsigned int)len;
    if (ut_unsol_fd < 0) return 0;
    hdr[0] = n; hdr[1] = n >> 8; hdr[2] = n >> 16; hdr[3] = n >> 24;
    sys_write(ut_unsol_fd, hdr, 4);
    if (n && data) sys_write(ut_unsol_fd, data, n);
    return 0;
}
