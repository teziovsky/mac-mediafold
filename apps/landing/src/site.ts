import { release } from "./release.ts";

/** Everything that changes when Mediafold goes public. `null` means "not public yet" and the page says so or leaves it out. */
export interface Site {
  siteUrl: string;
  /** The source repository, without a trailing slash. */
  repoUrl: string | null;
  release: {
    version: string;
    downloadUrl: string;
    /** The Homebrew cask's full name, e.g. "owner/tap/mediafold", or `null` while there is no cask. */
    cask: string | null;
  } | null;
}

const REPO_URL = "https://github.com/teziovsky/mac-mediafold";

const real: Site = {
  siteUrl: "https://mediafold.jakubsoboczynski.pl",
  // Linked from the first release on, together with the download.
  repoUrl: release && REPO_URL,
  release: release && {
    ...release,
    downloadUrl: `${REPO_URL}/releases/download/v${release.version}/Mediafold-${release.version}.zip`,
  },
};

/** What the tests build with LANDING_SAMPLE=1, to see the page as it will be once it is public. */
const sample: Site = {
  siteUrl: "https://mediafold.example",
  repoUrl: "https://github.com/example/mediafold",
  release: {
    version: "1.0.0",
    downloadUrl: "https://github.com/example/mediafold/releases/download/v1.0.0/Mediafold-1.0.0.zip",
    cask: "example/tap/mediafold",
  },
};

export const site: Site = process.env["LANDING_SAMPLE"] === "1" ? sample : real;
