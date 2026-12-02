# 11: Save and manage Recordings

**What to build:** Save in the recorder uploads the audio to Cloud Storage under the user's path, then writes a Recording document with an automatic title like "Recording 2", and the Recording appears on its Practice Note. If offline, Save is unavailable with a message that a connection is needed. On a Practice Note, each Recording can be played, renamed, and deleted (document and audio file). Deleting a Practice Note now also deletes all its Recordings and their audio files.

**Blocked by:** 09, 10

**Status:** ready-for-agent

- [ ] Save uploads the `.m4a` (keyed by Recording id, per-user path) then writes the Recording (userId, practiceNoteId, title, fileName, durationSeconds, createdAt)
- [ ] Auto titles "Recording N" are numbered per Practice Note
- [ ] Offline: Save is unavailable with a "connection needed" message; nothing is half-saved
- [ ] Recordings listed on their Practice Note, playable, renamable, and individually deletable
- [ ] Deleting a Practice Note deletes its Recording documents and their Storage files
- [ ] Firestore and Storage security rules restrict Recordings and audio to their owner; a Recording can't be written without a Practice Note
- [ ] Emulator tests cover save, rename, delete, cascading delete, and cross-user access denied
