// UR face shim v5: exports the A51 android::FaceEngine C++ API (called by the A51
// AIDL face HAL libFaceService.so) and implements it on the A50 stock
// sec_fr_engine_* C API (libsecfr_engin5.so = renamed A505F libsecfr_engine.so).
// Enroll path implemented; auth path stubbed.
// v5: runtime test switches via properties (no reflash needed):
//   debug.ur.face.sec  : -1 = pass camera flag, 0 = force non-secure (default), 1 = force secure
//   debug.ur.face.fmt  : -1 = pass camera format (default), else forced pixel format
//   debug.ur.face.rot  : -1 = pass camera rotation (default), else forced rotation
//   debug.ur.face.err1 : 1 = treat engine ret 1 as fatal (default 0 = log and continue)

typedef unsigned long size_t;
typedef unsigned char u8;
typedef unsigned int u32;
typedef unsigned long u64;

extern "C" {
int __android_log_print(int prio, const char* tag, const char* fmt, ...);
void* memcpy(void*, const void*, size_t);
void* memset(void*, int, size_t);
long syscall(long, ...);
long write(int, const void*, size_t);
int close(int);
void* malloc(size_t);
void free(void*);
size_t strlen(const char*);
int __system_property_get(const char*, char*);
int atoi(const char*);
struct timespec_ { long s, ns; };
int clock_gettime(int, timespec_*);
void* mmap(void*, size_t, int, int, int, long);
int munmap(void*, size_t);

int sec_fr_engine_set_initialize(void);
int sec_fr_engine_init(void);
int sec_fr_engine_deinit(void);
int sec_fr_engine_init_library(void);
int sec_fr_engine_get_security_level(int* level);
int sec_fr_engine_pre_enroll(u64* challenge, u8* blob, u32* blob_len);
int sec_fr_engine_init_enroll(const void* hat, const u8* blob, u32 blob_len, u32 uid,
                              const char* path, u32 path_len);
int sec_fr_engine_on_enroll_frame(int count, void* frames, u8* tmpl, u32* tmpl_len, void* out);
int sec_fr_engine_enrolled(u8* sid, u32* sid_len, u64* auth_id);
int sec_fr_engine_init_authenticate(u32 uid, const char* path, u32 plen, const u8* ch, u32 chlen, u32 usage);
int sec_fr_engine_send_template(const u8* buf, u32 len, u32 face_id);
int sec_fr_engine_send_hat_hmackey(const u8* key, u32 len);
int sec_fr_engine_cache_hat_hmackey(u8* key, u32* len);
int sec_fr_engine_on_authenticate_frame(int count, void* frames, void* out);
int sec_fr_engine_authenticated(u32 result, u8* hat, const u8* sid, u32 sid_len, u64* auth_id,
                                u8* out, u32* out_len, u32* face_id);
}
void* operator new(size_t);
void operator delete(void*) noexcept;

#define TAG "UR_faceshim"
#define LOGI(...) __android_log_print(4, TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(6, TAG, __VA_ARGS__)

static int prop_int(const char* name, int def) {
    char v[92]; v[0] = 0;
    if (__system_property_get(name, v) <= 0 || !v[0]) return def;
    return atoi(v);
}

struct VecU8 { u8* b; u8* e; u8* c; };
struct Str   { u8 raw[24]; };
static const char* str_data(const Str* s, size_t* n) {
    if ((s->raw[0] & 1) == 0) { *n = s->raw[0] >> 1; return (const char*)&s->raw[1]; }
    *n = *(const size_t*)&s->raw[8]; return *(const char* const*)&s->raw[16];
}
static void vec_assign(VecU8* v, const u8* src, size_t n) {
    if (v->b) operator delete(v->b);
    v->b = v->e = v->c = 0;
    if (!n) return;
    v->b = (u8*)operator new(n); memcpy(v->b, src, n);
    v->e = v->c = v->b + n;
}
struct VecImpl { void* vptr; void* storage; size_t count; };

// A51 BufInfo (front end) -> same field order as A50 frame:
// 0x10 fd, 0x18 w, 0x1c h, 0x20 stride, 0x24 slice, 0x28 format, 0x2c rotation,
// 0x30 size, 0x38 offset, 0x48/0x50/0x58 Y/Cb/Cr ptrs, 0x6c secure flag
struct A51Buf {
    u8 raw[0x88];
    int i(int off) const { return *(const int*)&raw[off]; }
    const u8* p(int off) const { return *(u8* const*)&raw[off]; }
};
struct A50Frame {
    int fd, width, height, stride, slice, rotation, format, buf_size, offset;
    u8 is_secure; u8 pad[3];
};
static_assert(sizeof(A50Frame) == 0x28, "A50Frame");
struct A50Out { int a, b, progress, state; int coords[4]; };
static_assert(sizeof(A50Out) == 0x20, "A50Out");

