const links = [
  { href: "#features", label: "Features" },
  { href: "#roadmap", label: "Roadmap" },
  { href: "#pricing", label: "Pricing" },
  { href: "#beta", label: "Beta" },
];

export function Footer() {
  return (
    <footer className="border-t-2 border-ink bg-ink px-8 py-10 text-paper">
      <div className="mx-auto flex max-w-[1120px] flex-wrap items-center justify-between gap-6">
        <div className="flex items-baseline text-xl font-bold">
          znimok<span className="animate-blink text-accent">_</span>
        </div>
        <div className="flex gap-6 text-sm">
          {links.map(({ href, label }) => (
            <a
              key={href}
              href={href}
              className="text-cream transition-colors hover:text-accent"
            >
              {label}
            </a>
          ))}
        </div>
        <div className="font-mono text-[12.5px] text-muted">
          znimok.app · macOS 14+ · © 2026 · made by people who screenshot too much
        </div>
      </div>
    </footer>
  );
}
