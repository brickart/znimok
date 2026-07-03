import type { ReactNode } from "react";

import { SectionHeading } from "./section-heading";

const cards: Array<{
  icon: ReactNode;
  iconClass?: string;
  iconStyle?: React.CSSProperties;
  title: string;
  text: string;
}> = [
  {
    icon: "⌘",
    iconClass: "bg-accent text-white text-[22px]",
    title: "Hotkey → capture",
    text: "One key. Screen dims, cursor sharpens, you drag, done. Your active app never loses focus — it feels native because it basically is.",
  },
  {
    icon: "↗",
    iconClass: "bg-card text-accent text-[24px]",
    title: "Scribble like a human",
    text: "Arrows, boxes, ellipses, text — redrawn in a hand-sketched style. Point at the bug like you're standing at a whiteboard, not filing paperwork.",
  },
  {
    icon: "",
    iconStyle: {
      background: "repeating-conic-gradient(#1b1a17 0% 25%, #fbf7ee 0% 50%) 0 0 / 12px 12px",
    },
    title: "Blur & pixelate",
    text: "Drag over the token, it's gone. Redaction samples the original image underneath — nothing leaks at the edges, nothing survives a levels adjustment.",
  },
  {
    icon: "⌗",
    iconClass: "bg-card text-ink text-[22px]",
    title: "Crop, non-destructive",
    text: "Trim the noise, keep the pixels. Change your mind mid-edit — the original is still there until you export. Like git, but for cropping.",
  },
  {
    icon: "⧉",
    iconClass: "bg-ink text-paper text-[20px]",
    title: "Copy-first export",
    text: "Copy is the hero action, not a menu item. Capture → annotate → paste into chat in under five seconds. Save-as-PNG for the archivists.",
  },
  {
    icon: "↩",
    iconClass: "bg-card text-accent text-[24px]",
    title: "Undo everything",
    text: "Every scribble is an object — select it, move it, delete it. Nothing is baked into the pixels until you hit export. Regret is fully supported.",
  },
];

export function Features() {
  return (
    <section id="features" className="scroll-mt-[70px] px-8 pb-[30px] pt-[110px]">
      <div className="mx-auto max-w-[1120px]">
        <SectionHeading
          kicker="01 — FEATURES"
          title="Everything between ⌘⇧1 and ⌘V."
          titleClass="max-w-[700px]"
          note="nothing more. that's the feature."
        />

        <div className="mt-12 grid grid-cols-[repeat(auto-fit,minmax(300px,1fr))] gap-[26px]">
          {cards.map(({ icon, iconClass, iconStyle, title, text }, i) => {
            const alt = i % 2 === 1;
            return (
              <div
                key={title}
                className={`border-2 border-ink bg-card p-7 transition-transform duration-150 ${
                  alt
                    ? "rounded-[6px_20px_6px_20px] hover:-translate-y-1 hover:rotate-1"
                    : "rounded-[20px_6px_20px_6px] hover:-translate-y-1 hover:-rotate-1"
                }`}
              >
                <div
                  className={`flex h-12 w-12 items-center justify-center border-2 border-ink font-bold ${
                    alt ? "rounded-[4px_12px_4px_12px]" : "rounded-[12px_4px_12px_4px]"
                  } ${iconClass ?? ""}`}
                  style={iconStyle}
                >
                  {icon}
                </div>
                <h3 className="mb-2 mt-[18px] text-[21px] font-bold">{title}</h3>
                <p className="text-[15.5px] leading-[1.6] text-body">{text}</p>
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