static u8   g_blob[0x400];  static u32 g_blob_len;  static u64 g_challenge;
static u8*  g_tmpl;         static u32 g_tmpl_len;
static u8   g_sid[0x400];   static u32 g_sid_len;   static u64 g_auth_id;
static int  g_a50_state;    static int g_ta_loaded; static int g_enroll_ready;
static int  g_frames;
static int  P_SEC, P_FMT = 0, P_ROT = -1, P_ERR1, P_GAIN = 120, P_ECARRY = 0, P_UV = 1;
static int  P_EGAP = 900;      // enroll: at least this many ms between two saved frames (0 = off)
static long g_last_ok_ms;
static long now_ms() { timespec_ t; clock_gettime(1, &t); return t.s * 1000 + t.ns / 1000000; }
// Where the face was in the last picture (upright: x, y, w, h). Before the first answer: where faces usually are.
static const int BOX0[4] = {110, 165, 175, 170};
static int  g_box[4] = {110, 165, 175, 170};
static void box_reset() { for (int i = 0; i < 4; i++) g_box[i] = BOX0[i]; }
static void box_set(const int* b) { if (b[2] >= 60 && b[3] >= 60 && b[2] <= 480 && b[3] <= 640) for (int i = 0; i < 4; i++) g_box[i] = b[i]; }
static int  g_gain_log;
static int  g_prev_n;
static char g_path[128];    static u32 g_path_len; static u32 g_uid;
static u8*  g_auth_tmpl;    static u32 g_auth_tmpl_len; static u32 g_auth_fid;
static u8   g_hmac[0x400];  static u32 g_hmac_len;
static u32  g_user;
static u64  g_op_id;        static int g_auth_ready; static int g_matched;

