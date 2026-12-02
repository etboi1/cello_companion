# 10: Recorder (capture only)

**What to build:** The Record button on a Practice Note opens the full-screen recorder, which actually records. The user sees the microphone input level, can start, pause, resume, and stop, then plays the take back on the recorder screen. Discard (with confirmation) throws it away. Through the Audio coordinator, only one thing uses the microphone at a time: Detect can't run during a Recording, and the Metronome may keep playing. Saving to the journal comes in ticket 11.

**Blocked by:** 02

**Status:** ready-for-agent

- [x] Recorder is full screen and can't be left accidentally mid-recording
- [x] Records `.m4a` with a live input level meter; start, pause, resume, stop work
- [x] After stop, the take plays back on the recorder screen
- [x] Discard asks for confirmation, then deletes the local file and closes the recorder
- [x] Coordinator tests (fake audio): while a Recording is active Detect can't start; Metronome + Recording is allowed
- [ ] Metronome audible during recording verified by hand once ticket 05 lands

## Comments

- Implemented with AVAudioRecorder (.m4a, 44.1 kHz mono AAC, metering for the level meter) and AVAudioPlayer for review playback. In the Simulator a test recording produced a valid 1.5 s .m4a, and the Metronome kept rendering clicks while it recorded.
- Save is hidden until ticket 11; a finished take can only be discarded for now.
- Still to check by hand: recording quality on a device, the level meter moving with real playing, playback, and hearing the Metronome during a recording.
