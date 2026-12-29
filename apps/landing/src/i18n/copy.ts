/** The demo's folders in the archive, in the order Finder lists them. */
export const folderIds = ["2019", "2023", "2023/Videos", "2024"] as const;
export type FolderId = (typeof folderIds)[number];

export const workflowIds = ["export", "local", "drive"] as const;
export type WorkflowId = (typeof workflowIds)[number];

export type ExportState = "done" | "running" | "waiting";

export interface WorkflowCopy {
  /** As in the app's sidebar. */
  name: string;
  /** What it does, as a heading. */
  title: string;
  text: string;
  detail: string;
  /** Where a file ends up, folder by folder. */
  path: string[];
}

/** Every word on the page, once per language. */
export interface Copy {
  lang: "en" | "pl";
  path: "/" | "/pl/";
  title: string;
  description: string;
  nav: { label: string; workflows: string; safety: string; privacy: string; before: string; install: string };
  other: { label: string; path: "/" | "/pl/"; lang: "en" | "pl" };
  hero: { title: string; lead: string; download: string; source: string; fine: string };
  notYet: string;
  demo: {
    label: string;
    home: string;
    albums: string;
    /** Sample albums; the first one is open. */
    albumNames: string[];
    summary: string;
    organize: string;
    startOver: string;
    library: string;
    photo: string;
    video: string;
    /** Under the pictures: which one carries the wrong year. */
    wrongYear: string;
    emptied: string;
    emptiedDetail: string;
    archive: string;
    empty: string;
    counts: Record<FolderId, string>;
    /** Under the folder where the picture with the wrong year landed. */
    corrected: string;
    /** For screen readers, after each press. */
    organized: string;
    startedOver: string;
    inTheApp: string;
  };
  workflowsTitle: string;
  workflowsLead: string;
  workflows: Record<WorkflowId, WorkflowCopy>;
  pathLabel: string;
  /** Linked albums and background exports, below the workflows. */
  linked: {
    title: string;
    points: { title: string; text: string }[];
    /** The app's list of exports, with sample albums: one done, one running, one waiting. */
    exports: { title: string; albums: { state: ExportState; name: string; detail: string; folder: string }[] };
  };
  safetyTitle: string;
  safetyLead: string;
  safety: { title: string; text: string }[];
  receipt: { title: string; checks: string[]; done: string };
  privacyTitle: string;
  privacyLead: string;
  permissions: { name: string; text: string }[];
  beforeTitle: string;
  facts: { title: string; text: string }[];
  installTitle: string;
  installButton: (version: string) => string;
  installFine: string;
  notarized: string;
  homebrew: { label: string; copy: string; copied: string; step: string };
  steps: string[];
  credits: string;
  licence: string;
}
