import type { Copy } from "./copy";

export const en: Copy = {
  lang: "en",
  path: "/",
  title: "Mediafold: every photo in its year",
  description:
    "A free Mac app that copies photos and videos out of iCloud, fixes their dates, sorts them into year folders and moves them to a drive. Try it on this page.",
  nav: {
    label: "Main",
    workflows: "Workflows",
    safety: "Safety",
    privacy: "Privacy",
    before: "Before you install",
    install: "Install",
  },
  other: { label: "Polski", path: "/pl/", lang: "pl" },
  hero: {
    title: "Every photo in its year.",
    lead: "Mediafold copies photos and videos out of iCloud, fixes their dates and sorts them into ordinary folders you can open without any app.",
    download: "Download for Mac",
    source: "Source on GitHub",
    fine: "Free, MIT licensed. Needs macOS 26 or later.",
  },
  notYet: "Not available yet",
  demo: {
    label: "Try it: export an album and see it sorted by year",
    home: "Home",
    albums: "Albums",
    albumNames: ["Family", "Mountains", "Birthdays", "Dog", "Screenshots"],
    summary: "11 photos, 1 video",
    organize: "Export",
    startOver: "Start over",
    library: "Pictures in the album",
    photo: "Photo, its file says",
    video: "Video, its file says",
    wrongYear: "One file has the wrong year: 2025.",
    emptied: "Nothing left to export",
    emptiedDetail: "All 12 files are in the archive.",
    archive: "Archive",
    empty: "Empty",
    counts: { "2019": "4 items", "2023": "3 items", "2023/Videos": "1 item", "2024": "4 items" },
    corrected: "One file said 2025. An older date in it says 2019.",
    organized: "Exported. 2019: 4 items. 2023: 3 items. 2023/Videos: 1 item. 2024: 4 items.",
    startedOver: "All 12 files are back in the album.",
    inTheApp: "In the app these are separate steps: export, fix dates, organize. The app asks before it fixes dates or moves files.",
  },
  workflowsTitle: "From iCloud to folders on your Mac or a drive.",
  workflowsLead: "Three workflows. Use them one after another, or only the one you need.",
  workflows: {
    export: {
      name: "Export iCloud Photos",
      title: "Copy an album out of iCloud",
      text: "Pick an album, look through it, and copy it to a folder on your Mac, sorted by year if you like. Nothing is compressed again.",
      detail:
        "Live Photo videos and RAW originals come along. A photo you edited is exported as edited, unless you ask for the original. Everything also stays in your library.",
      path: ["Export", "2023", "IMG_2841.HEIC"],
    },
    local: {
      name: "Organize Local Media",
      title: "Tidy up a folder",
      text: "Choose any folder. Mediafold finds wrong dates, old video formats and files in the wrong year, and shows what it would change.",
      detail: "Dates are set to the oldest valid one it finds. Photos go into the folder for their year, videos into a folder inside it.",
      path: ["Archive", "2023", "Videos", "IMG_2907.MOV"],
    },
    drive: {
      name: "Move to External Drive",
      title: "Move it to a drive",
      text: "Moves organized files to an external drive and keeps the same folders. Files that still need work stay where they are, and you see why.",
      detail: "Every copy is checked before its original goes to the Trash.",
      path: ["Drive", "2023", "IMG_2841.HEIC"],
    },
  },
  pathLabel: "Where a file ends up",
  linked: {
    title: "Next time, export with one click.",
    points: [
      {
        title: "Link an album to its folder",
        text: "Then the export starts right away, with no folder to choose. Show Mediafold where you keep your folders, and it suggests the one with the album’s name. One button exports every linked album.",
      },
      {
        title: "Keep working while it exports",
        text: "Exports run in the background. Meanwhile you can browse other albums, add them to the queue or open another workflow. A ring in the toolbar shows the progress, and you can cancel one album or all.",
      },
    ],
    exports: {
      title: "Exporting albums",
      albums: [
        { state: "done", name: "Family", detail: "128 of 128 exported", folder: "Pictures/Family" },
        { state: "running", name: "Dog", detail: "27 of 42", folder: "Pictures/Animals/Dog" },
        { state: "waiting", name: "Mountains", detail: "Waiting, 96 items", folder: "Pictures/Mountains" },
      ],
    },
  },
  safetyTitle: "What happens to your originals",
  safetyLead: "An original goes to the Trash only after its copy has been checked.",
  safety: [
    { title: "Scanning changes nothing", text: "A scan only reads your files. You see every planned change first, and nothing happens until you confirm it." },
    { title: "No file is deleted for good", text: "Moved and replaced originals go to the Trash, and you decide when to empty it." },
    { title: "Files with the same name aren’t overwritten", text: "If a name is taken, an organized file gets a number. A file already on the drive stays as it is." },
    { title: "You can stop at any time", text: "Finished files stay where they are. If a file was still being copied to the drive, the unfinished copy is removed." },
  ],
  receipt: {
    title: "Before the original goes to the Trash",
    checks: ["Size", "Dates", "Flags", "Extended attributes", "Content, by SHA-256"],
    done: "The copy matches",
  },
  privacyTitle: "No account and no data collection",
  privacyLead:
    "Mediafold collects nothing and has no account. It goes online only to check for a new version and download it, and only if you let it. This page has no analytics either.",
  permissions: [
    {
      name: "Photos",
      text: "Only to export from iCloud Photos. macOS downloads pictures that are still in iCloud. The other two workflows work without this access.",
    },
    {
      name: "Folders",
      text: "Mediafold works in the folders you choose and doesn’t touch the rest of your disk.",
    },
    {
      name: "Notifications",
      text: "One notification when a move to a drive ends. After an export, only if you are in another app. Everything works without them.",
    },
  ],
  beforeTitle: "Read this before you install.",
  facts: [
    {
      title: "It changes your Photos albums",
      text: "An exported item leaves its album and goes to a new one, named after it with “_exported” at the end. It stays in your library.",
    },
    {
      title: "A date fix can’t be undone",
      text: "The dates change inside your own file, not in a copy. You see the old and the new date first, so check them when a camera’s clock was wrong.",
    },
    {
      title: "It can convert files",
      text: "HEIC pictures can become JPEG, and old video formats MP4 or MOV. You can turn either off. Originals are kept unless you choose otherwise.",
    },
    {
      title: "Some videos can’t be converted",
      text: "macOS can’t read formats such as MKV, WMV and FLV. Mediafold can still sort such files by their Finder dates.",
    },
    {
      title: "Eject the drive before you unplug it",
      text: "If the drive disconnects, the move stops, and files not moved yet stay where they are. An unfinished copy can be left on the drive.",
    },
    {
      title: "It asks before it updates",
      text: "If you let it, Mediafold looks for a new version once a day. Nothing installs until you confirm.",
    },
  ],
  installTitle: "Start with one album.",
  installButton: (version) => `Download Mediafold ${version}`,
  installFine: "macOS 26 or later. English and Polish.",
  notarized: "Notarized by Apple.",
  homebrew: {
    label: "Or with Homebrew",
    copy: "Copy",
    copied: "Copied",
    step: "Homebrew does this for you.",
  },
  steps: [
    "Unzip the download and move Mediafold to Applications.",
    "Open it and allow access to Photos, or continue without it.",
    "Pick a small album or folder and see what it finds.",
  ],
  credits: "Updates are delivered with Sparkle. Mediafold is not affiliated with Apple.",
  licence: "MIT License",
};
