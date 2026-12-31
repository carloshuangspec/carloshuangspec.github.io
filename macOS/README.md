# Framepick for Mac

[Download](https://github.com/carloshuangspec/carloshuangspec.github.io/releases/latest) · [Watch the demo](https://carloshuangspec.github.io/Framepick-demo.mp4) · [Web edition](https://carloshuangspec.github.io/#burst)

A native Swift and AppKit photo picker for macOS 13 and newer. Drop up to 100 photos or one folder. Folder import reads the top level in filename order. ImageIO support depends on macOS. Fresh sets start with one suggested pick. Reimport the same set to resume your selection.

| Control | Action |
| --- | --- |
| ⌘O / ⌘0 | Import files or a folder / load the AI-generated samples |
| ← → / ↑ ↓ | Switch frames / move between rows |
| C | Lock the current photo on the left. Compare candidates on the right. Click an image to enlarge the same region in both. |
| Return / Esc | Inspect (up to 3000 px) or toggle 2× in compare / return to grid or leave search |
| P / Picks | Toggle the active photo (right side in compare) / filter to picks |
| Space | Mark a pick by default. Choose **Framepick → Use Space to preview, P to pick** for Finder-style shortcuts. |
| Find similar | Reorder by visual distance from the active frame |
| ⌘E | Choose an export folder |

**Offline by design.** No network client, accounts, API keys or analytics in the Mac app. The optional API review and other creative tools live in the web edition. Exports are new folders containing five-star XMP sidecars and a picks.json manifest with filenames, scores and ratings. Optional copies retain metadata including any location tags. Rating import depends on your editor and file format. The app does not modify source files or a Lightroom catalog.

**Resume locally.** The app stores selected and focused file identifiers in `~/Library/Application Support/Framepick/Selections-v1/`. Identifiers use SHA-256 of path, size and modification time. The progress files contain no plain-text paths, filenames or previews. These identifiers are hashes, not encryption. Order may change, but adding, renaming, moving or modifying files can start a new set. Reimport the photos yourself to resume. Samples do not save progress.

**What the score measures.** [Frames.swift](Frames.swift) uses a 192 × 192 luminance sample. Detail is a capped Laplacian response, weighted 70%. Brightness and clipping supply the remaining 30%. Texture, noise or a busy background can win over subject focus. Similarity uses mean absolute differences on a 12 × 12 luminance grid. No face recognition, image registration or automatic deletion.

## Build and check

On macOS with Xcode command-line tools, from the repository root:

```sh
bash macOS/build.sh dist
bash macOS/record.sh "$(mktemp -d)"
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

The second command runs the production view offscreen, imports generated sample files, exercises inspection, sorting, selection and export, and saves UI snapshots. The scripted demo uses those states with editorial pointer cues and captions. System file pickers are omitted. The test-only recorder is excluded from the shipping binary.

The DMG and ZIP contain the same universal app. Ad hoc signatures only, **no Apple notarization**. Gatekeeper may block first launch. For releases, bump the two version fields in Info.plist, update Release.md and push a matching vMAJOR.MINOR.PATCH tag. GitHub Actions runs the offscreen checks and packages both architectures before publishing. The release job never overwrites an existing release.
