// Camera shim for the A50 libsecimaging_pdk.camera.samsung.so on Android 17.
//
// (1) MediaPlayer ABI forward:
//     The A50 library calls MediaPlayer(const AttributionSourceState&); Android 17's libmedia only
//     has MediaPlayer(const AttributionSourceState&, audio_session_t). Forward with
//     AUDIO_SESSION_ALLOCATE (0), the default value of that argument in AOSP.
//
// (2) HWUI idle-purge no-op (Effects > Face crash fix):
//     The camera UI RenderThread crashes in libhwui GrDirectContext::performDeferredCleanup when
//     Skia's idle GPU-resource purge frees a Mali resource the effect already tore down
//     (use-after-free: PC jumps into freed heap). performDeferredCleanup returns void and only does
//     the idle purge, so we no-op it in the camera process by overwriting its entry with RET.
//     Remaining cleanup still happens safely at context teardown on camera close.
//     Guarded by the libhwui GNU build-id, so it only ever patches the exact build we verified.
//
// Freestanding: no system headers, no linked libs beyond libmedia. dl_iterate_phdr / mprotect /
// __android_log_print are left undefined and resolved at load time from the camera's own
// libc/libdl/liblog. Cache maintenance is done inline so we need no compiler-rt __clear_cache.

// ---- (1) MediaPlayer forward --------------------------------------------------------------
enum audio_session_t : int {};
namespace android {
namespace content { class AttributionSourceState; }
class MediaPlayer {
public:
    MediaPlayer(const content::AttributionSourceState& a, audio_session_t s);
    MediaPlayer(const content::AttributionSourceState& a);
};
MediaPlayer::MediaPlayer(const content::AttributionSourceState& a)
    : MediaPlayer(a, static_cast<audio_session_t>(0)) {}
}

// ---- minimal freestanding decls -----------------------------------------------------------
typedef unsigned long  u64;
typedef unsigned int   u32;
typedef unsigned short u16;
typedef unsigned long  uptr;

struct Phdr { u32 p_type; u32 p_flags; u64 p_offset; u64 p_vaddr;
              u64 p_paddr; u64 p_filesz; u64 p_memsz; u64 p_align; };
struct Nhdr { u32 n_namesz; u32 n_descsz; u32 n_type; };
struct dl_phdr_info { u64 dlpi_addr; const char* dlpi_name; const Phdr* dlpi_phdr; u16 dlpi_phnum; };

extern "C" int  dl_iterate_phdr(int (*cb)(dl_phdr_info*, unsigned long, void*), void*);
extern "C" int  mprotect(void*, unsigned long, int);
extern "C" int  __android_log_print(int, const char*, const char*, ...);

static const int PT_NOTE = 4;
static const int PROT_RX  = 0x1 | 0x4;        // READ|EXEC
static const int PROT_RWX = 0x1 | 0x2 | 0x4;  // READ|WRITE|EXEC

// libhwui.so this ROM ships (from the Effects>Face tombstone). Only this exact build is patched.
static const unsigned char kBuildId[16] = {
    0x88,0x70,0x40,0xed,0x76,0x71,0x33,0xdd,0xc6,0xa2,0xe2,0xfa,0xfb,0xe1,0x53,0xdc };
// GrDirectContext::performDeferredCleanup(...) entry = 0x4045c8 (crash pc) - 2168 (+offset in frame).
static const uptr kFuncOff = 0x403D50;
static const u32  kRet     = 0xD65F03C0;       // AArch64 'ret'

static bool eq16(const unsigned char* a, const unsigned char* b) {
    for (int i = 0; i < 16; i++) if (a[i] != b[i]) return false;
    return true;
}
static bool has_hwui(const char* s) {               // s contains "libhwui.so"?
    const char* t = "libhwui.so";
    for (const char* p = s; *p; p++) {
        const char* a = p; const char* b = t;
        while (*a && *b && *a == *b) { a++; b++; }
        if (!*b) return true;
    }
    return false;
}
static void flush_i(void* p) {                      // clean+invalidate one instruction, no libc
    asm volatile("dc cvau, %0\n dsb ish\n ic ivau, %0\n dsb ish\n isb\n" :: "r"(p) : "memory");
}

static int cb(dl_phdr_info* info, unsigned long, void* data) {
    if (!info->dlpi_name || !has_hwui(info->dlpi_name)) return 0;
    bool ok = false;
    for (int i = 0; i < info->dlpi_phnum; i++) {
        const Phdr* ph = &info->dlpi_phdr[i];
        if (ph->p_type != PT_NOTE) continue;
        const char* p   = (const char*)(info->dlpi_addr + ph->p_vaddr);
        const char* end = p + ph->p_memsz;
        while (p + sizeof(Nhdr) <= end) {
            const Nhdr* n = (const Nhdr*)p;
            const char* name = p + sizeof(Nhdr);
            const char* desc = name + ((n->n_namesz + 3) & ~3u);
            if (n->n_type == 3 && n->n_descsz == 16 &&
                eq16((const unsigned char*)desc, kBuildId)) { ok = true; break; }
            p = desc + ((n->n_descsz + 3) & ~3u);
        }
        if (ok) break;
    }
    if (!ok) { __android_log_print(5, "URHWUIFIX", "libhwui build-id mismatch - not patching"); return 1; }

    u32* fn = (u32*)(info->dlpi_addr + kFuncOff);
    uptr page = (uptr)fn & ~(uptr)0xFFF;
    if (mprotect((void*)page, 0x2000, PROT_RWX) != 0) {
        __android_log_print(6, "URHWUIFIX", "mprotect failed"); return 1;
    }
    fn[0] = kRet;
    mprotect((void*)page, 0x2000, PROT_RX);
    flush_i(fn);
    *(int*)data = 1;
    __android_log_print(4, "URHWUIFIX", "performDeferredCleanup no-op installed at %p", (void*)fn);
    return 1;
}

__attribute__((constructor))
static void ur_patch_hwui() { int done = 0; dl_iterate_phdr(cb, &done); }
