export function SectionHeading({
  kicker,
  title,
  note,
  titleClass = "",
  center = false,
}: {
  kicker: string;
  title: string;
  note?: string;
  titleClass?: string;
  center?: boolean;
}) {
  return (
    <div className={center ? "text-center" : ""}>
      <div className="font-mono text-[13px] font-semibold tracking-[1px] text-accent">
        {kicker}
      </div>
      <h2
        className={`mt-3 text-[clamp(36px,5vw,54px)] font-bold tracking-[-1.5px] ${titleClass}`}
      >
        {title}
      </h2>
      {note && (
        <p
          className={`mt-3 font-hand text-[23px] text-muted ${center ? "" : "-rotate-[0.5deg]"}`}
        >
          {note}
        </p>
      )}
    </div>
  );
}