// returns 0 = own memfd (caller closes), 1 = borrowed camera fd, -1 = fail
static int make_frame(const A51Buf* b, A50Frame* f) {
    int w = b->i(0x18), h = b->i(0x1c), stride = b->i(0x20);
    const u8 *Y = b->p(0x48), *Cb = b->p(0x50), *Cr = b->p(0x58);
    if (g_frames < 2) {
        const int* q = (const int*)b->raw;
        LOGI("bufinfo[%d] 0x10:%d %d %d %d | 0x20:%d %d %d %d | 0x30:%d %d %d %d | Y=%p sec=%d",
             g_frames, q[4], q[5], q[6], q[7], q[8], q[9], q[10], q[11], q[12], q[13], q[14], q[15],
             Y, b->raw[0x6c]);
    }
    if (!Y) {   // fd-only frame: hand the camera fd straight to the A50 engine
        int fd = b->i(0x10);
        if (fd < 0 || w <= 0 || h <= 0) { LOGE("frame: no Y and no fd (fd=%d w=%d h=%d)", fd, w, h); return -1; }
        int st = stride > 0 ? stride : w, sl = b->i(0x24) > 0 ? b->i(0x24) : h;
        int sz = b->i(0x30) > 0 ? b->i(0x30) : st * sl * 3 / 2;
        f->fd = fd; f->width = w; f->height = h; f->stride = st; f->slice = sl;
        f->rotation = P_ROT >= 0 ? P_ROT : b->i(0x2c);
        f->format   = P_FMT >= 0 ? P_FMT : b->i(0x28);
        f->buf_size = sz; f->offset = b->i(0x38);
        f->is_secure = P_SEC >= 0 ? (u8)P_SEC : b->raw[0x6c];
        // low-light help: brighten dark frames (Y plane only) into a private copy
        if ((P_GAIN > 0 || P_UV) && !f->is_secure) {
            long pg = f->offset & ~4095L, delta = f->offset - pg;
            u8* m = (u8*)mmap(0, (size_t)sz + delta, 1, 1, fd, pg);
            if (m != (u8*)-1 && m) {
                const u8* src = m + delta;
                unsigned long sum = 0, cnt = 0;
                // light on the face itself; upright (px,py) = sensor column py, row h-1-px
                for (int j = g_box[3] / 8; j < g_box[3] * 7 / 8; j += 4)
                    for (int i = g_box[2] / 8; i < g_box[2] * 7 / 8; i += 4) {
                        int c = g_box[1] + j, l = h - 1 - (g_box[0] + i);
                        if (c >= 0 && c < w && l >= 0 && l < h) { sum += src[(size_t)l * st + c]; cnt++; }
                    }
                int mean = cnt ? (int)(sum / cnt) : (P_GAIN > 0 ? P_GAIN : 128);
                int g256 = mean > 0 ? (P_GAIN * 256) / mean : 1024;
                if (g256 > 1024) g256 = 1024;          // max 4x
                if (g_gain_log < 6 || (g_gain_log % 25) == 0)
                    LOGI("light: face mean=%d target=%d gain=%d.%02d uv=%d", mean, P_GAIN, g256 / 256, (g256 % 256) * 100 / 256, P_UV);
                g_gain_log++;
                // Measured on the A50 (Dec 29 2026): matches with the face at 107-131, only misses at 145 and brighter.
                if (g256 < 102) g256 = 102;            // at most down to 0.4x
                if (P_GAIN <= 0 || (g256 > 243 && g256 < 271)) g256 = 256;
                if (g256 != 256 || P_UV) {
                    u8* img = (u8*)malloc((size_t)sz);
                    int mfd = img ? (int)syscall(279, "ur_face_gain", 0) : -1;
                    if (img && mfd >= 0) {
                        memcpy(img, src, (size_t)sz);
                        size_t ylen = (size_t)st * sl; if (ylen > (size_t)sz) ylen = (size_t)sz;
                        u8 lut[256];
                        for (int i = 0; i < 256; i++) { int v = (i * g256) >> 8; lut[i] = (u8)(v > 255 ? 255 : v); }
                        for (size_t i = 0; i < ylen; i++) img[i] = lut[img[i]];
                        if (g256 != 256) {                // scale the colour with the light, as a shorter or longer exposure would
                            for (int i = 0; i < 256; i++) { int v = 128 + (((i - 128) * (g256 > 512 ? 512 : g256)) >> 8); lut[i] = (u8)(v < 0 ? 0 : v > 255 ? 255 : v); }
                            for (size_t i = ylen; i < (size_t)sz; i++) img[i] = lut[img[i]];
                        }
                        if (P_UV) {                       // swap V/U byte order in the chroma plane
                            for (size_t i = ylen; i + 1 < (size_t)sz; i += 2) { u8 t = img[i]; img[i] = img[i + 1]; img[i + 1] = t; }
                        }
                        size_t o = 0; while (o < (size_t)sz) { long n = write(mfd, img + o, (size_t)sz - o); if (n <= 0) break; o += n; }
                        free(img); munmap(m, (size_t)sz + delta);
                        if (o == (size_t)sz) { f->fd = mfd; f->offset = 0; return 0; }
                        close(mfd);
                        return 1;
                    }
                    if (img) free(img);
                    if (mfd >= 0) close(mfd);
                }
                munmap(m, (size_t)sz + delta);
            }
        }
        return 1;
    }
    if (w <= 0 || h <= 0) { LOGE("frame: bad size (w=%d h=%d)", w, h); return -1; }
    if (stride < w) stride = w;
    size_t ysz = (size_t)w * h, csz = ysz / 2, total = ysz + csz;
    u8* img = (u8*)malloc(total);
    if (!img) return -1;
    for (int r = 0; r < h; r++) memcpy(img + (size_t)r * w, Y + (size_t)r * stride, w);
    u8* vu = img + ysz;
    long d = (long)(Cb - Cr);
    if (Cb && Cr && (d == 1 || d == -1)) {
        const u8* base = d == 1 ? Cr : Cb;
        for (int r = 0; r < h / 2; r++) memcpy(vu + (size_t)r * w, base + (size_t)r * stride, w);
        if (d == -1) for (size_t k = 0; k + 1 < csz; k += 2) { u8 t = vu[k]; vu[k] = vu[k + 1]; vu[k + 1] = t; }
    } else if (Cb && Cr) {
        int cs = stride / 2;
        for (int r = 0; r < h / 2; r++)
            for (int c = 0; c < w / 2; c++) {
                vu[(size_t)r * w + 2 * c]     = Cr[(size_t)r * cs + c];
                vu[(size_t)r * w + 2 * c + 1] = Cb[(size_t)r * cs + c];
            }
    } else memset(vu, 128, csz);
    int fd = (int)syscall(279, "ur_face_frame", 0);
    if (fd < 0) { free(img); LOGE("memfd_create failed"); return -1; }
    size_t off = 0; while (off < total) { long n = write(fd, img + off, total - off); if (n <= 0) break; off += n; }
    free(img);
    if (off != total) { close(fd); LOGE("memfd write short"); return -1; }
    f->fd = fd; f->width = w; f->height = h; f->stride = w; f->slice = h;
    f->rotation = P_ROT >= 0 ? P_ROT : b->i(0x2c);
    f->format = P_FMT >= 0 ? P_FMT : 0; f->buf_size = (int)total; f->offset = 0; f->is_secure = 0;
    return 0;
}

