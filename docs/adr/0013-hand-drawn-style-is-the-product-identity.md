# Hand-Drawn Style is the product identity; roughness is paint only and never touches chrome

On 2026-10-02 we decided that annotations render as though sketched by hand, Excalidraw-style:
rough strokes on Arrow, Line, Rectangle, Ellipse and Freehand, and **Playpen Sans** for text
(ADR 0014). A sketched screenshot reads as an *explanation* rather than a document, and that is
the feeling Share Preparation is after. The playful signal lives only in the exported image, the
only part the recipient sees. The editor chrome stays native AppKit.

Roughness is deliberately limited:

- **Paint only.** Hit-testing, the grab band, bounding boxes, selection outlines, resize handles
  and Shift constraints use the shape's ideal stored geometry. A rough stroke may spill slightly
  past its selection outline. This is accepted, not a bug.
- **Image pixels.** The amplitude is defined in image pixels, like redaction strength (ADR 0007,
  ADR 0008), so the canvas preview and the export match at every zoom and on every display density.
- **Deterministic.** A shape's wobble is a pure function of its identity and geometry, so it never
  re-rolls on redraw, move, zoom or undo (ADR 0012).
- **Excluded:** Redaction (a pixelate filter has no stroke), the Crop frame, selection outlines and
  resize handles. A wobbly handle reads as a bug, not as charm.

## Considered and rejected

- **Crisp, conventional annotations** (the Shottr / macOS Screenshot look): competent, but
  indistinguishable from every other screenshot tool.
- **Hand-drawn editor chrome:** fights the native-utility feel and makes controls harder to read,
  for no benefit to the recipient, who never sees the chrome.
- **Rough hit areas:** selection would follow the wobble and feel random.
