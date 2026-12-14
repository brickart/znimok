/** Checkerboard swatch used for the fake pixelate effect in the terminal mock. */
const pixelChip =
  "inline-block h-[15px] rounded-sm align-middle outline-dashed outline-[1.5px] outline-offset-2 outline-accent";
const pixelBg = {
  background: "repeating-conic-gradient(#4a4a55 0% 25%, #33333d 0% 50%) 0 0 / 8px 8px",
} as const;

export function Ai() {
  return (
    <section id="ai" className="scroll-mt-[70px] px-8 pb-[30px] pt-[60px]">
      <div className="mx-auto max-w-[1120px]">
        <div className="flex flex-wrap items-baseline gap-4">
          <div>
            <div className="font-mono text-[13px] font-semibold tracking-[1px] text-accent">
              03 — LOCAL AI
            </div>
            <h2 className="mt-3 text-[clamp(36px,5vw,54px)] font-bold tracking-[-1.5px]">
              Your screenshot, pre-chewed for LLMs.
            </h2>
          </div>
          <span className="inline-block rotate-2 rounded-[3px_10px_3px_10px] bg-accent px-3 py-[5px] font-mono text-xs font-semibold text-white">
            PRO · IN THE LAB
          </span>
        </div>

        <div className="mt-12 grid grid-cols-[repeat(auto-fit,minmax(min(380px,100%),1fr))] gap-[26px]">
          {/* auto-hide secrets */}
          <div className="rounded-[22px_8px_22px_8px] border-2 border-ink bg-card p-8 shadow-[6px_6px_0_rgba(27,26,23,.15)]">
            <h3 className="text-2xl font-bold">Auto-hide secrets</h3>
            <p className="mb-[22px] mt-[10px] text-[15.5px] leading-[1.6] text-body">
              One click. A local model scans for API keys, tokens, emails, card numbers — and drops
              pixelate bands on them. You review, adjust, export.{" "}
              <strong>It suggests, you decide.</strong>
            </p>
            <div className="overflow-hidden rounded-xl bg-canvas px-5 py-[18px] font-mono text-[13px] leading-[2] text-[#cbd5e1]">
              <div>
                <span className="text-[#697086]">$</span> export STRIPE_KEY=
                <span className={`${pixelChip} w-[150px]`} style={pixelBg} />
              </div>
              <div>
                <span className="text-[#697086]">$</span> psql postgres://admin:
                <span className={`${pixelChip} w-24`} style={pixelBg} />
                @prod…
              </div>
              <div className="text-[#697086]">→ 2 secrets found. blurred. you&apos;re welcome.</div>
            </div>
          </div>

          {/* describe */}
          <div className="rounded-[8px_22px_8px_22px] border-2 border-ink bg-card p-8 shadow-[6px_6px_0_rgba(27,26,23,.15)]">
            <h3 className="text-2xl font-bold">Describe for your LLM</h3>
            <p className="mb-[22px] mt-[10px] text-[15.5px] leading-[1.6] text-body">
              Screenshots are token-expensive and leak everything. Znimok describes what&apos;s on
              screen — locally — so you paste <strong>clean text context</strong> into Claude,
              ChatGPT or Cursor instead of a 4&nbsp;MB PNG.
            </p>
            <div className="rounded-xl border-[1.5px] border-[#e0d9c8] bg-white px-5 py-[18px]">
              <div className="font-mono text-[13px] leading-[1.75] text-body">
                &quot;Xcode build error in CaptureService.swift — Screen Recording permission
                missing. Project navigator open; error banner on line 42.&quot;
              </div>
              <div className="mt-[14px] inline-flex items-center gap-2 rounded-[9px_3px_9px_3px] bg-ink px-[14px] py-2 text-[13px] font-semibold text-paper">
                ⧉ Copy for Claude
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