static int P_STATS;
// Light and sharpness on the face itself (numbers for the log only). The box is in the upright picture (w,h swapped);
// "a"/"b" are the two possible ways the sensor picture can be turned, the one with the face is the sharper one.
static void face_stats(const A50Frame* f, const int* box, const char* what, int no) {
    int W = f->width, H = f->height, st = f->stride, bw = box[2], bh = box[3];
    if (!P_STATS || f->is_secure || f->fd < 0 || bw < 40 || bh < 40) return;   // only when debug.ur.face.stats is 1 (tests)
    long pg = f->offset & ~4095L, delta = f->offset - pg; size_t len = (size_t)st * H + delta;
    u8* m = (u8*)mmap(0, len, 1, 1, f->fd, pg);
    if (m == (u8*)-1 || !m) return;
    const u8* y = m + delta; long all = 0, na = 0;
    for (int r = 0; r < H; r += 8) for (int c = 0; c < W; c += 8) { all += y[(size_t)r * st + c]; na++; }
    int o[2][5];
    for (int k = 0; k < 2; k++) {
        long sum[2] = {0, 0}, n[2] = {0, 0}, lap = 0, nl = 0, hot = 0;
        for (int j = bh / 8; j < bh * 7 / 8; j += 2) for (int i = bw / 8; i < bw * 7 / 8; i += 2) {
            int px = box[0] + i, py = box[1] + j, c = k ? py : W - 1 - py, l = k ? H - 1 - px : px;
            if (c < 1 || l < 1 || c >= W - 1 || l >= H - 1) continue;
            const u8* q = y + (size_t)l * st + c; int v = *q, d = 4 * v - q[-1] - q[1] - q[-st] - q[st], hf = i >= bw / 2;
            sum[hf] += v; n[hf]++; lap += d < 0 ? -d : d; nl++; if (v > 245) hot++;
        }
        long t = n[0] + n[1]; if (!t) t = 1;
        o[k][0] = (int)((sum[0] + sum[1]) / t); o[k][1] = n[0] ? (int)(sum[0] / n[0]) : 0; o[k][2] = n[1] ? (int)(sum[1] / n[1]) : 0;
        o[k][3] = (int)(lap * 10 / t); o[k][4] = (int)(hot * 100 / t);
    }
    munmap(m, len);
    LOGI("face#%s%d whole=%d a: light=%d halves=%d/%d sharp=%d hot=%d b: light=%d halves=%d/%d sharp=%d hot=%d", what, no, (int)(all / (na ? na : 1)),
         o[0][0], o[0][1], o[0][2], o[0][3], o[0][4], o[1][0], o[1][1], o[1][2], o[1][3], o[1][4]);
}

struct hw_auth_token_t;
struct sec_fr_generated_challenge;
namespace std { inline namespace __1 {
template <class T> class allocator;
template <class T> struct char_traits;
template <class T, class A> class vector;
template <class C, class T, class A> class basic_string;
}}
typedef std::vector<unsigned char, std::allocator<unsigned char>> u8vec;
typedef std::basic_string<char, std::char_traits<char>, std::allocator<char>> cstr;

