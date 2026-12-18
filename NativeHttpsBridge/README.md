# Native HTTPS bridge

The optional server-side package sends the existing Trials Discord requests directly to the CakePHP HTTPS endpoint. It uses libcurl for TLS and runs network requests off the game thread. The existing loopback relay remains the default.

## Build the native library

Install CMake, a C++11 compiler and the libcurl development package with HTTPS support. Build for the **same architecture and ABI as the dedicated server**. Check the actual server executable with `file` on Linux.

~~~sh
cmake -S NativeHttpsBridge -B build/native-https -DBUILD_UNREAL_BRIDGE=ON -DBUILD_TESTING=ON
cmake --build build/native-https --config Release
ctest --test-dir build/native-https -C Release --output-on-failure
~~~

For OldUnreal 3374 Linux x86-64, select the matching ABI explicitly.

~~~sh
cmake -S NativeHttpsBridge -B build/native-https-3374 \
  -DBUILD_UNREAL_BRIDGE=ON -DBT_UT_LINUX_3374=ON
cmake --build build/native-https-3374 --config Release
~~~

The Linux 3374 ABI uses 32-bit `wchar_t` and dispatches through the exported
`GNatives` table. Do not enable this option for Windows or 3369. The resulting
`BTNativeHttps.so` requires the system `libcurl.so.4` with HTTPS support.

For Windows, select the matching Visual Studio architecture and supply the matching engine Core import library with `-DUT2004_CORE_LIBRARY=path/to/Core.lib`. For a 32-bit server, configure with `-A Win32`. On Linux the module normally resolves Core symbols from the running engine. If the target requires explicit linking, pass `UT2004_CORE_LIBRARY` with the matching library. Ensure the libcurl runtime and its TLS dependencies are available to the server process.

The default build uses the narrow declarations in `src/UnrealBridgeAbi.h`, based on the UT2004 3369 Core headers. They assume a Unicode engine with 16-bit `TCHAR` and the target compiler's native member-pointer ABI. Verify them against the exact server build. The optional `BT_USE_FULL_CORE_HEADERS=ON` and `UT2004_CORE_INCLUDE_DIR` use a compatible Core header installation instead. `UT2004_COMPILE_DEFINITIONS` and `UT2004_COMPILE_OPTIONS` allow target-specific ABI flags. No engine C++ build is required.

The local Windows x64 3374 preview exposes an additional unused argument on `FFrame::Step`. For that build, configure the narrow header with `-DBT_UT_FRAME_STEP_EXTRA=ON` and use its matching Core import library. Leave this option off for the 3369 signature.

## Build and install the UnrealScript package

1. Build the normal ServerBTimes package with the new `BTHttpsBridge` class using the project's usual mod build.
2. In a separate UT2004 build directory, put `BTNativeHttps/Classes` from this folder alongside `System` and put the newly built `ServerBTimes.u` and its dependencies in `System`. Run the matching UnrealScript compiler from `System` with `-ini` pointing to `NativeHttpsBridge/make.ini`. For example on Windows:

   ~~~powershell
   .\UCC.exe editor.MakeCommandlet -SILENTBUILD -AUTO -NOBIND -NOCONFORM "-ini=C:\path\to\NativeHttpsBridge\make.ini"
   ~~~

   The build directory must not contain source for ServerBTimes unless you intend to rebuild it. The package source must be in `../BTNativeHttps/Classes`. `-NOBIND` permits compiling the script before the native library is installed.
3. Install `BTNativeHttps.u` and `BTNativeHttps.so` on Linux, or `BTNativeHttps.dll` on Windows, into the server's `System` directory alongside `ServerBTimes.u`. Keep the library's exact package name and case. This is a server-only package. Do not put it in `ServerPackages`.
4. Verify the library loads on the target server. On Linux, inspect dependencies with `ldd` and exports with `nm -D`. The library must export the three `intUBTNativeHttpsRequestexec*` variables. The Linux 3374 build resolves `GNatives` and `FArray::Realloc` from the running Core library. A missing dependency or mismatched ABI can prevent the package from loading or crash the server.

## Enable

In `System/MutBestTimes.ini` set the following under `[ServerBTimes.BTDiscordAuth]`.

~~~ini
bEnabled=True
bUseNativeHttps=True
bNotifyRecords=True
Host=https://eliotvu.com/trials/discord/game
ApiKey=YOUR_64_HEX_CHARACTER_GAME_KEY
~~~

The key must match `TRIALS_DISCORD_GAME_KEY` on the web host. Keep it private. The URL must use HTTPS and end in `/trials/discord/game` without a trailing slash. The bridge verifies the certificate and hostname, refuses redirects and does not use proxies. If the server's libcurl cannot locate its CA certificates, set `BT_HTTPS_CA_BUNDLE` to a trusted PEM bundle in the game server's environment.

Restart the server, link an account from the Competitor Dossier, confirm in Discord, and verify the link and a record notification. To return to the relay, set `bUseNativeHttps=False` and restore the loopback `Host`.

## Tests and verification

`ctest` runs offline validation and cancellation tests. For a local TLS integration test, run `python NativeHttpsBridge/tests/local_tls_test.py path/to/https_client_tests` with OpenSSL on PATH. This checks trusted certificates, rejection of untrusted certificates and hostname mismatches, authorization, and redirect handling.

The native ABI and package loading still require a smoke test inside each target UT2004 server build. Test on a staging server first.
