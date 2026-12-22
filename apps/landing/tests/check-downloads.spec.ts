import { spawnSync } from "node:child_process";

import { expect, test } from "@playwright/test";

test("a release without its update feed is not deployed", () => {
  const { status, stderr } = spawnSync("node", ["scripts/check-downloads.ts"], {
    env: { ...process.env, LANDING_SAMPLE: "1" },
    encoding: "utf8",
  });
  expect(stderr).toContain("public/appcast.xml does not offer");
  expect(status).toBe(1);
});
