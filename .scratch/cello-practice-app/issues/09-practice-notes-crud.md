# 09: Practice Journal: Practice Notes CRUD

**What to build:** The Notes tab shows the logged-in user's real Practice Notes from Firestore, replacing the sample data, through the Practice Journal interface. Notes are listed newest first under one header per day, and each row shows the title or, if there's no title, the time of day. "+" creates a note; tapping a note opens it for editing; changes autosave on back; a new note left completely empty is discarded and never written. The trash icon deletes a note after a confirmation that warns its Recordings will be deleted too. Notes can be read and edited offline and sync later.

**Blocked by:** 08

**Status:** ready-for-agent

- [ ] Create, read, update (bumps updatedAt), and delete Practice Notes through the Practice Journal
- [ ] Newest first, grouped by day from createdAt; several notes per day supported
- [ ] Untitled notes show their time of day in the list
- [ ] An entirely empty new note is discarded on back
- [ ] Delete asks for confirmation, mentioning that Recordings will be deleted
- [ ] Firestore offline persistence enabled; editing offline syncs when back online
- [ ] Firestore security rules: a user can read/write only Practice Notes whose userId is their uid
- [ ] Emulator tests cover CRUD, empty-note discard, ordering and day grouping, and user A cannot read or write user B's notes
