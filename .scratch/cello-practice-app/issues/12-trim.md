# 12: Trim

**What to build:** The user can Trim audio off the start and end of a Recording, both in the recorder before saving and on a saved Recording from its Practice Note. Trimming a saved Recording re-exports the audio, replaces the stored file, and updates its duration.

**Blocked by:** 11

**Status:** ready-for-agent

- [ ] Trim UI picks start and end points with preview playback
- [ ] Trimming before saving changes what gets uploaded
- [ ] Trimming a saved Recording replaces its Storage file and updates durationSeconds
- [ ] Trim requires a connection for saved Recordings, with the same offline message as Save
- [ ] Emulator test: trimming a saved Recording updates its document and file
