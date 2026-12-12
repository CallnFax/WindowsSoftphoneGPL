bzip2 1.0.8 for CallnFax for Windows
====================================

CallnFax bundles bzip2 so that it never has to download it. bzip2 is only used to
unpack an optional video codec downloaded from Cisco (ciscobinary.openh264.org).

Origin: MSYS2 package mingw-w64-x86_64-bzip2 1.0.8-4 (files bzip2.exe and
libbz2-1.dll from the mingw64\bin folder). They need only Windows' own KERNEL32.dll
and msvcrt.dll.
Source code: https://sourceware.org/bzip2/ and the MSYS2 package recipe at
https://github.com/msys2/MINGW-packages/tree/master/mingw-w64-bzip2
Licence: see LICENSE.txt (BSD-style bzip2 licence by Julian Seward).

They are installed next to callnfax.exe (see Linphone/CMakeLists.txt).
