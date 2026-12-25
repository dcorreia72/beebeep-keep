BeeBEEP Keep 6.0.0 (Windows x64) - history-protected custom build
==================================================================

Based on the official BeeBEEP 6.0.0 source (mastroddi/beebeep, tag v6.0.0).
This custom build removes all in-app history deletion options and refuses
history deletion at the backend and console as well.

Source repository: https://github.com/dcorreia72/beebeep-keep

What is disabled
----------------
- Auto-delete messages: locked to Forever (no UI setting, no retention sweep)
- Delete for me / Delete for everyone: removed from menus and backend
- Delete conversation: removed from contact, group and BEEP menus
- Deleting messages from the failed-delivery dialog: removed
- Deleting kept history copies / imported 5.x archives: removed
- Deleting chat data when blocking a contact: removed
- Editing sent messages: disabled (messageEditWindowSecs=0)
- Console commands delete_message, clear_chat, delete_archive return
  code "historyProtected"

Run
---
  beebeep.exe

The portable bundle carries Qt 6.12.1, OpenSSL and the Microsoft Visual C++
runtime beside beebeep.exe. It needs 64-bit Windows 10 (version 1809) or
newer, Windows 11.

Data and network
----------------
- When this folder is writable (usual for an extracted zip), BeeBEEP runs in
  portable mode and keeps its data in beebeep-data\ beside beebeep.exe, so
  this custom build has its own identity and history separate from an
  installed BeeBEEP. Pass --data-folder=<path> to choose another folder.
- It speaks the standard BeeBEEP 6 protocol and can use the BeeBEEP relay.
- No user-facing delete-history option remains. The backend guards are
  compiled into this binary; removing beebeep.rc does not re-enable deletion.
- If beside the executable there is no beebeep.rc, the bundled one is used; on
  a machine with %ProgramData%\BeeBEEP\beebeep.rc, check that file's policy too.
  The compiled guards still block deleting and editing history either way.

Calls and screen sharing plugins are not included in this build; chats, groups,
files, voice messages and Mini Apps are included.
