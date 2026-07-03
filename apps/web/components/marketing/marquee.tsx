const items: Array<{ text: string; hand?: boolean }> = [
  { text: "⌘⇧1 → captured" },
  { text: "scribble on it", hand: true },
  { text: "blur the token" },
  { text: "⌘V into Slack", hand: true },
  { text: "into Jira" },
  { text: "into GitHub" },
  { text: "into ChatGPT", hand: true },
  { text: "into Claude" },
  { text: "into Cursor" },
  { text: "no cloud, no account", hand: true },
  { text: "local AI, soon" },
];

function Strip({ hidden = false }: { hidden?: boolean }) {
  return (
    <div
      aria-hidden={hidden}
      className="flex flex-none items-center gap-[34px] whitespace-nowrap px-[17px] py-[13px]"
    >
      {items.map(({ text, hand }) => (
        <span key={text} className="contents">
          <span className={hand ? "font-hand text-[21px]" : "font-mono text-[15px]"}>{text}</span>
          <span className="text-accent">✳</span>
        </span>
      ))}
    </div>
  );
}

export function Marquee() {
  return (
    <div className="mt-[70px] -rotate-[0.6deg] scale-[1.02] overflow-hidden border-y-2 border-ink bg-ink text-paper">
      <div className="animate-marquee flex w-max">
        <Strip />
        <Strip hidden />
      </div>
    </div>
  );
}
