# CallnFax for Windows

CallnFax for Windows is the CallnFax softphone. It is a modified version of
[Linphone Desktop](https://gitlab.linphone.org/BC/public/linphone-desktop) by Belledonne Communications.

| | |
|---|---|
| CallnFax version | 1.0.1 (git tag `v1.0.1`) |
| Based on | Linphone Desktop 6.2.5 (git tag `6.2.5`), Linphone SDK 5.5.42 |
| Licence | GNU General Public License v3, see [LICENSE.txt](LICENSE.txt) |
| Source code | <https://github.com/CallnFax/WindowsSoftphoneGPL> |
| Contact | <https://callnfax.com/contact-us/> |

Linphone is copyright Belledonne Communications. CallnFax's changes are copyright 2026 CallnFax and are
released under the same licence. The original licence and copyright notices are kept. CallnFax is not
affiliated with or endorsed by Belledonne Communications.

## Where to get the source of version 1.0.1

- **Git:** tag `v1.0.1` of the repository above. The Linphone SDK and the other libraries are git submodules.
- **One file:** `CallnFax-1.0.1-source.tar.gz` on the
  [v1.0.1 release page](https://github.com/CallnFax/WindowsSoftphoneGPL/releases/tag/v1.0.1). It holds the
  app and every submodule at the exact commit used, without git history. Left out are 2,107 files that the
  libraries themselves exclude from source archives: barcode test images, git settings, old draft documents
  and one Opus maintenance script. None of them is needed for the build.
- **Downloaded parts:** these are the same as in 1.0.0. `CallnFax-1.0.0-third-party-downloads.tar.gz` on the
  [v1.0.0 release page](https://github.com/CallnFax/WindowsSoftphoneGPL/releases/tag/v1.0.0) holds our own copies
  of the six parts that the build downloads, see "Downloaded during the build" below.

To see every change made to Linphone, compare the two tags: `git diff 6.2.5 v1.0.1`.

## New in version 1.0.1

- Fixed: the app could close while it was downloading a file (Linphone's own fix).
- Fixed: with some graphics cards, the window went black after it was maximized.
- Fixed: "Run CallnFax" at the end of the installation started the app as administrator.
- Safer files and links: see "Security and calls" below. Attachments work when our server has set a file server.
- Names and messages from other people are always shown as plain text, also in Windows notifications.
- Chats with phone numbers are incoming SMS only.
- "Update with a setup link" in the account settings. It asks first and is refused during a call.
- The app no longer sends the name of the computer to the server.
- The installer no longer contains debug files, so it is about half the size.

Changes from 1.0.0: `git diff v1.0.0 v1.0.1`.

## What CallnFax changed

**Name and look**
- App name, icons, colours, splash screen, welcome slides, installer banner and texts (English, French, German, Spanish).
- Its own program folder, settings folder and uninstall entry, so it installs side by side with Linphone.
- The About and Help pages credit Linphone and link to this source code.

**Accounts and setup**
- A CallnFax account sign-in comes first, checked against callnfax.com and re-checked every 7 days. The app
  password is kept only in Windows Credential Manager.
- The phone account is set up with a setup link from CallnFax only. Manual sign-in and Linphone account creation are hidden.
- A setup link that fails is forgotten straight away.
- A signed-in app can apply a new setup link: "Update with a setup link" in the account settings.

**Security and calls**
- TLS and SRTP are built in and required. Their settings are hidden.
- Received files: only common file types open with a click. All received files are marked as "from the internet".
- Sending: the same file types, up to 25 MB, and only if our server has set a file server.
- Links: only web, email and phone links open.
- Includes Linphone's own fix for a crash while downloading files (commit `b516e15b81`, without its SDK update).
- One phone account per app. Audio codecs: Opus, PCMU and PCMA.
- Chats with phone numbers are incoming SMS only: always plain, with a notice instead of the message box.

**Linphone online services**
- Update checks, log upload, crash upload and other linphone.org addresses are removed or point to CallnFax.
- No third-party STUN server.
- bzip2 is included instead of being downloaded.

**Hidden for now**
- Meetings, and the network and codec settings.
- Chat attachments and voice messages, if no file server is set.

**Windows package**
- CallnFax version number and file details. Link handlers (`sip:`, `tel:` and similar) are off.

The Linphone SDK and the other submodules are used unmodified.

## How to rebuild

You need 64-bit Windows 10 or 11 and about 30 GB of free space. The scripts expect the source in
`C:\src\callnfax-desktop` and Qt in `C:\Qt`.

1. Get the source:
   ```powershell
   git -c core.longpaths=true clone --branch v1.0.1 --recurse-submodules https://github.com/CallnFax/WindowsSoftphoneGPL.git C:\src\callnfax-desktop
   ```
2. Install the build tools (Visual Studio 2022 with C++, CMake 3.31, MSYS2, Qt 6.10.3). Read the script first; it installs software:
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Install-Toolchain.ps1
   ```
3. Configure:
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Build-Upstream.ps1 -Stage configure
   ```
4. Build the app and the installer:
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\src\callnfax-desktop\build-tools\Build-Upstream.ps1 -Stage build
   ```

The installer is written to `build-desktop\OUTPUT\Packages\`.

Always give `-Stage configure` or `-Stage build`. Without it, the script starts over from plain Linphone 6.2.5.

**Starting from the source archive instead of git:** unpack `CallnFax-1.0.1-source.tar.gz` and rename the folder
to `C:\src\callnfax-desktop`. Do step 2. The Linphone SDK and Crashpad build tools expect git folders, so then
run this once, in the same PowerShell window you use for steps 3 and 4:

```powershell
cd C:\src\callnfax-desktop
git init -q
git -c user.name=build -c user.email=build@localhost commit -q --allow-empty -m "Linphone SDK 5.5.42"
git -c user.name=build -c user.email=build@localhost tag -a 5.5.42 -m "Linphone SDK 5.5.42"
git -C external/google/crashpad init -q
git -C external/google/crashpad -c user.name=build -c user.email=build@localhost commit -q --allow-empty -m "Crashpad"
$env:DEPOT_TOOLS_UPDATE = '0'
cmd /c external\google\chromium-depot-tools\cipd_bin_setup.bat
cmd /c external\google\chromium-depot-tools\bootstrap\win_tools.bat
```

**Signing:** the official installer is signed with SimplySign; requires the certificate holder. An unsigned build works the same way.

## Open-source parts

**Qt 6.10.3** is used under the GNU Lesser General Public License v3 (LGPLv3). The one exception is the module
Qt Network Authorization (`Qt6NetworkAuth.dll`), which Qt offers only under the GPLv3, the same licence as
CallnFax. CallnFax uses the unmodified Qt libraries as separate DLL files, which you may replace with your own
build of Qt.
- Source: <https://download.qt.io/official_releases/qt/6.10/6.10.3/single/qt-everywhere-src-6.10.3.tar.xz>
- If that address stops working: <https://download.qt.io/archive/qt/6.10/6.10.3/single/>, or ask CallnFax through the contact page above.
- Licence text: <https://www.gnu.org/licenses/lgpl-3.0.html>

**Linphone SDK 5.5.42** (liblinphone, mediastreamer2, belle-sip, oRTP, bzrtp, lime and others) is used under
the GPLv3. Its source, including the third-party libraries it builds (such as Opus, libsrtp, Mbed TLS, SQLite,
libxml2 and zlib), is in the submodule `external/linphone-sdk`. Each library keeps its own licence file there.

**bzip2 1.0.8** is used under its BSD-style licence. See
[Linphone/data/tools/windows/bzip2](Linphone/data/tools/windows/bzip2/README.txt).

**Crashpad** is included from the submodule `external/google/crashpad` (Apache License 2.0). CallnFax has no crash upload address.

**Downloaded during the build.** These parts are not in this repository or in the source archive. The build
fetches exactly these versions. Unmodified copies are in `CallnFax-1.0.0-third-party-downloads.tar.gz` on the
[v1.0.0 release page](https://github.com/CallnFax/WindowsSoftphoneGPL/releases/tag/v1.0.0); its `README.txt`
says where each part belongs.

| Part | Version | Source |
|---|---|---|
| mini_chromium (Crashpad) | `e5a8d550e530d504c792af8ec7dbcbd3d80544df` | <https://chromium.googlesource.com/chromium/mini_chromium> |
| zlib (Crashpad) | `fef58692c1d7bec94c4ed3d030a45a1832a9615d` | <https://chromium.googlesource.com/chromium/src/third_party/zlib> |
| linux-syscall-support (Crashpad) | `9719c1e1e676814c456b55f5f070eabad6709d31` | <https://chromium.googlesource.com/linux-syscall-support> |
| googletest (Crashpad tests) | `3983f67e32fb3e9294487b9d4f9586efa6e5d088` | <https://chromium.googlesource.com/external/github.com/google/googletest> |
| libFuzzer (Crashpad tests) | `fda403cf93ecb8792cb1d061564d89a6553ca020` | <https://chromium.googlesource.com/chromium/llvm-project/compiler-rt/lib/fuzzer> |
| RNNoise model data | `0a8755f8e2d8…` (full name in `external/linphone-sdk/external/rnnoise/model_version`) | <https://download.linphone.org/files/> |

The Crashpad build also downloads Google's own build tools (a compiler, `gn`, `ninja` and their settings). They
only do the building and are not part of CallnFax.
