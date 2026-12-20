// libcamfix.so - loaded ONLY into Samsung Camera (wrap.com.sec.android.app.camera=LD_PRELOAD=...).
// The A50's Mali r38p1 driver crashes in eglDestroyContext when the S26 FE camera releases its live
// filter-thumbnail grid (Effects > Filters -> another tab). We skip that destroy; the context is freed
// with the camera process. Everything else passes through untouched.
typedef void *EGLDisplay, *EGLContext; typedef unsigned EGLBoolean;
#define RTLD_NEXT ((void *)-1L)
extern void *dlsym(void *, const char *);
extern int __android_log_print(int, const char *, const char *, ...);
static EGLContext (*real_cur)(void);
__attribute__((visibility("default")))
EGLBoolean eglDestroyContext(EGLDisplay d, EGLContext c) {
    (void)d;
    if (!real_cur) real_cur = (EGLContext (*)(void))dlsym(RTLD_NEXT, "eglGetCurrentContext");
    __android_log_print(5, "camfix", "skipped eglDestroyContext(%p), current-on-this-thread=%d",
                        c, real_cur ? real_cur() == c : -1);
    return 1;   // EGL_TRUE
}
