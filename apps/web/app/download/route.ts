import { pickDmgUrl } from "@/lib/download";

const LATEST_RELEASE_API = "https://api.github.com/repos/brickart/znymok/releases/latest";
const RELEASES_PAGE = "https://github.com/brickart/znymok/releases/latest";

/**
 * Stable download link for the current beta DMG. Redirects straight to the
 * version-named DMG asset on GitHub Releases; falls back to the releases
 * page when no release exists yet or the API is unreachable.
 */
export async function GET() {
  return Response.redirect((await latestDmgUrl()) ?? RELEASES_PAGE, 302);
}

async function latestDmgUrl(): Promise<string | null> {
  try {
    const res = await fetch(LATEST_RELEASE_API, {
      headers: { Accept: "application/vnd.github+json" },
      next: { revalidate: 300 },
    });
    if (!res.ok) return null;
    return pickDmgUrl(await res.json());
  } catch {
    return null;
  }
}
