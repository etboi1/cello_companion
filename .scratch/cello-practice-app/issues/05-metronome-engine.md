# 05: Metronome engine

**What to build:** The Metronome actually plays. The click pattern is computed from time signature, Subdivision, and per-beat Beat sounds, and played sample-accurately on the audio engine through the Audio coordinator. The beat blocks track the real playback position. The Metronome keeps playing across tabs and shows a "now playing" indicator that can stop it from anywhere. Metronome settings reset to the defaults on every launch.

**Blocked by:** 02

**Status:** ready-for-agent

- [x] Defaults on every launch: 4/4, 100 BPM, no Subdivision, first beat accented
- [x] Time signatures include 4/4, 3/4, 2/4, 6/8, 3/8; in x/8 meters every eighth clicks, with default accents on 1 and 4 (6/8) or 1 (3/8)
- [x] In x/8 meters the tempo counts dotted quarters (6/8 at 60 BPM = 2 seconds a bar); a Subdivision splits each eighth; a silent beat silences its Subdivision clicks too
- [x] Subdivision none, 2, 3, or 4 per beat
- [x] Tapping a beat block cycles accent → normal → silent, and playback reflects it
- [x] Tempo 30–300 BPM via − / +, clamped
- [ ] Playback is sample-accurate (no drift at 300 BPM over a minute, checked by hand)
- [x] Keeps playing across tab changes; a "now playing" indicator can stop it from any tab
- [x] Unit tests cover click patterns for 4/4, 3/4, 6/8, 3/8 with Subdivisions and Beat sounds, and tempo clamping
- [x] Coordinator tests: Detect does not run while the Metronome plays

## Comments

- Implemented. Click timing is computed from an anchor so it can't drift (tested: exactly 60 s of clicks at 300 BPM, and at 113 BPM where clicks fall between samples). In the Simulator, 240 BPM produced 4 clicks a second before, during, and after a recording.
- Still to check by ear on a device: timing feel at 300 BPM over a minute, and the click sounds. Tap tempo is still the first version until ticket 06.
