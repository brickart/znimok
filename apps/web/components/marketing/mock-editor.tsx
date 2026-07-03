/** Checkerboard swatch used for the fake pixelate effect in the mock editor. */
const pixelate = (tile: string) =>
  ({
    background: `repeating-conic-gradient(#4a4a55 0% 25%, #33333d 0% 50%) 0 0 / ${tile} ${tile}`,
  }) as const;

const toolButton = "rounded-[7px] px-[9px] py-[5px] transition-colors hover:bg-[#efe9db]";
const toolDivider = "mx-1 h-[18px] w-px bg-[#e0d9c8]";
const chip = "rounded-lg border-[1.5px] border-[#e0d9c8] bg-white px-[10px] py-[5px]";

const selectionHandle = "absolute h-2 w-2 rounded-[1.5px] border-[1.5px] border-accent bg-white";

/** Static, hand-tuned recreation of the Znymok editor from the design comp. */
export function MockEditor() {
  return (
    <div className="max-w-[960px] mx-auto mt-16 relative">
      <div className="animate-bob absolute -left-2 -top-10 z-[5] hidden font-hand text-[22px] text-accent md:block">
        the editor — compact, like a good commit ↓
      </div>
      <div className="animate-bob2 absolute right-[205px] top-[197px] z-[5] hidden max-w-[170px] text-left font-hand text-[21px] text-[#ffb39f] lg:block">
        ← pixelated, not just blurred. tokens stay dead.
      </div>

      <div className="-rotate-[0.4deg] overflow-hidden rounded-[14px] border-2 border-ink bg-[#fdfcf9] text-left shadow-[8px_8px_0_rgba(27,26,23,.9)]">
        {/* toolbar */}
        <div className="flex items-center gap-[14px] border-b-[1.5px] border-[#e6e0d2] bg-[#fbf9f4] px-[14px] py-[10px]">
          <div className="flex flex-none gap-[7px]">
            <span className="block h-3 w-3 rounded-full bg-[#ff5f57]" />
            <span className="block h-3 w-3 rounded-full bg-[#febc2e]" />
            <span className="block h-3 w-3 rounded-full bg-[#28c840]" />
          </div>
          <div className="flex items-center gap-1 text-[15px] text-[#3d3a35]">
            <span className={toolButton}>↖</span>
            <span className={toolButton}>⌗</span>
            <span className={toolDivider} />
            <span className={toolButton}>↗</span>
            <span className={toolButton}>╱</span>
            <span className={toolButton}>▭</span>
            <span className={toolButton}>◯</span>
            <span className={`${toolButton} font-semibold`}>Aa</span>
            <span className={toolDivider} />
            <span className="rounded-[7px] bg-[rgba(255,92,57,.14)] px-[9px] py-[5px] font-bold text-accent">
              ▦
            </span>
          </div>
          <div className="flex-1" />
          <div className="hidden items-center gap-2 text-[12.5px] text-[#3d3a35] sm:flex">
            <span className={chip}>Pixelate ▾</span>
            <span className={chip}>Strong ▾</span>
            <span className="px-1 font-mono text-muted">92%</span>
            <span className="rounded-lg bg-accent px-[14px] py-[7px] text-[13px] font-bold text-white">
              ⧉ Copy
            </span>
            <span className="rounded-lg border-[1.5px] border-[#e0d9c8] bg-white px-[13px] py-[6px] text-[13px] font-semibold">
              Save
            </span>
          </div>
        </div>

        {/* canvas */}
        <div className="relative flex flex-col overflow-hidden whitespace-pre bg-canvas px-[30px] py-[26px] font-mono text-[13.5px] leading-[2.05] text-[#cbd5e1]">
          <div>
            <span className="text-[#5b5f6e]">1   </span>
            <span className="font-semibold text-[#f472b6]">import</span> AppKit
          </div>
          <div>
            <span className="text-[#5b5f6e]">2</span>
          </div>
          <div>
            <span className="text-[#5b5f6e]">3   </span>
            <span className="text-[#697086]">
              {"/// Process entry point for Znymok's menu-bar utility."}
            </span>
          </div>
          <div>
            <span className="text-[#5b5f6e]">4   </span>
            <span className="text-[#697086]">
              {"/// Keeps the app out of the Dock; the status item owns"}
            </span>
          </div>
          <div className="relative">
            <span className="text-[#5b5f6e]">5   </span>
            <span className="text-[#697086]">{"/// the lifecycle. Hotkey lands in ~90ms."}</span>
            <div
              className="absolute left-[120px] top-[2px] h-6 w-[340px] rounded-[3px]"
              style={pixelate("12px")}
            />
            <div className="absolute -top-[3px] left-[110px] box-border h-8 w-[356px] rounded-[3px] border-[1.5px] border-dashed border-accent">
              <span className={`${selectionHandle} -left-[5px] -top-[5px]`} />
              <span className={`${selectionHandle} -right-[5px] -top-[5px]`} />
              <span className={`${selectionHandle} -bottom-[5px] -left-[5px]`} />
              <span className={`${selectionHandle} -bottom-[5px] -right-[5px]`} />
              <span className={`${selectionHandle} -top-[5px] left-1/2 -ml-1`} />
              <span className={`${selectionHandle} -bottom-[5px] left-1/2 -ml-1`} />
            </div>
          </div>
          <div>
            <span className="text-[#5b5f6e]">6   </span>
            <span className="font-semibold text-[#f472b6]">@main</span>
          </div>
          <div>
            <span className="text-[#5b5f6e]">7   </span>
            <span className="font-semibold text-[#f472b6]">enum</span>{" "}
            <span className="text-[#67e8f9]">ZnymokApp</span> {"{"}
          </div>
          <div>
            <span className="text-[#5b5f6e]">8   </span>
            {"    "}
            <span className="font-semibold text-[#f472b6]">static let</span> delegate ={" "}
            <span className="text-[#67e8f9]">AppDelegate</span>()
          </div>
          <div>
            <span className="text-[#5b5f6e]">9   </span>
            {"    "}
            <span className="font-semibold text-[#f472b6]">static func</span>{" "}
            <span className="text-[#c084fc]">main</span>() {"{"}
          </div>
          <div>
            <span className="text-[#5b5f6e]">10  </span>
            {"        "}app.<span className="text-[#c084fc]">setActivationPolicy</span>(.accessory)
          </div>
          <div>
            <span className="text-[#5b5f6e]">11  </span>
            {"        "}app.<span className="text-[#c084fc]">run</span>()
          </div>
          <div>
            <span className="text-[#5b5f6e]">12  </span>
            {"    "}
            {"}"}
          </div>
          <div>
            <span className="text-[#5b5f6e]">13  </span>
            {"}"}
          </div>
          {/* hand arrow annotation */}
          <svg
            viewBox="0 0 200 120"
            className="pointer-events-none absolute left-[38px] top-[54px] h-[90px] w-[150px] overflow-visible"
          >
            <path
              d="M150,100 Q60,90 34,26"
              fill="none"
              stroke="#ff5c39"
              strokeWidth="4"
              strokeLinecap="round"
            />
            <path
              d="M22,42 L33,20 L48,38"
              fill="none"
              stroke="#ff5c39"
              strokeWidth="4"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          </svg>
        </div>
      </div>

      <div className="absolute -bottom-[58px] left-1/2 z-[5] hidden -translate-x-1/2 -rotate-1 whitespace-nowrap font-hand text-[21px] sm:block">
        ↑ annotations are going full hand-drawn. on purpose.
      </div>
    </div>
  );
}
