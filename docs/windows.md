# Crackshot for Windows

Once the Windows release has published, download [the current standalone EXE](https://github.com/Unborne-Fetus/Crackshot/releases/latest/download/Crackshot-Windows-x64.exe) from the [official release page](https://github.com/Unborne-Fetus/Crackshot/releases/latest). Choose the ZIP on that page if you prefer an archive. This portable x64 build contains the game resources in the EXE and does not need an installer or a separate PCK.

**To update:** starting with v0.18.0, pause and choose **Check for Updates**, **Download in Game**, then **Apply & Restart**. The game downloads the official release in the app, checks its executable size and SHA-256, and keeps the previous executable beside the active copy as a `.previous-…exe` backup. Put the EXE in a folder your Windows account can write to. v0.17.0 and earlier need one last manual replacement to get this updater. Saves stay separate in Godot's per-user app data.

This build is unsigned, so Windows may show a reputation warning. Do not run it if it came from a different source or its SHA-256 differs from the release's SHA256SUMS-windows.txt. In PowerShell:

    Get-FileHash -Algorithm SHA256 .\Crackshot-Windows-x64.exe

## Build locally

Install the matching Godot 4.7.2 export templates, then run:

    mkdir -p build/windows
    godot --headless --path . --import
    godot --headless --path . --export-release "Windows Desktop" build/windows/Crackshot-Windows-x64.exe
    python tools/package_windows.py --exe build/windows/Crackshot-Windows-x64.exe --output build/windows-release

The Windows workflow starts the exported executable on an x64 Windows runner in headless mode before creating release assets. A successful build on main publishes that project's config/version once. Increase the version in project.godot to publish an update. Existing release assets are not overwritten.
