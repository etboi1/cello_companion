# 09: Practice Journal: Practice Notes CRUD

**What to build:** The Notes tab shows the logged-in user's real Practice Notes from Firestore, replacing the sample data, through the Practice Journal interface. Notes are listed newest first under one header per day, and each row shows the title or, if there's no title, the time of day. "+" creates a note; tapping a note opens it for editing; changes autosave on back; a new note left completely empty is discarded and never written. The trash icon deletes a note after a confirmation that warns its Recordings will be deleted too. Notes can be read and edited offline and sync later.

**Blocked by:** 08

**Status:** ready-for-agent

- [x] Create, read, update (bumps updatedAt), and delete Practice Notes through the Practice Journal
- [x] Newest first, grouped by day from createdAt; several notes per day supported
- [x] Untitled notes show their time of day in the list
- [x] An entirely empty new note is discarded on back
- [x] Delete asks for confirmation, mentioning that Recordings will be deleted
- [ ] Firestore offline persistence enabled; editing offline syncs when back online
- [x] Firestore security rules: a user can read/write only Practice Notes whose userId is their uid
- [x] Emulator tests cover CRUD, empty-note discard, ordering and day grouping, and user A cannot read or write user B's notes

## Comments

- Implemented, with Practice Journal tests against the emulators and pure tests for day grouping and row labels. The security-rules test was checked by loosening the rules: it then fails on read, update, and delete.
- Offline persistence is on, but "editing offline syncs when back online" hasn't been verified. Check by hand: turn off the Mac's network with the app open, edit a Practice Note, turn it back on, and watch the change appear in the emulator UI (http://127.0.0.1:4000/firestore) or the console.
- The delete confirmation mentions Recordings only when the Practice Note has some, which can't happen until ticket 11.
- Not yet checked by hand in the Simulator: the list, "+", editing, autosave on back, and delete.
