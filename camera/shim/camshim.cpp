// Camera shim for the A50 libsecimaging_pdk.camera.samsung.so on Android 17.
//
// (1) MediaPlayer ABI forward:
//     The A50 library calls MediaPlayer(const AttributionSourceState&); Android 17's libmedia only
//     has MediaPlayer(const AttributionSourceState&, audio_session_t). Forward with
//     AUDIO_SESSION_ALLOCATE (0), which is the default value of that argument in AOSP.
//
// (2) HWUI idle-purge no-op (Effects > Face crash fix):
//     The camera UI RenderThread crashes in libhwui GrDirectContext::performDeferredCleanup when
//     Skia's idle GPU-resource purge frees a Mali resource the effect already tore down
//     (use-after-free: PC jumps into freed heap). performDeferredCleanup returns void and only does
//     the idle purge, so we no-op it in the camera process by overwriting its entry with RET.
//     Remaining cleanup still happens safely at context teardown on camera close.
//     Guarded by the libhwui GNU build-id, so it only ever patches the exact build we verified.

#include <link.h>
#include <elf.h>
#include <sys/mman.h>
#include <string.h>
#include <stdint.h>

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

// ---- (2) HWUI idle-purge no-op ------------------------------------------------------------
extern "C" int __android_log_print(int prio, const char* tag, const char* fmt, ...);

// libhwui.so this ROM ships (from the Effects>Face tombstone). Only this exact build is patched.
static const unsigned char kBuildId[] = {
    0x88,0x70,0x40,0xed,0x76,0x71,0x33,0xdd,0xc6,0xa2,0xe2,0xfa,0xfb,0xe1,0x53,0xdc };
// GrDirectContext::performDeferredCleanup(...) entry = 0x4045c8 (crash pc) - 2168 (+offset in frame).
static const uintptr_t kFuncOff = 0x403D50;
static const uint32_t  kRet     = 0xD65F03C0;  // AArch64 'ret'

static bool note_has_buildid(const ElfW(Phdr)* ph, uintptr_t base) {
    const char* p   = (const char*)(base + ph->p_vaddr);
    const char* end = p + ph->p_memsz;
    while (p + sizeof(ElfW(Nhdr)) <= end) {
        const ElfW(Nhdr)* n = (const ElfW(Nhdr)*)p;
        const char* name = p + sizeof(*n);
        const char* desc = name + ((n->n_namesz + 3) & ~3u);
        if (n->n_type == NT_GNU_BUILD_ID && n->n_descsz == sizeof(kBuildId) &&
            memcmp(desc, kBuildId, sizeof(kBuildId)) == 0)
            return true;
        p = desc + ((n->n_descsz + 3) & ~3u);
    }
    return false;
}

static int cb(struct dl_phdr_info* info, size_t, void* data) {
    if (!info->dlpi_name || !strstr(info->dlpi_name, "libhwui.so")) return 0;
    bool ok = false;
    for (int i = 0; i < info->dlpi_phnum; i++)
        if (info->dlpi_phdr[i].p_type == PT_NOTE &&
            note_has_buildid(&info->dlpi_phdr[i], info->dlpi_addr)) ok = true;
    if (!ok) {
        __android_log_print(5, "URHWUIFIX", "libhwui found but build-id mismatch - not patching");
        return 1;
    }
    uint32_t* fn    = (uint32_t*)(info->dlpi_addr + kFuncOff);
    uintptr_t page  = (uintptr_t)fn & ~(uintptr_t)0xFFF;
    if (mprotect((void*)page, 0x2000, PROT_READ|PROT_WRITE|PROT_EXEC) != 0) {
        __android_log_print(6, "URHWUIFIX", "mprotect failed");
        return 1;
    }
    fn[0] = kRet;
    mprotect((void*)page, 0x2000, PROT_READ|PROT_EXEC);
    __builtin___clear_cache((char*)fn, (char*)(fn + 1));
    *(int*)data = 1;
    __android_log_print(4, "URHWUIFIX", "performDeferredCleanup no-op installed at %p", (void*)fn);
    return 1;
}

__attribute__((constructor))
static void ur_patch_hwui() {
    int done = 0;
    dl_iterate_phdr(cb, &done);
}
