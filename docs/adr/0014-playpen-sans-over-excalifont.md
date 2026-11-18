# Playpen Sans, not Excalifont, is the handwritten font for annotations and the website

Text annotations and the marketing site both use **Playpen Sans** (OFL-1.1, TypeTogether), bundled
in the app and served from Google Fonts on the web, so the product and its marketing share one
hand. It replaces the system font in the editor and Gochi Hand on the web.

We chose it over Excalifont, the obvious match for an Excalidraw-style identity, on measured
grounds:

- **Legibility at small sizes:** a 0.537em x-height against 0.390em, 38% taller at the 11–15 px
  annotations are actually read at.
- **Coverage:** 160 Cyrillic glyphs against 114, including the full Ukrainian `і ї є ґ`.
- **Weight:** a `wght` 100–800 axis, where Excalifont has a single weight, so emphasis is real
  weight rather than faux-bold.
- **Variation without re-rolling:** a `calt`-driven set of seven alternates per character that
  Core Text applies by default. It is contextual rather than random, so repeated letters vary but
  never change between redraws (ADR 0012's determinism holds for text too).

The inline text field renders in the real font while typing, so committing a label never reflows it.

Accessibility claims made for Playpen Sans (e.g. dyslexia-friendliness) are exploratory and are
not to be used in marketing.
