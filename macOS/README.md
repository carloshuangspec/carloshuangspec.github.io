# Framepick for Mac

[Download](https://github.com/carloshuangspec/carloshuangspec.github.io/releases/latest) · [Watch the demo](https://carloshuangspec.github.io/Framepick-demo.mp4) · [Web edition](https://carloshuangspec.github.io/#burst)

[安装与首次打开 · 中文指南](INSTALL.zh-CN.md) · [Apple first-launch help](https://support.apple.com/en-us/102445)

After a shoot, start with possible misses. The right-hand frame is yours to judge. Compare it to a reference, mark the soft shots and file the rest with three keys. Swift and AppKit, macOS 13+. Ad hoc signed, not notarized.

### Review without deleting

- **X** confirms a soft shot. **U** clears the candidate. Both advance. **Z** undoes up to 100 recent decisions. The Good view includes unflagged frames, so check it for misses.
- **1, 2, 3** classify and advance. Rename all four destinations in Names. A category and a star rating are separate decisions. A confirmed reject cannot keep a rating.
- **Photos** requests read/write access when clicked. Scope to the latest 500, 5,000, all accessible non-hidden photos or a regular album. Local previews only. **Add to Albums…** (beta) shows additions first. Confirmed writes only append to albums. Moving a shot between categories does not remove earlier memberships. Existing album titles must be unique.
- Sync from disk explicitly imports marked files into Photos. When iCloud Photos is enabled Apple may upload them. The app stores PhotoKit identifiers for its own imports to avoid repeating them. Imports made elsewhere and moved or changed files may duplicate. Use Photos as the source for photos already there.
- **Option + 1–5** rates a photo. Option + 0 clears its rating. Lightroom Classic mode exports copies, an XMP sidecar per selected shot, Framepick.tsv and Framepick.lrplugin. Add the copies in place, load the plug-in and run Library → Plug-in Extras → Apply Framepick ratings. The experimental plug-in lists changed, existing and unmatched counts and asks before writing. A JPEG hidden behind RAW may be unmatched.
- Folder import is recursive. Same-folder, case-folded matching stems pair when exactly one RAW and one JPEG are present and available camera and time metadata agree. Without timestamps, matching stems can still pair. JPEG drives preview. Unrenderable recognized RAW files get a placeholder. Other unreadable files are counted.
- **[ and ]** navigate groups. The group rule uses folder, camera when available, and adjacent shutter times up to two seconds apart. Without timestamps it requires consecutive numbers and a similar luminance grid. Singles remain visible in All.
- Local analysis uses small previews with a detail and contrast heuristic. This can miss subject motion or mistake shallow depth of field for missed focus. It never deletes files. Existing sidecars are read into a new output folder and only the rating is updated. Check the result before importing.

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

**Offline by design.** No Framepick server, accounts, API keys or analytics. The optional API review and other creative tools live in the web edition. Exports are new folders containing rated XMP sidecars and a picks.json manifest with filenames, scores and ratings. Optional copies retain metadata including any location tags. Rating import depends on your editor and file format. The Mac app does not write to source photos. The optional plug-in applies ratings to matching catalog entries only after confirmation.

**Resume locally.** The app stores categories, ratings, selected and focused file identifiers in `~/Library/Application Support/Framepick/Selections-v1/`. Identifiers use SHA-256 of path, size and modification time. The progress files contain no plain-text paths, filenames or previews. These identifiers are hashes, not encryption. Album titles and import receipts are local preferences. Order may change, but adding, renaming, moving or modifying files can start a new set. Reimport the photos yourself to resume. Photo-library keys use hashed PhotoKit identifiers. Samples do not save progress.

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
