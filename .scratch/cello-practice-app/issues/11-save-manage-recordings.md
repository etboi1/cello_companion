# 11: Save and manage Recordings

**What to build:** Save in the recorder uploads the audio to Cloud Storage under the user's path, then writes a Recording document with an automatic title like "Recording 2", and the Recording appears on its Practice Note. If offline, Save is unavailable with a message that a connection is needed. On a Practice Note, each Recording can be played, renamed, and deleted (document and audio file). Deleting a Practice Note now also deletes all its Recordings and their audio files.

**Blocked by:** 09, 10

**Status:** ready-for-agent

- [x] Save uploads the `.m4a` (keyed by Recording id, per-user path) then writes the Recording (userId, practiceNoteId, title, fileName, durationSeconds, createdAt)
- [x] Auto titles "Recording N" are numbered per Practice Note
- [x] Offline: Save is unavailable with a "connection needed" message; nothing is half-saved
- [x] Recordings listed on their Practice Note, playable, renamable, and individually deletable
- [x] Deleting a Practice Note deletes its Recording documents and their Storage files
- [x] Firestore and Storage security rules restrict Recordings and audio to their owner; a Recording can't be written without a Practice Note
- [x] Emulator tests cover save, rename, delete, cascading delete, and cross-user access denied

## Comments

- Implemented. Each Practice Note keeps a running count of its Recordings, so numbers never repeat, even after deleting every Recording or renaming one. Saving is all or nothing: the audio uploads first, then one transaction takes the number, creates the Practice Note if it's new (even if blank), and writes the Recording; if that fails, the audio is removed. Deleting a Practice Note asks the server for its Recordings (including ones this device hasn't loaded); offline, a Practice Note with Recordings can't be deleted. Security tests were checked by loosening the Firestore and Storage rules: they then fail.
- Still to check by hand: recording, saving, playing, renaming, and deleting in the Simulator or on a device, and Save showing "needs an internet connection" with the network off.
