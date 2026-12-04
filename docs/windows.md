# Crackshot for Windows

Once the Windows release has published, download [the current standalone EXE](https://github.com/Unborne-Fetus/Crackshot/releases/latest/download/Crackshot-Windows-x64.exe) from the [official release page](https://github.com/Unborne-Fetus/Crackshot/releases/latest). Choose the ZIP on that page if you prefer an archive. This portable x64 build contains the game resources in the EXE and does not need an installer or a separate PCK.

**Automatic updates (v0.32.0 and later):** Crackshot checks for official releases and downloads and verifies them in the background while you play. It can skip any number of missed releases in one install. Recent builds can use a direct changes-only download when available; otherwise it downloads the current complete EXE. If another release comes out before you restart, the game can stage it while retaining the earlier verified download until the replacement is verified. It never forces a restart. When an update is ready, save your progress and restart when you're ready. The running version remains active until it closes. The updater checks the executable's size and SHA-256 and keeps a previous executable as a `.previous-…exe` backup. Keep the EXE in a folder your Windows account can write to.

**One-time upgrade from an older build:** For v0.18.0–v0.31.0, open **Check for Updates**, then choose **Download in Game** and **Apply & Restart**. For v0.17.0 and earlier, replace the EXE manually. Updates leave saves in Godot's per-user app data.

**Continuous Playtest (v0.64.0 and later):** In **Playtest Report → Continuous Playtest**, select **Keep Auto Report on after restart**, enter your inbox and pairing token, and press **Start**. This explicit choice saves the pairing protected for your Windows account and resumes game-only reporting after restart. Older versions kept the key in memory, so they cannot migrate it: enter it once on the new build. Press **Stop** to stop recording and clear the saved pairing. Reports already queued are not deleted or reassigned.

This build is unsigned, so Windows may show a reputation warning. Do not run it if it came from a different source or its SHA-256 differs from the release's SHA256SUMS-windows.txt. In PowerShell:

    Get-FileHash -Algorithm SHA256 .\Crackshot-Windows-x64.exe

## Build locally

Install the matching Godot 4.7.2 export templates, then run:

    mkdir -p build/windows
    godot --headless --path . --import
    godot --headless --path . --export-release "Windows Desktop" build/windows/Crackshot-Windows-x64.exe
    python tools/package_windows.py --exe build/windows/Crackshot-Windows-x64.exe --output build/windows-release

The Windows workflow starts the exported executable on an x64 Windows runner in headless mode before creating release assets. A successful build on main publishes that project's config/version once. Increase the version in project.godot to publish an update. Existing release assets are not overwritten.
