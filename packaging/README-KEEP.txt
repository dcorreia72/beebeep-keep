BeeBEEP Keep 6.0.0 (Linux x86_64) - history-protected custom build
===================================================================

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

Files
-----
- beebeep             the desktop client (bundled Qt 6.12.1 runtime in lib/, plugins/, qml/)
- beebeep.rc          administrator policy bundled beside the executable
- themes/             BeeBEEP themes
- LICENSE             GPL-3.0

Run
---
  ./beebeep

The bundle requires a modern Linux desktop (Ubuntu 24.04 or newer or an
equivalent distribution) with OpenGL/EGL, X11 or Wayland, D-Bus and OpenSSL 3.

Data and network
----------------
- When this folder is writable (usual for an unpacked tarball), BeeBEEP runs
  in portable mode and keeps its data in beebeep-data/ beside the executable,
  so this custom build has its own identity and history separate from an
  installed BeeBEEP. Pass --data-folder=<path> to choose another folder.
- It speaks the standard BeeBEEP 6 protocol and can use the BeeBEEP relay.
- No user-facing delete-history option remains. The backend guards are
  compiled into this binary; removing beebeep.rc does not re-enable deletion.
- If /etc/beebeep/beebeep.rc exists on the machine, BeeBEEP reads it instead
  of the bundled beebeep.rc for policy, but the compiled guards still block
  deleting and editing history.

Calls and screen sharing plugins are not included in this build; chats, groups,
files, voice messages and Mini Apps are included.
