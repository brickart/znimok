# Redactions render in a bottom band, sample only the original screenshot, and preview through the export flatten path

Layer 4's Manual Redaction deliberately breaks Stacking Order: redactions always render in a
**Redaction Band** beneath every non-redaction annotation regardless of creation order, and the
pixelate/blur effect samples only the **original screenshot pixels**, never the composited
annotations beneath it. The canvas preview of a redaction must render through the **same pure
flatten code that export uses** (the shared piece is the effect math — cell grid, strength,
sampling — not necessarily a full-image re-flatten per frame), so a "looked hidden on canvas,
exported readable" mismatch is structurally impossible. Selection is unchanged: topmost
annotation under the cursor, across both bands.

We chose this because redaction hides *screen content*, never the user's own annotations: in the
uniform-stacking alternative, drawing a blur after an arrow pixelates the arrowhead, and the
export result depends on creation order — which is invisible and unfixable in MVP (no reorder
controls; the only recourse is delete-and-redraw). Sampling the base image also keeps every
redaction independent of the rest of the scene: order-insensitive output, single-pass effects
(no double-pixelation on overlap), computable once and cacheable because the base image never
changes.

Considered and rejected: **uniform creation-order stacking with the effect sampling the
composite beneath** — consistent on paper, but order-dependent exports, destroyed arrowheads,
and an order-dependent multi-pass flatten that re-composites whenever anything below a redaction
moves. Also rejected: **destructive redaction** (bake the effect into the image at draw time) —
simplest render, but it violates the Editable Annotation and Manual Redaction definitions in
GLOSSARY.md, which require redactions to remain editable objects.
