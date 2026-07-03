export function BottomCta() {
  return (
    <section className="px-8 pb-[110px] pt-20 text-center">
      <div className="mx-auto max-w-[700px]">
        <h2 className="text-[clamp(38px,5.5vw,60px)] font-bold tracking-[-2px]">
          Stop cleaning screenshots by hand.
        </h2>
        <p className="mt-[14px] -rotate-1 font-hand text-2xl text-accent">
          you&apos;ve pixelated enough tokens manually. let go.
        </p>
        <a
          href="#beta"
          className="mt-8 inline-block rounded-[20px_7px_20px_7px] border-2 border-ink bg-accent px-10 py-[18px] text-lg font-bold text-white shadow-[6px_6px_0_#1b1a17] transition-all duration-150 hover:translate-x-[2px] hover:translate-y-[2px] hover:shadow-[3px_3px_0_#1b1a17]"
        >
          Download the beta ↑
        </a>
      </div>
    </section>
  );
}
