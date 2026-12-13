# Install and update Pixel Art Studio on Windows

## Start the studio

1. Locate **Pixel Art Studio 1.9.0 - Portable.zip** on the Windows Desktop. You can also copy the ZIP to another Windows x64 computer.
2. In File Explorer, right-click the ZIP, choose **Extract All**, and choose a folder you can write to.
3. For a clean start, double-click **Launch isolated testing.cmd** in the extracted folder. Keep the entire folder together. The regular **Pixel Art Studio.exe** opens your usual artwork profile.
4. Choose **Help me use this screen** at the top, or select **Explore the Academy** on Welcome to practice. Start with a blank drawing and save it in a folder where you keep your artwork.

The Windows x64 build uses the Compatibility renderer and requires a working OpenGL 3.3 graphics driver. You can use the drawing and manual posing tools without Godot, an account, an API key, or an AI model. The optional **Pose recognition** folder enables local reference detection in Anatomy & Pose Studio. Keep it alongside the executable to use that feature. **Create Artwork → Offline AI** checks this computer and offers separate image generation downloads.

The EXE is unsigned. Windows may show an unknown-publisher warning, especially after a download. Keep the warning in place if you cannot verify the supplier. If a checksum was provided with the release, you can verify it with PowerShell using `Get-FileHash -Algorithm SHA256 -LiteralPath '<path to the ZIP>'`.

## Test without changing your usual work

The testing launcher uses %LOCALAPPDATA%\Pixel Art Studio Testing\1.9.0 on this computer. The first launch starts empty. Use the same launcher again to reopen your test work, including your library, preferences, recovery, Academy progress and History. Check **File → Artwork and app folders** for **Isolated testing**. Use **Open folder in Explorer** to put copies of pictures or projects in its Artwork folder. The testing browser stays inside the test folder. Your original files can stay where they are.

For ordinary drawing you need no model, payment or sign-in. To reuse a downloaded model, copy the model file from the usual profile's offline-ai\models folder into the test Artwork folder. In **Create Artwork → Offline AI**, select the matching model, choose **Install from a file**, and pick the copy. You can do the same with an existing matching runtime ZIP. The studio verifies each package. Allow space for the temporary copy and the test installation. Keep personal settings and History out of the test folder.

Choose **File → Close Pixel Art Studio**, the Windows close button or Alt+F4. Finish any open dialog first. You can save, discard changes or cancel closing. Keep waiting for a submitted online job if you need its result. Stopping the wait may still cost money. If History could not save a result, save your own copy before giving it up.

## Follow an artwork request

A status bar stays under the studio tabs, even when you go back to drawing. Check the current stage, elapsed time and the latest step count. The percentage applies to the current stage. A moving bar means the studio is waiting for a measurable update. Use **Details** for the full message or **Show** to return to Create Artwork.

Use **Cancel** to stop generation on this computer. The bar confirms when it stops. Online, **Stop waiting** explains the possible charge before you confirm. A remote job may still finish. Review your provider usage before sending another request.

## Save and find artwork

First save and **Save As** open the same thumbnail browser as **Open saved work**. Enter the name and check the folder shown below it. **Keep both** creates a numbered copy. **Replace existing** removes the earlier contents. Once a file has a name, **Save** updates it in place. Use **File → Open saved work → Places & projects → Recent artwork** to find it again.

In 1.8.1 the Anatomy & Pose Studio File menu could update the original when you chose Save As. Use the new executable for separate copies. Keep any earlier backups you may need.

## Prepare a character

Open a picture, choose **Make this character movable** and then **Guide me through preparation**. Confirm its direction, check the dots and inspect the gold selections. In **Repair**, bend a joint and choose the still layer under it. Try a sample, compare it with the original and save a new movable drawing. **Build parts** lets you draw or import missing pieces.

Optional image models work separately from joint recognition. In **Create Artwork → Offline AI**, check the computer, review the license and install the model and its processing files. Choose the model before opening a character repair. An offline edit redraws the picture. Only the pixels you marked return for review. Check alignment and colors before keeping them.

## Update without moving your artwork

1. Save open drawings. In **Artwork Library**, use **Back up library** if you want a separate copy of the registered files and their organization.
2. Close the studio. Extract the new ZIP into a new folder. Keep the previous folder until you have verified your work opens.
3. When ready to use the personal profile, start the new EXE and review recent artwork or the Artwork Library. Open a saved drawing before removing the older program folder.

The program folder contains the executable, its data file, and notices. The default studio data is under `%APPDATA%\Godot\app_userdata\Pixel Art Studio` on this Windows account. Keep that folder, any custom library or model folders, and the folders where you saved your artwork. Replacing the program folder preserves these locations, their preferences, and their recovery copies.

Use **File → Artwork and app folders** to see your Artwork folder, the open project's saved folder, and where the app keeps its preferences and Creation History. **Open folder in Explorer** goes directly to each location. The ordinary source launcher uses the same profile as the portable app. To test separately, use **Launch Pixel Art Studio Test Profile.cmd** or launch with `-- --artwork-home "D:\path\to\test-data" --testing-profile`.

## Move to another computer

Use **Artwork Library → Portable project** for editable work and the selected project structure. Use **Back up library** for the contents listed in your backup preview. Keep your exported PNGs and any unregistered artwork separately. Copy color settings saved inside editable work and project palettes using the project or backup. Set up the model and any online settings separately on the destination computer. Standard artwork packages exclude locally installed AI models, application credentials, machine-specific preferences, and automatic recovery files.

## Build from source

Keep the developer launcher in the repository for source work. Install the Godot 4.5.2 stable Windows x64 release template and fetch the official engine license and notices. Run `python -B tools/build_pose_runtime.py build/anatomy "build/anatomy/Pose recognition"` to prepare the pinned local pose reader. Run `tools/build_windows.ps1` with `-PoseRuntime "build/anatomy/Pose recognition"`. Point `-Godot` to the console executable and `-NoticesDirectory` to the folder containing the Godot license and notices. The script prints the ZIP location and SHA-256. [Godot release templates](https://godotengine.org/download/archive/4.5.2-stable/) · [Godot MIT license](https://github.com/godotengine/godot/blob/4.5.2-stable/LICENSE.txt) · [Godot engine notices](https://github.com/godotengine/godot/blob/4.5.2-stable/COPYRIGHT.txt)
