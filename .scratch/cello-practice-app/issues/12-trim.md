# 12: Trim

**What to build:** The user can Trim audio off the start and end of a Recording, both in the recorder before saving and on a saved Recording from its Practice Note. Trimming a saved Recording re-exports the audio, replaces the stored file, and updates its duration.

**Blocked by:** 11

**Status:** ready-for-agent

- [x] Trim UI picks start and end points with preview playback
- [x] Trimming before saving changes what gets uploaded
- [x] Trimming a saved Recording replaces its Storage file and updates durationSeconds
- [x] Trim requires a connection for saved Recordings, with the same offline message as Save
- [x] Emulator test: trimming a saved Recording updates its document and file

## Comments

- Implemented. AudioTrimmer re-exports the kept range (tested on a generated three-Pitch .m4a: right length, right audio). Trimming a Take replaces it, so Save uploads the trimmed audio. Trimming a saved Recording uploads the trimmed audio over the stored file and updates durationSeconds; if that update fails, the original audio is put back. The trim sheet previews the selected range.
- Still to check by hand: the trim sheet's sliders and preview, and trimming in the recorder and on a saved Recording. The sheet's waveform is still a placeholder drawing, not the real audio.
