const links = [
  { href: "#features", label: "Features" },
  { href: "#ai", label: "AI" },
  { href: "#roadmap", label: "Roadmap" },
  { href: "#pricing", label: "Pricing" },
];

export function Nav() {
  return (
    <nav className="sticky top-0 z-50 border-b-2 border-ink bg-[rgba(245,241,232,.88)] backdrop-blur-[10px]">
      <div className="mx-auto flex max-w-[1120px] items-center justify-between gap-6 px-8 py-[14px]">
        <a href="#top" className="flex items-baseline text-[22px] font-bold tracking-[-0.5px]">
          znymok<span className="animate-blink text-accent">_</span>
        </a>
        <div className="flex items-center gap-[26px] text-sm font-semibold">
          <div className="hidden items-center gap-[26px] md:flex">
            {links.map(({ href, label }) => (
              <a key={href} href={href} className="transition-colors hover:text-accent">
                {label}
              </a>
            ))}
          </div>
          <a
            href="#beta"
            className="rounded-[14px_4px_14px_4px] border-2 border-ink bg-ink px-[18px] py-[9px] text-paper transition-colors hover:border-accent hover:bg-accent"
          >
            Download beta
          </a>
        </div>
      </div>
    </nav>
  );
}
