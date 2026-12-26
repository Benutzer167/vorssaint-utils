# Screenshot stack for Vorssaint 3.4.7

## Full app

```sh
./build.sh --island-fork
"build/stage.noindex/Vorssaint (Fork).app/Contents/MacOS/VorssaintDeveloper" --stack-check
```

This stages the full app with Vorssaint’s developer identity (`com.vorssaint.utils.dev`). It shares preferences with other developer builds. The official app has a separate profile. The build script does not copy preferences. Quit the official app and Island Capture before opening the fork to avoid competing islands and shortcuts. The ad-hoc signature may require separate macOS permissions, including screen recording.

With the Dynamic Island and screenshot previews enabled and no default automatic action, ordinary screenshots go into the temporary stack. Open **Captures** from the Island to revisit it. The history button opens the original capture history for this profile. The full editor receives a flattened copy. The stack uses the configured screenshot folder. If all twelve slots are occupied, the regular preview flow handles the next capture.

The empty stack is one row. A single image has no duplicate thumbnail. The filmstrip appears with the second image. Select the hand to drag or click the image to zoom. Space toggles zoom independently of the current tool. P, B and R switch between pen, blur and opaque redaction. Press Escape to return to the hand. The drag grip stays available while editing. Hover a tool to see its action and shortcut. The agent wings reserve space when there is data to show.

Right-click the menu bar icon and choose **Zurück zu Vorssaint** to quit the fork and reopen the official copy in /Applications. Save any wanted images first. Regular Quit only exits the fork.

## Standalone lab

This experimental macOS build of the Vorssaint 3.4.7 fork combines an editable preview with a filmstrip in Vorssaint’s native Dynamic Island. It has a dedicated app delegate and bundle ID, local.islandcapture.dev. It runs only the capture experiment. The ordinary upstream build path is unchanged.

### Build and run

On Apple Silicon with Xcode Command Line Tools, run these from the repository root.

```sh
./build.sh --island-lab
"build/lab.noindex/Island Capture.app/Contents/MacOS/IslandCapture" --stack-check
open "build/lab.noindex/Island Capture.app"
```

This creates an ad-hoc signed test app with no Finder extension, service installer or updater. It leaves the original installation alone. A rebuild may require granting screen recording access again. When Vorssaint is running, only the original Island is visible at rest. The test preview appears below it on demand. Use the menu bar stack icon to open it and × to close it. The lab follows launches and exits of the official app.

### Try it

Use the stack icon in the menu bar. Choose **Beispielbilder hinzufügen** to try sample images without screen recording access. Choose **Aufnehmen** or use ⌃⌥⌘4 if available. Grant screen recording access to Island Capture when macOS asks for it. No permission is needed to work on the built-in samples.

- Select a thumbnail. Click the preview or press Space to change the preview size.
- P draws a fresh stroke, B blurs an area, R covers it with an opaque fill, V switches back to drag mode. Use ⌘Z to undo.
- Drag from the preview in drag mode, or from the filmstrip or **Ziehen** in any mode. Dragging exports the current composite as PNG.
- Use **Auswählen**, ⌘-click, ⇧-click or ⌘A to select several images. Dragging one selected thumbnail exports the selection in filmstrip order.
- ⌘S saves the selection to Desktop/Screenshots. Explicit window captures can use a subfolder named for their owner. Area captures stay in the base folder. The ellipsis menu lets you choose a different folder.
- Esc leaves the drawing tool, returns from the enlarged view, clears multiple selection or closes the Island. Keyboard commands need focus in the Island.

## Storage

The stack holds up to twelve items in memory. Removing an item or quitting discards its unsaved state. Source images remain in memory for undo while held. Exported files contain flattened marks. Use the opaque tool for sensitive details. Dragging creates temporary PNG copies in private directories so receivers can finish reading. A running process schedules cleanup after an hour. A quit may leave temporary files for macOS to clean up. Copies made by receiving apps and explicitly saved files are independent.

The self-check uses synthetic images, a temporary PNG and a private pasteboard. It does not grant recording permission or exercise a real drop destination.
