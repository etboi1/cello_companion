# 05: Metronome engine

**What to build:** The Metronome actually plays. The click pattern is computed from time signature, Subdivision, and per-beat Beat sounds, and played sample-accurately on the audio engine through the Audio coordinator. The beat blocks track the real playback position. The Metronome keeps playing across tabs and shows a "now playing" indicator that can stop it from anywhere. Metronome settings reset to the defaults on every launch.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Defaults on every launch: 4/4, 100 BPM, no Subdivision, first beat accented
- [ ] Time signatures include 4/4, 3/4, 2/4, 6/8, 3/8; in x/8 meters every eighth clicks, with default accents on 1 and 4 (6/8) or 1 (3/8)
- [ ] Subdivision none, 2, 3, or 4 per beat
- [ ] Tapping a beat block cycles accent → normal → silent, and playback reflects it
- [ ] Tempo 30–300 BPM via − / +, clamped
- [ ] Playback is sample-accurate (no drift at 300 BPM over a minute, checked by hand)
- [ ] Keeps playing across tab changes; a "now playing" indicator can stop it from any tab
- [ ] Unit tests cover click patterns for 4/4, 3/4, 6/8, 3/8 with Subdivisions and Beat sounds, and tempo clamping
- [ ] Coordinator tests: Detect does not run while the Metronome plays
