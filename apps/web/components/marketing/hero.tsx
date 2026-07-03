import { MockEditor } from "./mock-editor";

export function Hero() {
  return (
    <header id="top" className="relative px-8 pb-10 pt-[84px] text-center">
      <div className="mx-auto max-w-[900px]">
        <div className="inline-block -rotate-1 rounded-[3px_12px_3px_12px] border-2 border-ink bg-card px-[14px] py-[6px] font-mono text-[13px] font-medium">
          macOS 14+ · a screenshot utility, not a lifestyle
        </div>
        <h1 className="mt-7 text-[clamp(52px,8vw,88px)] font-bold leading-[1.02] tracking-[-2.5px]">
          Shoot.{" "}
          <span className="relative inline-block text-accent">
            Scribble.
            <svg
              viewBox="0 0 100 12"
              preserveAspectRatio="none"
              className="absolute -bottom-[10px] left-0 h-[14px] w-full overflow-visible"
            >
              <path
                d="M2,7 Q18,1 34,7 T66,7 T98,6"
                fill="none"
                stroke="#ff5c39"
                strokeWidth="4"
                strokeLinecap="round"
              />
            </svg>
          </span>{" "}
          Ship.
        </h1>
        <p className="mx-auto mt-[30px] max-w-[640px] text-xl leading-[1.55] text-body">
          Znymok is a tiny, fast macOS screenshot tool for people who screenshot for a living.
          Hotkey → capture → annotate → blur the secret → paste. Local AI will do the boring parts.{" "}
          <span className="font-hand text-[21px] text-accent">Locally means locally.</span>
        </p>

        {/* CTA */}
        <div id="beta" className="mx-auto mt-9 max-w-[520px] scroll-mt-[120px]">
          <a
            href="/download"
            className="inline-block rounded-[18px_6px_18px_6px] border-2 border-ink bg-accent px-[34px] py-4 text-[17px] font-bold text-white shadow-[5px_5px_0_#1b1a17] transition-colors hover:bg-ink"
          >
            Download DMG
          </a>
          <p className="mt-[14px] font-mono text-[12.5px] text-muted">
            notarized DMG · direct download · no account, obviously
          </p>
        </div>
      </div>

      <MockEditor />
    </header>
  );
}