namespace android {
struct BufInfo;
template <typename T> class Vector;

class RefBase {
public:
    void incStrong(const void*) const;
    void decStrong(const void*) const;
protected:
    RefBase();
    virtual ~RefBase();
    virtual void onFirstRef();
    virtual void onLastStrongRef(const void* id);
    virtual bool onIncStrongAttempted(u32 flags, const void* id);
    virtual void onLastWeakRef(const void* id);
private:
    void* mRefs;
};

class FaceEngine : public RefBase {
public:
    FaceEngine();
    virtual ~FaceEngine();
    int init();
    int loadTA();
    int unloadTA();
    int forceUnloadTA(int);
    int release();
    int getAuthenticatorId(const u8vec&, unsigned long&);
    int initEnroll(const hw_auth_token_t*, unsigned int, const cstr&, sec_fr_generated_challenge&);
    int initAuth(const u8vec&, unsigned int, const u8vec&);
    int initTemplate(const cstr&, const u8vec&, unsigned int, hw_auth_token_t&);
    int sendTemplate(const u8vec&, unsigned int, bool&);
    int upgradeTemplate(unsigned int, u8vec&);
    int getSecurityLevel(unsigned int&);
    int updateAuthenticatorId(const u8vec&, u8vec&, unsigned long&);
    int generateChallenge(unsigned int, unsigned int, sec_fr_generated_challenge&);
    int checkValidHAT(const hw_auth_token_t*, sec_fr_generated_challenge&);
    int setParam(const u8vec&);
    int stopProcess();
    int getPreviewFrame(const BufInfo&, BufInfo&, u8vec&);
    int enrolled();
    int authenticated();
    bool isEnrollReady();
    bool isAuthReady();
    int onEnrollFrame(Vector<const BufInfo*>&, unsigned int, unsigned int&, unsigned int&,
                      unsigned int&, int&, u8vec&);
    int onAuthenticateFrame(Vector<const BufInfo*>&, unsigned int, unsigned int&, unsigned int&,
                            int&, u8vec&);
    int registered(u8vec&, unsigned long&, u8vec&);
    int verify(hw_auth_token_t&, unsigned long&, u8vec&, unsigned int&);
    int updateTemplate(u8vec&, unsigned int&);
private:
    u8 mPad[0x20];
};

FaceEngine::FaceEngine() { LOGI("FaceEngine shim v17 created (A50 engine backend)"); }
FaceEngine::~FaceEngine() { LOGI("FaceEngine shim destroyed"); }

int FaceEngine::init() {
    int r = sec_fr_engine_set_initialize();
    if (!g_tmpl) g_tmpl = (u8*)malloc(0x80000);
    LOGI("init: set_initialize=%d", r);
    return 0;
}
int FaceEngine::loadTA() {
    int r = sec_fr_engine_init();
    LOGI("loadTA: sec_fr_engine_init=%d", r);
    if (r == 0) { g_ta_loaded = 1; int l = sec_fr_engine_init_library(); LOGI("init_library=%d (optional)", l); }
    return r;
}
int FaceEngine::unloadTA() {
    g_enroll_ready = 0;
    if (!g_ta_loaded) return 0;
    int r = sec_fr_engine_deinit(); g_ta_loaded = 0;
    LOGI("unloadTA: deinit=%d", r);
    return 0;
}
int FaceEngine::forceUnloadTA(int) { return unloadTA(); }
int FaceEngine::release() { return 0; }

int FaceEngine::getSecurityLevel(unsigned int& lvl) {
    int v = 0, r;
    if (g_ta_loaded) r = sec_fr_engine_get_security_level(&v);
    else { sec_fr_engine_init(); r = sec_fr_engine_get_security_level(&v); sec_fr_engine_deinit(); }
    LOGI("getSecurityLevel r=%d level=%d", r, v);
    lvl = (unsigned int)v;
    return r;
}

int FaceEngine::generateChallenge(unsigned int a, unsigned int b, sec_fr_generated_challenge& out) {
    g_challenge = 0; g_blob_len = sizeof(g_blob); memset(g_blob, 0, sizeof(g_blob));
    int r = sec_fr_engine_pre_enroll(&g_challenge, g_blob, &g_blob_len);
    LOGI("generateChallenge(%u,%u): pre_enroll=%d challenge=%llu blob=%u", a, b, r,
         (unsigned long long)g_challenge, g_blob_len);
    u8* o = (u8*)&out;
    memset(o, 0, 0x40);
    g_user = a;
    *(u32*)(o + 0) = a;            // userId   (front end checks vs mActiveUserId)
    *(u32*)(o + 4) = b;            // sensorId (front end checks vs mSensorId)
    *(u64*)(o + 8) = g_challenge;
    if (r == 0 && g_challenge == 0) return -1010;
    return r;
}
int FaceEngine::checkValidHAT(const hw_auth_token_t* hat, sec_fr_generated_challenge&) {
    return hat ? 0 : -9;
}
int FaceEngine::initEnroll(const hw_auth_token_t* hat, unsigned int uid, const cstr& path,
                           sec_fr_generated_challenge&) {
    if (!hat) return -9;
    size_t n; const char* p = str_data((const Str*)&path, &n);
    u32 gid = (u32)prop_int("debug.ur.face.gid", (int)g_user);
    int r = sec_fr_engine_init_enroll(hat, g_blob, g_blob_len, gid, p, (u32)n);
    LOGI("initEnroll: gid=%u (faceId arg=%u)", gid, uid);
    P_SEC = prop_int("debug.ur.face.sec", 0);
    P_FMT = prop_int("debug.ur.face.fmt", 0);
    P_ROT = prop_int("debug.ur.face.rot", -1);
    P_ERR1 = prop_int("debug.ur.face.err1", 0);
    P_GAIN = prop_int("debug.ur.face.gain", 120); g_gain_log = 0;
    P_ECARRY = prop_int("debug.ur.face.ecarry", 0);
    P_UV = prop_int("debug.ur.face.uv", 0);
    P_EGAP = prop_int("debug.ur.face.egap", 900); g_last_ok_ms = 0; P_STATS = prop_int("debug.ur.face.stats", 0);
    LOGI("initEnroll uid=%u path=%.*s blob=%u -> %d | props sec=%d fmt=%d rot=%d err1=%d ecarry=%d egap=%d",
         uid, (int)n, p, g_blob_len, r, P_SEC, P_FMT, P_ROT, P_ERR1, P_ECARRY, P_EGAP);
    g_a50_state = 0; g_tmpl_len = 0; g_frames = 0;
    g_enroll_ready = (r == 0); box_reset();
    return r;
}
bool FaceEngine::isEnrollReady() { return g_enroll_ready != 0; }

int FaceEngine::onEnrollFrame(Vector<const BufInfo*>& frames, unsigned int, unsigned int& st,
                              unsigned int& aux, unsigned int& progress, int& acquired, u8vec&) {
    const VecImpl* v = (const VecImpl*)&frames;
    int n = (int)v->count; if (n > 3) n = 3;
    A50Frame f[3]; memset(f, 0, sizeof(f));
    int own[3] = {0, 0, 0};
    int got = 0;
    for (int k = 0; k < n; k++) {
        const A51Buf* b = ((const A51Buf* const*)v->storage)[k];
        if (!b) continue;
        int m = make_frame(b, &f[got]);
        if (m >= 0) { own[got] = (m == 0); got++; }
    }
    st = 0; aux = 0; progress = 0; acquired = 0;
    if (!got) return -2;
    if (P_EGAP > 0 && g_last_ok_ms && now_ms() - g_last_ok_ms < P_EGAP) {
        for (int k = 0; k < got; k++) if (own[k]) close(f[k].fd);
        return 0;                        // same as a skipped frame (engine ret 1)
    }
    if (g_frames < 2)
        LOGI("a50frame fd=%d %dx%d stride=%d slice=%d rot=%d fmt=%d size=%d off=%d sec=%d own=%d",
             f[0].fd, f[0].width, f[0].height, f[0].stride, f[0].slice, f[0].rotation, f[0].format,
             f[0].buf_size, f[0].offset, f[0].is_secure, own[0]);
    // A50 renderWorkingThread: state=0 for each new frame set; while the engine answers
    // state 3 ("more work on this frame") it calls again with the same frames.
    // ecarry=1: feed the previous frame's state back in (v6-v9 behaviour, gave the
    // better-matching templates); ecarry=0: reset to 0 per frame like the A50 service.
    A50Out out; memset(&out, 0, sizeof(out)); if (P_ECARRY) out.state = g_a50_state;
    u32 tl = 0; int r = 0, pass = 0;
    do {
        int st_in = out.state; memset(&out, 0, sizeof(out)); out.state = st_in;
        u32 t = 0;
        r = sec_fr_engine_on_enroll_frame(got, f, g_tmpl, &t, &out);
        if (t) tl = t;
    } while (out.state == 3 && ++pass < 8);
    box_set(out.coords);
    if (r == 0) face_stats(&f[0], out.coords, "E", g_frames);
    for (int k = 0; k < got; k++) if (own[k]) close(f[k].fd);
    g_a50_state = out.state;
    if (tl) g_tmpl_len = tl;
    if (r == 0) g_last_ok_ms = now_ms();
    if (g_frames < 60 || r == 0 || out.progress == 100)
        LOGI("onEnrollFrame#%d ret=%d progress=%d state=%d tmpl=%u ab=%d,%d box=[%d %d %d %d] img=%dx%d rot=%d",
             g_frames, r, out.progress, out.state, tl, out.a, out.b,
             out.coords[0], out.coords[1], out.coords[2], out.coords[3],
             f[0].width, f[0].height, f[0].rotation);
    g_frames++;
    if (r == 1 && P_ERR1) return -1;   // A50 service treats 1 as hard error
    if (r == 1) return 0;               // test mode: skip frame, keep enrolling
    st = (unsigned int)r;
    acquired = r;
    progress = (unsigned int)out.progress;
    return 0;
}
int FaceEngine::registered(u8vec& sid, unsigned long& auth_id, u8vec& tmpl) {
    g_sid_len = sizeof(g_sid);
    int r = sec_fr_engine_enrolled(g_sid, &g_sid_len, &g_auth_id);
    LOGI("registered: enrolled=%d sid=%u authId=%llu tmpl=%u", r, g_sid_len,
         (unsigned long long)g_auth_id, g_tmpl_len);
    if (r) return r;
    vec_assign((VecU8*)&sid, g_sid, g_sid_len);
    vec_assign((VecU8*)&tmpl, g_tmpl, g_tmpl_len);
    auth_id = g_auth_id;
    return 0;
}
int FaceEngine::enrolled() { g_enroll_ready = 0; return 0; }
int FaceEngine::stopProcess() { return 0; }
int FaceEngine::setParam(const u8vec&) { return 0; }
// A51 FaceDisplayManager::processFrame sizes `vec` to in.size, then renders `out` + vec.
// Same contract as the A51 engine's non-secure path: copy the frame bytes into vec,
// fill out w/h/stride/slice/format/rotation/size.
int FaceEngine::getPreviewFrame(const BufInfo& inb, BufInfo& outb, u8vec& vec) {
    const A51Buf* b = (const A51Buf*)&inb;
    u8* o = (u8*)&outb;
    VecU8* v = (VecU8*)&vec;
    int w = b->i(0x18), h = b->i(0x1c), stride = b->i(0x20), slice = b->i(0x24);
    int sz = b->i(0x30), off = b->i(0x38), fd = b->i(0x10);
    if (w <= 0 || h <= 0) return -1;
    if (stride < w) stride = w;
    if (slice < h) slice = h;
    size_t cap = (size_t)(v->e - v->b);
    const u8* Y = b->p(0x48);
    int rc = -1;
    if (Y) {                                  // CPU planes: pack NV21
        size_t ysz = (size_t)w * h, need = ysz + ysz / 2;
        if (cap < need || !v->b) goto out;
        const u8 *Cb = b->p(0x50), *Cr = b->p(0x58);
        for (int r = 0; r < h; r++) memcpy(v->b + (size_t)r * w, Y + (size_t)r * stride, w);
        u8* vu = v->b + ysz;
        long d = (long)(Cb - Cr);
        if (Cb && Cr && d == 1) {
            for (int r = 0; r < h / 2; r++) memcpy(vu + (size_t)r * w, Cr + (size_t)r * stride, w);
        } else if (Cb && Cr) {
            int cs = d == -1 ? stride : stride / 2, step = d == -1 ? 2 : 1;
            for (int r = 0; r < h / 2; r++)
                for (int c = 0; c < w / 2; c++) {
                    vu[(size_t)r * w + 2 * c]     = Cr[(size_t)r * cs + c * step];
                    vu[(size_t)r * w + 2 * c + 1] = Cb[(size_t)r * cs + c * step];
                }
        } else memset(vu, 128, ysz / 2);
        stride = w; slice = h; sz = (int)need; rc = 0;
    } else {                                  // dmabuf fd: map and copy raw
        if (fd < 0) goto out;
        if (sz <= 0) sz = stride * slice * 3 / 2;
        if (cap < (size_t)sz || !v->b) goto out;
        long pg = off & ~4095L, delta = off - pg;
        void* m = mmap(0, (size_t)sz + delta, 1 /*PROT_READ*/, 1 /*MAP_SHARED*/, fd, pg);
        if (m == (void*)-1 || !m) goto out;
        memcpy(v->b, (u8*)m + delta, (size_t)sz);
        munmap(m, (size_t)sz + delta);
        rc = 0;
    }
out:
    if (g_prev_n < 3 || rc)
        if (g_prev_n < 20)
            LOGI("preview#%d rc=%d %dx%d stride=%d slice=%d fmt=%d rot=%d size=%d cap=%zu Y=%p fd=%d",
                 g_prev_n, rc, w, h, stride, slice, b->i(0x28), b->i(0x2c), sz, cap, Y, fd);
    g_prev_n++;
    if (rc) return rc;
    *(int*)(o + 0x18) = w;      *(int*)(o + 0x1c) = h;
    *(int*)(o + 0x20) = stride; *(int*)(o + 0x24) = slice;
    *(int*)(o + 0x28) = b->i(0x28); *(int*)(o + 0x2c) = b->i(0x2c);
    *(int*)(o + 0x30) = sz;
    return 0;
}

int FaceEngine::getAuthenticatorId(const u8vec&, unsigned long& id) { id = g_auth_id; return 0; }
int FaceEngine::updateAuthenticatorId(const u8vec& in, u8vec& out, unsigned long& id) {
    const VecU8* s = (const VecU8*)&in; vec_assign((VecU8*)&out, s->b, (size_t)(s->e - s->b));
    id = g_auth_id; return 0;
}

// ---- authentication (A51 order: initTemplate -> sendTemplate -> initAuth -> frames -> verify)
// A50 order:          init_authenticate -> send_template -> hmac key -> frames -> authenticated
int FaceEngine::initTemplate(const cstr& path, const u8vec& sid, unsigned int uid, hw_auth_token_t&) {
    size_t n; const char* p = str_data((const Str*)&path, &n);
    if (n >= sizeof(g_path)) n = sizeof(g_path) - 1;
    memcpy(g_path, p, n); g_path[n] = 0; g_path_len = (u32)n; g_uid = uid;
    const VecU8* v = (const VecU8*)&sid;
    size_t sl = (size_t)(v->e - v->b);
    if (sl && sl <= sizeof(g_sid)) { memcpy(g_sid, v->b, sl); g_sid_len = (u32)sl; }
    g_auth_ready = 0; g_matched = 0;
    LOGI("initTemplate uid=%u path=%s sid=%zu", uid, g_path, sl);
    return 0;
}
int FaceEngine::sendTemplate(const u8vec& t, unsigned int fid, bool& upgrade) {
    upgrade = false;
    const VecU8* v = (const VecU8*)&t;
    size_t n = (size_t)(v->e - v->b);
    if (!n || n > 0x80000) { LOGE("sendTemplate: bad size %zu", n); return -1; }
    if (!g_auth_tmpl) g_auth_tmpl = (u8*)malloc(0x80000);
    if (!g_auth_tmpl) return -1;
    memcpy(g_auth_tmpl, v->b, n); g_auth_tmpl_len = (u32)n; g_auth_fid = fid;
    LOGI("sendTemplate fid=%u len=%zu (queued)", fid, n);
    return 0;
}
int FaceEngine::upgradeTemplate(unsigned int, u8vec&) { return 0; }
int FaceEngine::initAuth(const u8vec& ch, unsigned int usage, const u8vec&) {
    const VecU8* c = (const VecU8*)&ch;
    u32 cl = (u32)(c->e - c->b);
    g_op_id = 0;
    if (cl >= 8) memcpy(&g_op_id, c->b, 8);
    g_auth_ready = 0; g_matched = 0; g_a50_state = 0; g_frames = 0; box_reset();
    if (!g_auth_tmpl_len) { LOGE("initAuth: no template"); return -1; }
    P_SEC = prop_int("debug.ur.face.sec", 0);
    P_FMT = prop_int("debug.ur.face.fmt", 0);
    P_ROT = prop_int("debug.ur.face.rot", -1);
    P_GAIN = prop_int("debug.ur.face.gain", 120); g_gain_log = 0;
    P_UV = prop_int("debug.ur.face.uv", 0);
    P_STATS = prop_int("debug.ur.face.stats", 0);
    int pg = prop_int("debug.ur.face.gid", -1);
    u32 cand[3] = { pg >= 0 ? (u32)pg : g_uid, g_auth_fid, 1 };
    int r = -1;
    for (int t = 0; t < 3; t++) {
        if (t && (cand[t] == cand[0] || (t == 2 && cand[2] == cand[1]))) continue;
        r = sec_fr_engine_init_authenticate(cand[t], g_path, g_path_len, cl ? c->b : 0, cl, usage);
        LOGI("initAuth: init_authenticate(gid=%u ch=%u usage=%u)=%d", cand[t], cl, usage, r);
        if (r) continue;
        r = sec_fr_engine_send_template(g_auth_tmpl, g_auth_tmpl_len, g_auth_fid);
        LOGI("initAuth: send_template(gid=%u fid=%u len=%u)=%d", cand[t], g_auth_fid, g_auth_tmpl_len, r);
        if (r == 0) break;
    }
    if (r) return r;
    if (!g_hmac_len) {
        u32 kl = sizeof(g_hmac);
        int k = sec_fr_engine_cache_hat_hmackey(g_hmac, &kl);
        LOGI("initAuth: cache_hat_hmackey=%d len=%u", k, kl);
        if (k == 0) g_hmac_len = kl;
    }
    r = g_hmac_len ? sec_fr_engine_send_hat_hmackey(g_hmac, g_hmac_len) : -1;
    LOGI("initAuth: send_hat_hmackey=%d", r);
    if (r) { g_hmac_len = 0; return r; }
    g_auth_ready = 1;
    return 0;
}
bool FaceEngine::isAuthReady() { return g_auth_ready != 0; }
int FaceEngine::authenticated() { g_auth_ready = 0; return 0; }

// A51 result codes: 3000 match -> identify/verify, 100 reject, 3/4 count as miss,
// 11 = ignore frame, anything else = acquired hint.
int FaceEngine::onAuthenticateFrame(Vector<const BufInfo*>& frames, unsigned int, unsigned int& result,
                                    unsigned int& flags, int& acquired, u8vec&) {
    (void)flags;
    acquired = 0;
    const VecImpl* v = (const VecImpl*)&frames;
    int n = (int)v->count; if (n > 3) n = 3;
    A50Frame f[3]; memset(f, 0, sizeof(f));
    int own[3] = {0, 0, 0}, got = 0;
    for (int k = 0; k < n; k++) {
        const A51Buf* b = ((const A51Buf* const*)v->storage)[k];
        if (!b) continue;
        int m = make_frame(b, &f[got]);
        if (m >= 0) { own[got] = (m == 0); got++; }
    }
    if (!got) { result = 11; return 0; }
    A50Out out; memset(&out, 0, sizeof(out));
    int r = 0, pass = 0;
    do {
        int st_in = out.state; memset(&out, 0, sizeof(out)); out.state = st_in;
        r = sec_fr_engine_on_authenticate_frame(got, f, &out);
        if (r != 0 || out.b == 3000 || out.b == 100) break;
    } while (out.state == 3 && ++pass < 8);
    box_set(out.coords);
    if (g_frames < 16) face_stats(&f[0], out.coords, "A", g_frames);
    if (pass && g_frames < 40) LOGI("onAuthFrame#%d extra passes=%d", g_frames, pass);
    for (int k = 0; k < got; k++) if (own[k]) close(f[k].fd);
    g_a50_state = out.state;
    if (g_frames < 40 || r == 0)
        LOGI("onAuthFrame#%d ret=%d res=%d state=%d box=[%d %d %d %d]", g_frames, r, out.b,
             out.state, out.coords[0], out.coords[1], out.coords[2], out.coords[3]);
    g_frames++;
    if (r == 0) {
        if (out.b == 3000) { g_matched = 1; result = 3000; return 0; }
        if (out.b == 100) { result = 100; return 0; }
        result = 4; return 0;                        // processed, no match
    }
    if (r == 3 || r == 4) { result = (unsigned)r; acquired = r; return 0; }
    if (r == 1 || r == 1000) { result = 11; return 0; }
    result = 0; acquired = r;                         // hint (2 no face, 7 position, ...)
    return 0;
}
int FaceEngine::verify(hw_auth_token_t& hat, unsigned long& auth_id, u8vec& out, unsigned int& fid) {
    u8* h = (u8*)&hat;
    memset(h, 0, 0x45);
    memcpy(h + 1, &g_op_id, 8);                       // challenge = operation id
    u64 aid = g_auth_id; memcpy(h + 0x11, &aid, 8);
    *(u32*)(h + 0x19) = 8;                           // same prefill as A50 FaceService
    static u8 buf[0x200]; u32 bl = sizeof(buf); u32 f = 0;
    int r = sec_fr_engine_authenticated(3000, h, g_sid, g_sid_len, &aid, buf, &bl, &f);
    LOGI("verify: authenticated=%d fid=%u authId=%llu out=%u sid=%u", r, f,
         (unsigned long long)aid, bl, g_sid_len);
    g_matched = 0;
    if (r) return r;
    if (aid) g_auth_id = aid;
    auth_id = aid; fid = f ? f : g_auth_fid;
    vec_assign((VecU8*)&out, buf, bl <= sizeof(buf) ? bl : 0);
    return 0;
}
// returning non-zero makes the front end skip storing a template update (keeps 1tmpl.dat intact)
int FaceEngine::updateTemplate(u8vec&, unsigned int&) { return -1; }
} // namespace android
