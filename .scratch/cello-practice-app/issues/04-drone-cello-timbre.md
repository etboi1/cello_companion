# 04: Cello Drone timbre

**What to build:** Add the cello Drone timbre, played from the recorded cello samples and limited to C2–B5. Selecting "cello" in Play Drone plays a steady, loop-sustained cello tone at the chosen Pitch, following the Reference pitch, with the octave stepper capped at octave 5.

**Blocked by:** 03

**Status:** ready-for-agent

**Samples (supplied):**

- 16 recorded samples: C, D#, F#, and A in octaves 2–5 (C2 up to A5), tuned to A4 = 440 Hz.
- Uncompressed WAV, 16-bit PCM, 44.1 kHz, **stereo**, about 6–10 seconds each, sustained arco with no vibrato.
- Named `Cello_<Pitch>.wav` with sharps, e.g. `Cello_C2.wav`, `Cello_D#2.wav`.
- Already in the app's source folder under `DroneSamples/Cello`, which Xcode bundles with the app automatically.
- Each Pitch plays from its nearest sample, which is at most 1 semitone away, except A#5 and B5, which are shifted up from A5 by 1 and 2 semitones.

**Acceptance criteria:**

- [ ] Selecting the cello Drone timbre plays a sustained tone that loops seamlessly (no audible click or gap)
- [ ] Every Pitch C2–B5 plays from its nearest sample, pitch-shifted, at the correct frequency for the current Reference pitch
- [ ] The octave stepper is limited to octaves 2–5 when the cello timbre is selected (no C6), and an out-of-range selection is clamped when switching from organ
- [ ] A missing or unreadable sample fails gracefully (the Drone doesn't crash the app)
- [ ] Sound quality verified by hand on a device, including B5 (the largest pitch shift)
