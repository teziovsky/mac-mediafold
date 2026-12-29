# Mediafold

Native macOS app for organizing media. Pick a workflow on the home screen or in the sidebar, which also lists the steps of the open workflow (or its albums). Home shows whether Photos access and the archive drive are ready.

- **Export iCloud Photos** — review iCloud Photos albums and export them to a folder.
- **Organize Local Media** — convert legacy media, repair dates, and organize files into year folders.
- **Move to External Drive** — check organized media, then move it to an archive drive with verified dates and metadata.

**Requires** macOS 26 or later. The interface is in English and Polish. Free, [MIT licensed](LICENSE). It goes online only to look for a new version, and only if you let it.

[Build it yourself](apps/mac/README.md). The [website](https://mediafold.jakubsoboczynski.pl) has a demo; its source is in `apps/landing`.

## Install

Mediafold is not released yet. Until it is, [build it yourself](apps/mac/README.md).

<!-- From the first release on, instead of the line above:
1. Download the latest `Mediafold-*.zip` from [Releases](https://github.com/teziovsky/mac-mediafold/releases), unzip it and move the app to Applications,
   or use [Homebrew](https://brew.sh): `brew install --cask teziovsky/tap/mediafold`.
2. Open it and allow access to Photos, or continue without it.
-->

## Features

### Export iCloud Photos

- Browse non-empty albums (hide albums ending with a configurable suffix, default `_exported`)
- Lazy thumbnail **views** for large albums (PhotoKit loads item metadata per album; grid rows render on demand)
- **Organize** copies an album's files to a folder; each exported item then moves from its album to `<album><suffix>` and stays in your library
- **Link an album to a folder** and organizing it takes one click, with no folder to choose. The album list shows where each album goes. Choose the main folder that holds the folders of your albums, and the list suggests the one with the album's name (at any depth; letter case, diacritics, spaces, `_` and `-` don't matter). **Link All Matches** accepts every suggestion that has only one candidate. A link follows a folder you move, and an album you rename
- **Organize N Albums** exports every linked album, one after another
- **Exports run in the background**: browse other albums, add more of them or open another workflow. A ring in the toolbar of every screen shows the progress; click it to see each album, cancel one or all, or read what could not be exported. Cancel stops after the current item. One notification sums up the run if the app is not in front
- A folder that is gone, in the Trash or on a disconnected drive is marked, and never created again
- Optionally sort the export into year folders (Settings → Photos, off by default)
- Files are written byte-for-byte as stored in Photos (no re-encoding, no metadata rewrite); only Finder Created/Modified are set, from the file's own EXIF capture time
- Edited photos export their edited render by default; turn this off in Settings → Photos to export unmodified originals
- Live Photo motion (`.MOV`) and RAW alternates are saved next to the photo with the same base name (Settings → Photos)
- Quick Look preview for the selected item (Space or ⌘Y toggles it, or double-click)
- Videos show their duration

### Organize Local Media

Choose a folder to scan supported media recursively. Hidden entries, packages, and symbolic links are skipped. Nothing changes during scanning. The workflow separately previews media conversion, date repairs, and file organization, and only applies a step after explicit confirmation.

HEIC/HEIF images can be converted to JPEG at maximum quality. Videos in old containers (M4V, 3GP, MTS, …) that already use modern streams are rewrapped into MP4/MOV without re-encoding; videos with legacy codecs are re-encoded as H.264 + AAC in MP4 by default for widest compatibility. Videos macOS cannot read (e.g. MKV, WMV, FLV, WebM) are listed as unsupported instead of failing mid-conversion (their dates and year folder are still worked out from the Finder dates), and a file that already has its converted twin next to it is not converted again. Android HEVC video tagged `hev1`, which macOS can't decode, is rewrapped losslessly as `hvc1` (no re-encoding). Settings → Local Media can disable either conversion, select H.264 or HEVC, select MP4 or QuickTime MOV, and choose whether originals are kept. Converted files inherit the original filesystem dates. When originals are not kept, each copy first gets the same full check as *Replace Originals* below (it decodes completely and the file is complete), and only then does the original go to the Trash; nothing is deleted permanently. Keeping originals is enabled by default.

**Replacing kept originals.** Once you have checked the converted copies (possibly in a later session), the Convert step lists every kept original whose converted copy is still next to it under *Copies ready to replace originals*. Pairs are found only through the marker the conversion leaves on the original, never by guessing from names. *Replace N Originals…* (confirmed first) checks each ticked copy again (images: it decodes completely at the original's pixel size; videos: it plays to the end and its duration matches), moves the original to the Trash, and renames the copy to the original's name with the copy's extension, e.g. `Mia_32-converted.mp4` → `Mia_32.mp4`. Nothing is deleted permanently and the rename never overwrites a file: if the name is taken, the copy keeps its name and the pair is reported. The run shows progress and can be cancelled; afterwards the folder is rescanned and a summary lists anything that was not replaced, with the reason.

For date repair, the app compares Finder Created, Finder Modified, and available EXIF, TIFF, or video-container dates. EXIF dates are read together with their `OffsetTime*` fields, so photos taken in another time zone are not shifted. Placeholder timestamps from zeroed fields or reset clocks (1904, 1970 and 1980 epochs, the GPS epoch of 6 January 1980, midnight on 1 January 2000/2001) are ignored. Files whose dates do not all match the oldest valid date are listed with the current date, proposed date, and source. Repair synchronizes those dates to the oldest valid date found. Image metadata is rewritten without re-encoding (pixels stay identical) and existing offsets are kept. The original file is backed up during each repair so a failed metadata rewrite can be rolled back; the backup is removed once the repair succeeds, so a finished repair can't be undone.

For organization, a file outside any year folder uses that same oldest valid date; inside a year folder the year-folder rule below decides. Photos move to `CURRENT_PARENT/YYYY/`; videos move to `CURRENT_PARENT/YYYY/Videos/` (the video folder name is a setting). Only 4-digit names from 1900 to next year count as year folders. The motion part of a Live Photo (a `.MOV` with the same name as a HEIC/JPEG in the same folder) stays next to its still and keeps the still's final name. Files already in the computed destination are skipped. A file under an incorrect year moves to the correct sibling year; if that sibling lies outside the scanned folder, the file is reported instead. Existing destination names are preserved by numbering the incoming file, for example `photo (1).jpg`. Empty source folders are left in place. Scans also report backups and temporary files left by an interrupted repair. Supported extensions are editable in Settings → Local Media.

**Year folders are trusted.** Inside a year folder only an embedded EXIF capture date (Date Taken or Digitized) or a video-container date can move a file to another year. A TIFF Date/Time alone can't: editors rewrite it, so it counts like a Finder date there. If a file has no such date and only its Finder (or TIFF) dates disagree with the folder, it stays where it is and is listed in a collapsed row, *N files stay in their year folder*; nothing is changed for it. A New Year window, from 31 December 12:00 to 1 January 12:00 local time, accepts either adjacent year folder, so a New Year's Eve shoot is not moved. Otherwise a file dated 1 January between 00:00:01 and 05:59:59 local time goes to the previous year; exactly 00:00:00 is treated as a "year only" placeholder and stays in its own year. After a date repair the Organize preview is rebuilt from the repaired dates.

**Review lists are folder trees.** Files to convert, repair or organize are shown grouped by folder. Folders with a single child are merged into one row (`2023/Trips`), and each folder header can be collapsed. The folder checkbox has three states and selects or clears the files shown under the current filter. Long lists show the first 300 file rows until you choose *Show all*.

### Move to External Drive

Start it from the home screen, the sidebar or the summary of Organize Local Media, which uses the folder you just organized as the source for that session (it never runs on its own). Choose the two folders in Settings → External Drive: the source folder to move from and the folder on the drive to move to. Both are remembered as bookmarks; ⌘O picks another source folder for the current session only. Files keep their relative path, so `2024/IMG_0001.jpg` goes to the same place on the drive.

**The check.** Opening the workflow checks the source folder with the Organize Local Media scanner and sorts every file into a bucket: *ready to move*, *need organizing*, *already on the drive*, *not media* (left in place) and *problems*. A file is ready only if it sits in the right `YYYY` (or `YYYY/Videos`) folder, its dates are consistent (a file kept in its year folder because only its file-system dates disagree counts as organized), no conversion is pending and a usable date was found. A file with no year folder above it (for example when the chosen source is a year folder itself) needs organizing: choose a folder above the year folders. Files that need work can be opened in Organize Local Media. A Live Photo's still and motion part move together as one unit.

**The move.** Each file is copied to a hidden `.partial` file next to its destination, renamed to its final name without overwriting anything, then its extended attributes, dates and flags are restored. Before the original goes to the Trash the app verifies size, dates, flags, every extended attribute and the SHA-256 of the content. A unit is all-or-nothing: if any file fails, nothing of it is kept on the drive and the original stays. An existing file on the drive is never overwritten.

**Date precision.** On exFAT drives Finder Created is stored to the whole second and Modified to 10 ms. That is a file-system limit and is the same as copying in Finder; the check compares dates at the drive's resolution.

**Originals already on the drive.** *Trash Originals…* is offered only for files whose copy on the drive is identical (same size, dates, flags, extended attributes and content); it asks first.

**Compare.** A file can have the name of another one on the drive and still be a different picture. *Compare…*, next to every file that is already on the drive, shows the original and the file on the drive side by side with their dimensions, length, size and date, and says whether they are identical, have the same content, or are different files. Then you choose: move the original to the Trash (asks once more when the files are different), or move it to the same folder on the drive with a new, free name such as `IMG_0001 (1).jpg`. That move is copied and verified like any other, and nothing on the drive is overwritten. A Live Photo's two files are compared and moved together. If a file changed since the comparison, nothing happens. *Compare…* is also in the summary after a run, for files it left out because of their names. *Compare All…* opens every such file in turn: each decision shows the next one, and Skip leaves a file as it is. Pinch, double-click or use the buttons to zoom, and drag or scroll to move around: both pictures always show the same part.

**While it runs.** Progress and an ETA are shown, Cancel stops right away; the file in flight is rolled back and files already moved stay moved, and the Mac is kept awake. If the drive is disconnected, or another drive is mounted in its place, the run stops. Eject the drive in Finder before unplugging it. At the end you get one notification and a summary; **Show Log** reveals the log of every file in Finder.

**After a crash or force quit.** A unit cut off mid-copy can leave a leftover on the drive while its original stays in the source folder: a hidden `.<name>.partial` file, a 0-byte file with the final name, or a copy that was never verified. A `.partial` is replaced by the next move of that file. A leftover under the final name shows as *Already on <drive>*, and *Trash Originals…* reports it as a different file instead of trashing the original. To clean up, delete the leftover on the drive (⇧⌘. shows hidden files in Finder), then press Check Again (⌘R).

**While albums are being exported.** The check, moves and *Trash Originals…* wait while Export iCloud Photos writes to one of the two folders, or to a folder inside or around it. The check then starts by itself. Organize Local Media does not scan such a folder until the export is done.

### Keyboard shortcuts

Every workflow uses the same shortcuts, all listed in the menu bar. When a shortcut can't run right now — work is in progress, a dialog is open, or it belongs to another workflow — a banner at the bottom of the window says why instead of the key doing nothing.

| Shortcut | Command | Export iCloud Photos | Organize Local Media | Move to External Drive |
|----------|---------|----------------------|-----------------------|------------------------|
| ⇧⌘H | Go → Home | ✓ | ✓ (scan results are discarded) | ✓ |
| ⌘[ / Esc | Go → Back one level (Esc in a text field first leaves the field) | photo → album → home; closes Quick Look | previous step; leaves from the first step only before a scan | summary → review → home; never changes files |
| ⌘O | File → Open … Folder | — (folders are linked in the album list, or chosen when organizing) | choose & scan a media folder | File → Choose Source Folder for This Session…: another source for this session only (the review's Choose Source Folder… saves it in Settings) |
| ⇧⌘R | File → Reveal in Finder | the open album's folder; main folder on the album list; else the last used one | media folder | source folder |
| ⌘R | View → Refresh | reload albums and search their folders again | rescan the folder | Check Again |
| ↩ | Primary action of the current step | Organize the open album (an album without a folder asks for one first); on the album list, Organize N Albums | continue / convert… / organize… (confirmed first) | Choose Source Folder… (or Choose Drive Folder…) until both are set; Move N Files… (confirmed first) when files are ready; otherwise Check Again; Done on the summary |
| ⌘S | View → Toggle Sidebar | ✓ | ✓ | ✓ |
| ⌘T | View → Toggle Thumbnail Display | ✓ | — | — |
| ⌘+ / ⌘= and ⌘− | View → Larger / Smaller Thumbnails | ✓ | — | — |
| Space / ⌘Y | View → Quick Look | ✓ | — | — |
| ⌘E | View → Organize Album | the open album | — | — |
| ⌥⌘E | View → Show Exports (also on Home) | ✓ | ✓ | ✓ |
| ⌘1…⌘9 | Albums → album 1–9 | ✓ | — | — |
| ⌘↓ / ⌘↑ | Albums → Next / Previous Album (bound in this window only, so text fields keep them) | ✓ | — | — |
| ←↑↓→ | Move the selection in the grid | ✓ | — | — |
| ↑↓ or typing a name | Select an album, while the sidebar's album list has focus | ✓ | — | — |

View → Organize Linked Albums does the same as Organize N Albums and has no shortcut.

Home and Back are blocked while work that must finish (or be cancelled with its Cancel button) is running: scanning/converting/repairing/organizing local media or replacing its originals, or checking or moving files to the external drive. Exporting albums blocks nothing. Quitting during an export asks first, then finishes the current item.

### First launch

On first launch (before Photos access is granted) the app shows a short explainer with a button to grant Photos access. Organizing local media and moving it to a drive need no Photos permission, so you can continue without granting it.

## Requirements

- macOS 26+
- Photos library access (only for the Export iCloud Photos workflow)

## Settings

- **General → Language** — System (follows macOS), English or Polish; the change applies after a restart, and the app offers to restart
- **General → Updates** — check for updates automatically (once a day), when it last checked, and Check Now; a copy built from source does not update itself
- **Excluded album suffix** — albums whose names end with this suffix are hidden (default: `_exported`); organized items move to `<album><suffix>`, so Organize is disabled while it is empty
- **Folder for done albums** — Photos folder new `<album><suffix>` albums are created in (default: `_exported`); the folder is created if missing, existing albums are not moved, blank keeps new albums at the top level
- **Albums shown in Export iCloud Photos** — switch an album off to hide it from the sidebar and disable Organize for it
- **Main folder** — the folder that holds the folders of your albums; the album list suggests folders from it
- **Organize into year folders** — export into a folder for the year each item was taken (default off); if the export folder's name already contains a year, everything goes directly into it
- **Export edited versions when available** — export the edited render (default) or the unmodified original
- **Include Live Photo videos and RAW originals** — save companion files next to the exported photo (default on)
- **External Drive → Source / Drive folder** — the folder to move from and the folder on the drive to move to (remembered as bookmarks)
- **Local Media → File extensions** — media extensions included by local conversion, date repair, and organization
- **Local Media → Video folder** — the folder inside each year folder that videos go into (default: `Videos`); renaming it does not rename existing folders
- **Local Media → Media conversion** — enable each conversion, keep or replace originals, and choose codec/container

## Updates

Released copies update themselves with [Sparkle](https://sparkle-project.org). On the second launch Sparkle asks whether it may check; after that it checks once a day, offers a new version in Settings → General and under Mediafold → Check for Updates…, and installs it on request. Requests carry no data about the user or the Mac. A copy built from source does not update itself.

## License

[MIT](LICENSE)
