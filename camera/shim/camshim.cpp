// Camera shim for the A50 libsecimaging_pdk.camera.samsung.so on Android 17.
// The A50 library calls MediaPlayer(const AttributionSourceState&); Android 17's libmedia only
// has MediaPlayer(const AttributionSourceState&, audio_session_t). Forward with
// AUDIO_SESSION_ALLOCATE (0), which is the default value of that argument in AOSP.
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
