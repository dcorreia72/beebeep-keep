# BeeBEEP Keep

A **history-protected fork of [BeeBEEP 6](https://github.com/mastroddi/beebeep)** (upstream tag `v6.0.0`, GPL-3.0-only) for Linux x86_64 desktops.

BeeBEEP is peer-to-peer: every device stores its own chat history, and the standard client lets each user delete it. This fork patches the desktop client so chat history cannot be deleted from the app.

- **Fork of:** [`mastroddi/beebeep`](https://github.com/mastroddi/beebeep) — `main` is upstream `v6.0.0` (`a50534c`) plus the history-protected changes.
- **Upstream README:** preserved as [`README-UPSTREAM.md`](README-UPSTREAM.md).
- **Upstream remote:** `git remote add upstream https://github.com/mastroddi/beebeep.git` to sync later.

## What is disabled

**Removed from the user interface**

- “Delete for me” and “Delete for everyone” from the message action menu
- “Delete conversation” from contact, group and BEEP chat menus
- Delete action in the failed-delivery dialog
- “Auto-delete messages” settings rows on Settings > Data, contact details and group details
- Delete buttons for kept history copies (Settings > Data > Archive) and imported BeeBEEP 5.x archives
- “Also delete messages, photos and profile details” when blocking a contact

**Enforced in the backend and console**

- `Core::deleteMessageForMe()` — no-op
- `Core::deleteChatMessageForEveryone()` — no-op
- `Core::clearChat()` — refused
- `Core::editChatMessage()` — refused (sent messages are immutable)
- `Core::emptyKeptDataOf()` — no-op (blocking never deletes chat data)
- `Core::deleteSetAside()` — no-op (kept history copies cannot be deleted)
- `MessageRetention::dueBeforeMsecs()` — never due (auto-delete sweep disabled)
- `Core::setKeepMessagesPolicy()` — always locks `KeepMessages` to `Forever`
- Console commands `delete_message`, `clear_chat`, `delete_archive` return error code `historyProtected`
- `ChatArchiveListModel::remove()` / `AppController::deleteArchiveEntry()` / `AppController::clearChat()` — no-ops

**Bundled administrator policy** (`beebeep.rc`, placed beside the executable):

```ini
[Policy]
Version=1

[Chat]
KeepMessages=Forever

[Messages]
messageEditWindowSecs=0
messageDeleteWindowSecs=0
```

## Repository layout

| Path | Purpose |
|---|---|
| `src/` | BeeBEEP 6.0.0 source with the history-protected changes applied |
| `beebeep.rc` | Administrator policy bundled beside the executable |
| `packaging/README-KEEP.txt` | User-facing README placed in the Linux bundle |
| `packaging/README-KEEP-WINDOWS.txt` | User-facing README placed in the Windows bundle |
| `scripts/build-keep-linux.sh` | Reproducible Linux x86_64 build (Docker + Qt 6.12.1 via aqtinstall) |
| `scripts/keep/Dockerfile.linux-build` | Ubuntu 24.04 build environment |
| `scripts/keep/build-inside.sh` | CMake configure/build/install run inside the container |
| `scripts/build-keep-windows.ps1` | Windows x64 portable build (MSVC 2022 + Qt 6.12.1) |
| `.github/workflows/windows-keep.yml` | GitHub Actions workflow that runs the Windows build |

## Building on Linux

Requirements: Docker, `git`, `python3` with `venv`, `tar`, `sha256sum`, and enough disk space (about 4–5 GB during the build).

```bash
scripts/build-keep-linux.sh
```

The script:

1. Installs Qt 6.12.1 (`linux_gcc_64` + `qtconnectivity`, `qtmultimedia`, `qthttpserver`, `qtwebsockets`, `qtimageformats`) into `.build-keep/qt` using `aqtinstall`.
2. Builds the `beebeep` target from this checkout inside an Ubuntu 24.04 container with call and screen-share plugins turned off.
3. Assembles the portable bundle under `dist-keep/beebeep-keep-6.0.0-linux-x86_64/` and creates `dist-keep/beebeep-keep-6.0.0-linux-x86_64.tar.gz` with a SHA-256 checksum.

The resulting bundle is a relocatable folder containing the `beebeep` executable, its Qt 6.12.1 runtime (`lib/`, `plugins/`, `qml/`), `themes/`, `beebeep.rc`, `LICENSE` and `README-KEEP.txt`.

### Running

```bash
tar -xzf beebeep-keep-6.0.0-linux-x86_64.tar.gz
cd beebeep-keep-6.0.0-linux-x86_64
./beebeep
```

The bundle targets Ubuntu 24.04+ or an equivalent modern Linux desktop (glibc 2.39, OpenGL/EGL, X11 or Wayland, D-Bus, OpenSSL 3). Because the bundle folder is writable, BeeBEEP runs in portable mode and stores its data in `beebeep-data/` beside the executable; pass `--data-folder=<path>` to use another folder.

### BeeBEEP relay

The build speaks the standard BeeBEEP 6 protocol, so it works with other BeeBEEP 6 clients and with `beebeep-relay`. The relay only routes end-to-end encrypted messages between peers that cannot reach each other directly; it does not store chat history and does not enforce client-side retention policy.

## Building on Windows

The history-protected source changes are cross-platform. `scripts/build-keep-windows.ps1` builds a portable Windows x64 bundle with MSVC 2022.

On a Windows machine with Visual Studio 2022 (C++ x64 workload), Qt 6.12.1 `msvc2022_64` (modules `qtconnectivity`, `qtmultimedia`, `qthttpserver`, `qtwebsockets`, `qtimageformats`, `qtwebview`), OpenSSL 3 x64 and CMake/Ninja:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-keep-windows.ps1 `
  -QtDir C:\Qt\6.12.1\msvc2022_64 `
  -OpenSslDir "C:\Program Files\OpenSSL-Win64"
```

`-QtDir` defaults to `$env:BEEBEEP_QT_DIR` (or `$env:QT_ROOT_DIR`), `-OpenSslDir` is auto-detected from `$env:OPENSSL_ROOT_DIR`, `C:\Program Files\OpenSSL-Win64`, `C:\Program Files\OpenSSL` and `openssl.exe` on `PATH`. The script:

1. Configures and builds the `beebeep` target in Release with call/screen-share plugins disabled.
2. Installs the app component into `dist-keep/stage-portable` using Qt's `windeployqt` deployment.
3. Adds the OpenSSL DLLs, Microsoft C++ runtime DLLs, `beebeep.rc`, `LICENSE` and `README-KEEP.txt`.
4. Runs `beebeep.exe --version` from the stage with a clean `PATH` as a smoke test.
5. Produces `dist-keep/beebeep-keep-6.0.0-windows-x64-portable.zip` (top folder `BeeBEEP-Keep`) and its `.sha256` file.

### GitHub Actions

`.github/workflows/windows-keep.yml` is an optional **manual-only** workflow that runs the same script on `windows-latest` (Qt 6.12.1 installed via a pinned `aqtinstall` commit and a Qt mirror) and uploads the portable zip as artifact `beebeep-keep-windows-x64-portable`. It never runs on push, so it consumes GitHub Actions minutes only when triggered by hand with **Run workflow**; building locally with `scripts/build-keep-windows.ps1` needs no CI minutes.

macOS is not built by this fork.
## Verification

The Linux build was started headless (`QT_QPA_PLATFORM=offscreen`) and checked through the local console:

- The QML/UI loaded without QML errors.
- `get_keep_messages` returned `rule: Forever`, `administratorRule: Forever`.
- `delete_message` (both modes), `clear_chat` and `delete_archive` returned `code: historyProtected`.
- `set_keep_messages` returned `keepMessagesLocked`.
- The bundled `beebeep.rc` was read from beside the executable and its `[Chat]` and `[Messages]` keys were applied.

## Notes and limitations

- Calls and screen-sharing plugins are not included; chats, groups, files, voice messages and Mini Apps are included.
- The guards live inside the application. A user with full control of their machine can still replace the binary or delete its data folder/files directly.
- Upstream BeeBEEP is licensed under GPL-3.0-only; see `LICENSE`.
