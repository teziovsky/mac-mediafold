import type { Copy } from "./copy";

export const en: Copy = {
  lang: "en",
  path: "/",
  title: "Mediafold: every photo in its year",
  description:
    "A free Mac app that copies photos and videos out of iCloud, repairs their dates, sorts them into year folders and moves them to a drive. Try it on this page.",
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
    lead: "Mediafold copies photos and videos out of iCloud, repairs their dates and sorts them into plain folders you can open without any app.",
    download: "Download for Mac",
    source: "Source on GitHub",
    fine: "Free, MIT licensed. Needs macOS 26 or later.",
  },
  notYet: "Not available yet",
  demo: {
    label: "Try it: a mixed album becomes a tidy archive",
    home: "Home",
    albums: "Albums",
    albumNames: ["Family", "Mountains", "Birthdays", "Dog", "Screenshots"],
    summary: "11 photos, 1 video",
    organize: "Organize",
    startOver: "Start over",
    library: "Pictures in the album",
    photo: "Photo, its file says",
    video: "Video, its file says",
    wrongYear: "One file has the wrong year: 2025.",
    emptied: "Nothing left to organize",
    emptiedDetail: "All 12 files are in the archive.",
    archive: "Archive",
    empty: "Empty",
    counts: { "2019": "4 items", "2023": "3 items", "2023/Videos": "1 item", "2024": "4 items" },
    corrected: "One file said 2025. An older date in it says 2019.",
    organized: "Organized. 2019: 4 items. 2023: 3 items. 2023/Videos: 1 item. 2024: 4 items.",
    startedOver: "All 12 files are back in the album.",
    inTheApp: "In the app these are separate steps: export, fix dates, organize. Date fixes and moves wait for your OK.",
  },
  workflowsTitle: "Out of iCloud, into folders, onto a drive.",
  workflowsLead: "Three workflows. Use them one after another, or only the one you need.",
  workflows: {
    export: {
      name: "Export iCloud Photos",
      title: "Copy an album out of iCloud",
      text: "Pick an album, look through it, and copy it to a folder on your Mac, sorted by year if you like. Nothing is compressed again.",
      detail:
        "Live Photo videos and RAW originals come along. A photo you edited is exported as edited, unless you ask for the original. Everything stays in your library.",
      path: ["Export", "2023", "IMG_2841.HEIC"],
    },
    local: {
      name: "Organize Local Media",
      title: "Put a folder in order",
      text: "Choose any folder. Mediafold finds wrong dates, old video formats and files in the wrong year, and shows what it would change.",
      detail: "Dates are set to the oldest valid one it finds. Photos go into the year, videos into a folder inside it.",
      path: ["Archive", "2023", "Videos", "IMG_2907.MOV"],
    },
    drive: {
      name: "Move to External Drive",
      title: "Move it to a drive",
      text: "Moves finished years to an external drive and keeps the same folders. Files that still need work stay behind, with the reason.",
      detail: "Every copy is checked before its original goes to the Trash.",
      path: ["Drive", "2023", "IMG_2841.HEIC"],
    },
  },
  pathLabel: "Where a file ends up",
  linked: {
    title: "Next time, one click.",
    points: [
      {
        title: "Link an album to its folder",
        text: "Then Organize starts right away, with no folder to choose. Show Mediafold where you keep your folders, and it suggests the one with the album’s name. One button exports every linked album.",
      },
      {
        title: "Keep working while it exports",
        text: "Exports run in the background. Browse other albums, add more of them or open another workflow. A ring in the toolbar shows the progress, and you can cancel one album or all.",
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
  safetyTitle: "Your originals come first.",
  safetyLead: "These are pictures you can’t take again. Mediafold treats them that way.",
  safety: [
    { title: "Looking changes nothing", text: "A scan only reads. You see every planned change to your files first, and each one waits for your yes." },
    { title: "No file is deleted for good", text: "Moved and replaced originals go to the Trash, and you decide when to empty it." },
    { title: "Names never clash", text: "If a name is taken, an organized file gets a number, and a file already on the drive stays as it is." },
    { title: "You can stop at any time", text: "Finished files stay where they are. A file cut off on its way to the drive is rolled back." },
  ],
  receipt: {
    title: "Before the original goes to the Trash",
    checks: ["Size", "Dates", "Flags", "Extended attributes", "Content, by SHA-256"],
    done: "The copy matches",
  },
  privacyTitle: "It has no idea who you are.",
  privacyLead:
    "Mediafold collects nothing and has no account. It goes online only to look for a new version, and only if you let it. This page has no analytics either.",
  permissions: [
    {
      name: "Photos",
      text: "Only to export from iCloud Photos. macOS downloads pictures that are still in iCloud. The other two workflows work without this access.",
    },
    {
      name: "Folders",
      text: "Mediafold works in the folders you choose and leaves the rest of your disk alone.",
    },
    {
      name: "Notifications",
      text: "One message when a move to a drive ends, and one after an export if you are in another app by then. Everything works without them.",
    },
  ],
  beforeTitle: "Read this before you install.",
  facts: [
    {
      title: "It rearranges your Photos albums",
      text: "An exported item leaves its album and goes to a new one, named after it with “_exported” at the end. It stays in your library.",
    },
    {
      title: "A repaired date can’t be undone",
      text: "The dates change inside your own file, not in a copy. You see the old and the new date first, so check them when a camera’s clock was wrong.",
    },
    {
      title: "It can convert files",
      text: "HEIC pictures can become JPEG, and old video formats MP4 or MOV. You can turn either off. Originals are kept unless you choose otherwise.",
    },
    {
      title: "Some videos are beyond it",
      text: "macOS can’t read formats such as MKV, WMV and FLV. Mediafold can sort them by their Finder dates, but not convert them.",
    },
    {
      title: "Eject the drive before you unplug it",
      text: "If the drive disappears, the move stops, and files not moved yet stay where they are. An unfinished copy can be left on the drive.",
    },
    {
      title: "It asks before it updates",
      text: "If you let it, Mediafold looks for a new version once a day. Nothing installs until you say so.",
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
  licence: "MIT licence",
};
