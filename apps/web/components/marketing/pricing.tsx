import { SectionHeading } from "./section-heading";

const freeItems = [
  "Hotkey capture, all modes",
  "Every annotation tool",
  "Blur & pixelate redaction",
  "OCR text copy",
  "Auto-updates, forever",
];

const proItems = [
  "AI Pro — auto-hide secrets, local models",
  "Describe-for-LLM text context",
  "Video recorder + editor — MP4, GIF, trim",
  "Webcam overlay, mic + system audio",
  "Scrolling capture",
];

export function Pricing() {
  return (
    <section id="pricing" className="scroll-mt-[70px] px-8 pb-10 pt-[110px]">
      <div className="mx-auto max-w-[920px]">
        <SectionHeading
          center
          kicker="05 — PRICING"
          title="Screenshots are free. Forever."
          note="we'll charge for the fancy stuff, not the basics."
        />

        <div className="mt-12 grid grid-cols-[repeat(auto-fit,minmax(min(320px,100%),1fr))] items-stretch gap-[26px]">
          {/* free */}
          <div className="flex flex-col rounded-[24px_8px_24px_8px] border-2 border-ink bg-card p-9">
            <div className="font-mono text-sm font-semibold tracking-[1px] text-body">FREE</div>
            <div className="mb-[2px] mt-[10px] text-[52px] font-bold tracking-[-2px]">
              $0
              <span className="text-lg font-semibold tracking-normal text-muted"> / forever</span>
            </div>
            <p className="mb-[22px] text-[15px] text-muted">The whole screenshot tool. Not a trial.</p>
            <ul className="mb-7 flex flex-col gap-3 text-[15.5px] text-body">
              {freeItems.map((item) => (
                <li key={item} className="flex gap-[10px]">
                  <span className="font-bold text-accent">✓</span>
                  {item}
                </li>
              ))}
            </ul>
            <a
              href="#beta"
              className="mt-auto rounded-[14px_5px_14px_5px] bg-ink px-6 py-[14px] text-center text-[15px] font-bold text-paper transition-colors hover:bg-accent"
            >
              Download the beta
            </a>
          </div>

          {/* pro */}
          <div className="relative flex flex-col rounded-[8px_24px_8px_24px] border-2 border-ink bg-ink p-9 text-paper">
            <div className="absolute -top-4 right-6 rotate-2 rounded-[10px_3px_10px_3px] bg-accent px-[14px] py-1 font-hand text-xl text-white">
              not ready yet, be patient
            </div>
            <div className="font-mono text-sm font-semibold tracking-[1px] text-accent">PRO</div>
            <div className="mb-[2px] mt-[10px] text-[52px] font-bold tracking-[-2px]">
              $—
              <span className="text-lg font-semibold tracking-normal text-muted"> / TBD</span>
            </div>
            <p className="mb-[22px] text-[15px] text-cream">The power features, when they ship.</p>
            <ul className="mb-7 flex flex-col gap-3 text-[15.5px] text-[#e8e3d7]">
              {proItems.map((item) => (
                <li key={item} className="flex gap-[10px]">
                  <span className="font-bold text-accent">＋</span>
                  {item}
                </li>
              ))}
            </ul>
            <div className="mt-auto rounded-[5px_14px_5px_14px] border-[1.5px] border-dashed border-[rgba(245,241,232,.4)] px-6 py-[14px] text-center text-[15px] font-semibold text-cream">
              Ships after the beta bakes
            </div>
          </div>
        </div>

        <p className="mt-[26px] text-center font-mono text-[13px] text-muted">
          one-time or subscription? beta testers get a vote. and a discount.
        </p>
      </div>
    </section>
  );
}
