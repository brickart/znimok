/**
 * Extracts the DMG asset's download URL from a GitHub "latest release"
 * API payload. Release assets are version-named (`Znymok-vX.Y.Z.dmg`),
 * so the stable `/download` link resolves the current name at request time.
 */
export function pickDmgUrl(release: unknown): string | null {
  if (typeof release !== "object" || release === null) return null;
  const assets = (release as { assets?: unknown }).assets;
  if (!Array.isArray(assets)) return null;

  for (const asset of assets) {
    if (typeof asset !== "object" || asset === null) continue;
    const { name, browser_download_url: url } = asset as {
      name?: unknown;
      browser_download_url?: unknown;
    };
    if (typeof name === "string" && name.endsWith(".dmg") && typeof url === "string") {
      return url;
    }
  }
  return null;
}
