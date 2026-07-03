const cells = [
  {
    cmd: "$ no_cloud",
    text: 'Screenshots live on your disk, period. No upload queue, no sync, no "workspace". You press export, or nothing moves.',
  },
  {
    cmd: "$ no_account",
    text: "It's a notarized DMG, not a funnel. No signup, no onboarding tour, no weekly digest email you never asked for.",
  },
  {
    cmd: "$ local_llm",
    text: "The AI features run on local models, on your hardware. Your API keys get redacted by a model that has never seen a server.",
  },
];

export function Privacy() {
  return (
    <section className="px-8 py-20">
      <div className="relative mx-auto max-w-[1120px] overflow-hidden rounded-[28px_10px_28px_10px] border-2 border-ink bg-ink px-14 py-16 text-paper">
        <div className="font-mono text-[13px] font-semibold tracking-[1px] text-accent">
          02 — PRIVACY
        </div>
        <h2 className="mt-3 max-w-[640px] text-[clamp(36px,5vw,56px)] font-bold tracking-[-1.5px]">
          Nothing leaves your Mac.
        </h2>
        <p className="mt-3 -rotate-[0.5deg] font-hand text-2xl text-accent">
          not a promise. an architecture.
        </p>
        <div className="mt-11 grid grid-cols-[repeat(auto-fit,minmax(260px,1fr))] gap-[22px]">
          {cells.map(({ cmd, text }, i) => (
            <div
              key={cmd}
              className={`border-[1.5px] border-dashed border-[rgba(245,241,232,.35)] p-6 ${
                i % 2 === 1 ? "rounded-[5px_16px_5px_16px]" : "rounded-[16px_5px_16px_5px]"
              }`}
            >
              <div className="font-mono text-sm font-semibold text-accent">{cmd}</div>
              <p className="mt-[10px] text-[15.5px] leading-[1.6] text-cream">{text}</p>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
