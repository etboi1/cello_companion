# 02: Audio coordinator + live Detect

**What to build:** Introduce the Audio coordinator, the single observable model every screen uses for Detect, Drone, Metronome, and Recording, with real audio input/output behind an interface so it can run against a fake in tests. Add the pitch detector (about 65 Hz / C2 to about 2093 Hz / C7). Detect now shows the real detected Pitch, frequency in Hz, and cents needle from the microphone, turning green when in tune. The app opens straight to the Tuner in Detect with nothing else running, and Detect listens only while the Detect view is on screen.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] At launch, only Detect is on (no Drone, Metronome, or Recording)
- [x] Detect shows the live Pitch (with octave), Hz, and cents from the microphone, using the current Reference pitch
- [x] The microphone is on only while the Detect view is visible; leaving the view or tab stops listening
- [x] Microphone permission is requested, and a denied permission is handled gracefully on the Detect screen
- [x] Coordinator tests (fake audio) cover: launch → only Detect on; Detect stops when its view disappears
- [x] The loading screen shows only while the app is actually starting up
- [ ] Detection accuracy verified by hand on a device across the cello's range

## Comments

- Implemented. Verified in the Simulator: a 220 Hz test tone played through the Mac's speakers read as A3, 220.1 Hz, +1¢, in tune, with the trace moving. Still to do by hand: accuracy with a real cello on a device across C2–C7. Watch for the first moment of each bowed note, where the detector briefly gave wrong frequencies (e.g. 331 or 372 Hz) on the test tone before settling.
- Follow-up (with ticket 04): the real C2 cello sample showed a YIN octave error. A low cello string's fundamental can be ~50× weaker than its second harmonic, so the detector read C2 as C3. It now checks twice and three times the first-dip lag for low Pitches; tested with a weak-fundamental tone and all 16 recorded cello samples.
