import { SectionHeading } from "./section-heading";

const shipped = [
  "Region capture, native feel",
  "Compact editor + toolbar",
  "Arrows, boxes, text, pen",
  "Blur & pixelate redaction",
  "Copy / save / undo",
];

const next = [
  "Crop, ellipse, step markers",
  "Private beta — auto-updates, one-click bug reports",
  "Window capture + instant-copy mode",
  "OCR — copy text out of any screenshot",
];

const later = [
  "Video recording + full editor — MP4, GIF, trim, mic, webcam overlay",
  "Scrolling capture — real scroll-and-stitch",
  "AI Pro — auto-hide secrets + describe-for-LLM, on local models",
];

function List({ items, className }: { items: string[]; className: string }) {
  return (
    <ul className={`mt-[22px] flex flex-col gap-[13px] text-[15.5px] leading-[1.45] ${className}`}>
      {items.map((item) => (
        <li key={item} className="flex gap-[10px]">
          <span className="text-accent">—</span>
          {item}
        </li>
      ))}
    </ul>
  );
}

export function Roadmap() {
  return (
    <section id="roadmap" className="scroll-mt-[70px] px-8 pb-[30px] pt-[110px]">
      <div className="mx-auto max-w-[1120px]">
        <SectionHeading
          kicker="04 — ROADMAP"
          title="Built in public-ish."
          note="we dogfood every layer before you see it."
        />

        <div className="mt-12 grid grid-cols-[repeat(auto-fit,minmax(300px,1fr))] gap-[26px]">
          {/* shipped */}
          <div className="rounded-[20px_6px_20px_6px] border-2 border-ink bg-ink p-7 text-paper">
            <div className="flex items-center gap-[10px]">
              <span className="flex h-[30px] w-[30px] items-center justify-center rounded-full bg-accent text-[15px] font-bold text-white">
                ✓
              </span>
              <span className="font-mono text-sm font-semibold tracking-[1px]">SHIPPED</span>
            </div>
            <List items={shipped} className="text-[#e8e3d7]" />
          </div>

          {/* next */}
          <div className="rounded-[6px_20px_6px_20px] border-2 border-ink bg-card p-7">
            <div className="flex items-center gap-[10px]">
              <span className="flex h-[30px] w-[30px] items-center justify-center rounded-full border-2 border-ink bg-accent text-[15px] font-bold text-white">
                →
              </span>
              <span className="font-mono text-sm font-semibold tracking-[1px]">NEXT</span>
              <span className="-rotate-2 font-hand text-[19px] text-accent">
                ← you get in here
              </span>
            </div>
            <List items={next} className="text-body" />
          </div>

          {/* later */}
          <div className="rounded-[20px_6px_20px_6px] border-2 border-dashed border-ink bg-transparent p-7">
            <div className="flex items-center gap-[10px]">
              <span className="flex h-[30px] w-[30px] items-center justify-center rounded-full border-2 border-dashed border-ink text-[15px] font-bold">
                ✦
              </span>
              <span className="font-mono text-sm font-semibold tracking-[1px]">LATER</span>
            </div>
            <List items={later} className="text-body" />
          </div>
        </div>
      </div>
    </section>
  );
}
