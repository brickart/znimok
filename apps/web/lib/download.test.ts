import { describe, expect, it } from "vitest";

import { pickDmgUrl } from "./download";

describe("pickDmgUrl", () => {
  it("returns the download URL of the release's DMG asset", () => {
    const release = {
      assets: [
        {
          name: "Znymok-v0.1.0.dmg.sha256",
          browser_download_url:
            "https://github.com/brickart/znymok/releases/download/v0.1.0/Znymok-v0.1.0.dmg.sha256",
        },
        {
          name: "Znymok-v0.1.0.dmg",
          browser_download_url:
            "https://github.com/brickart/znymok/releases/download/v0.1.0/Znymok-v0.1.0.dmg",
        },
      ],
    };

    expect(pickDmgUrl(release)).toBe(
      "https://github.com/brickart/znymok/releases/download/v0.1.0/Znymok-v0.1.0.dmg",
    );
  });

  it("returns null when the release has no DMG asset", () => {
    expect(pickDmgUrl({ assets: [{ name: "notes.txt", browser_download_url: "x" }] })).toBeNull();
  });

  it("returns null for malformed release payloads", () => {
    expect(pickDmgUrl(null)).toBeNull();
    expect(pickDmgUrl({})).toBeNull();
    expect(pickDmgUrl({ assets: "nope" })).toBeNull();
    expect(pickDmgUrl({ assets: [{ name: "Znymok.dmg" }] })).toBeNull();
  });
});
