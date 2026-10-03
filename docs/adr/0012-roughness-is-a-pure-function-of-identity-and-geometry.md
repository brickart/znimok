# Roughness is a pure function of the annotation's identity and geometry, generated once in image pixels for both renderers

The rough strokes of **Hand-Drawn Style** are never stored and never rolled at draw time. A single
pure generator in the Editor's Core module (`RoughStroke`, ADR 0004) computes them from the
annotation identity's **UUID bytes**, the shape's ideal geometry, its stroke width, the capture's
display scale and one rough-or-crisp input. The random draws come from a small fixed PRNG written
in Core (64-bit FNV-1a over the 16 UUID bytes as the seed, then SplitMix64). The amplitude is
defined in **image pixels** and scaled by the capture's display scale (2 px × display scale), and
the generator returns a plain image-pixel value (ADR 0007) that **both** renderers draw: the export
flatten strokes it 1:1, and the canvas preview only scales it through the canvas transform.
Roughness is never generated at canvas scale.

The value holds no drawing-framework path type. It is:

- an optional closed **fill outline** and a list of **stroke subpaths**, each made of move, line,
  cubic-curve and *close* segments. Close joins a contour's last corner back to its start instead
  of capping it; only the crisp Rectangle and the crisp Ellipse use it.
- a **line style** for the strokes: *round* (round caps and round joins) for every rough stroke
  and for the crisp Line and Arrow, or *sharp* (butt caps and miter joins) for the crisp Rectangle
  and the crisp Ellipse.
- an optional **fill box**: set only on the crisp Rectangle, it says the fill outline is exactly
  that axis-aligned box, and both renderers fill it as a plain rect.

The last two, and the close segment, exist for one reason: the crisp value has to paint
**byte-identically** to the drawing that predates Hand-Drawn Style, because it is what **Clean
Style** will show and what the existing export tests pin. Before, a Rectangle was a plain rect fill
and a miter-joined rect stroke, and an Ellipse a closed butt-capped outline; a general path fill
antialiases a fractional box edge differently from a rect fill, and round joins would round a
crisp Rectangle's corners. Rough strokes never use any of the three — the spec gives them round
caps and round joins, open subpaths and a rough fill outline.

We chose this because a shape's wobble has to be the same thing everywhere it is seen. Deriving it
from the identity and the geometry means there is no new stored state, no model migration and
nothing for Edit History to snapshot, yet a shape keeps its character on every redraw, at every
zoom, after undo/redo and after quitting and reopening. Sharing one Core value, rather than
drawing code, is the same move ADR 0008 made for the redaction effect math: the preview and the
export cannot disagree, because they are the same numbers. Defining the amplitude in image pixels
times the display scale follows the redaction strength rule, so the wobble looks as strong on a
retina capture as on a 1x one and does not depend on the window size.

Three rules keep the wobble stable while a shape is edited. The generator works relative to the
shape's own origin and then offsets, so moving a shape yields the identical path, offset. Every
edge consumes a fixed number of random draws whatever its length, and every draw's effect varies
continuously with the geometry (the effective amplitude is capped at 12% of the edge length), so
resizing deforms a shape smoothly and never re-rolls it. And anchored ends are emitted as the
stored points themselves, so a **Line** starts and ends exactly where its endpoint handles sit.

A fill follows the first pass. For the Ellipse it is the closed curve through the first pass's
points. For the Rectangle it is the first pass's four edge curves, each cut where it meets its
neighbours, so the overshoot tails past a corner are not part of the outline and no sliver of
**Rectangle Fill** shows between two crossing strokes. The cut consumes no random draws and moves
continuously with the geometry, so it obeys the same three rules.

## Considered and rejected

- **Seeding from `hashValue` / the `Hashable` conformance** — Swift randomises hashing per
  process, so every launch would re-roll every shape. The seed must come from the UUID bytes.
- **The system random generator at draw time** — shapes would shimmer on every redraw, and the
  export would never match the preview.
- **Storing a seed or the generated path on the annotation** — it adds model state, a migration
  and Edit History weight to hold something the identity already determines.
- **Generating roughness in canvas points** — the wobble would change with zoom and window size
  and could not match the full-resolution export.
- **Separate rough drawing in each renderer** — two implementations of the same look drift; the
  ADR 0008 lesson is to share the math as a Core value.
- **Caching generated paths** — the double pass costs a few microseconds per shape, so it is
  regenerated on every draw. Revisit for Freehand.

## Consequences

- Roughness survives move, zoom, selection and undo/redo for free: none of them changes the
  identity, and a translation only offsets the path.
- A shape's character cannot be re-rolled without changing its identity. Accepted: nobody has
  asked for a re-roll.
- The PRNG, the seed derivation and the order in which draws are consumed are part of every
  shape's look. Changing any of them re-rolls every existing annotation, so a unit test pins a
  fixed UUID's path to literal values.
- Roughness is paint only. Hit-testing, the grab band, bounding boxes, selection outlines, resize
  handles and the **Shift Constraints** stay on the ideal stored geometry, so a stroke may spill
  slightly past its selection outline, and a shape drawn flush to the image edge has its wobble
  clipped in the export.
- Both renderers take the same single rough-or-crisp input, and the crisp value is the exact ideal
  geometry, so **Clean Style** only has to add a preference and wire it.
- The edge roughening takes an arbitrary point sequence, so Freehand roughens its smoothed
  stroke with the same generator: the stored samples are smoothed with Catmull-Rom first, at a
  fixed number of points per span, and the double pass runs over that smoothed path. The fixed
  count keeps the draw count a function of how many points the stroke has, so moving or resizing
  a stroke deforms it rather than re-rolling it. Freehand paths are regenerated on every draw too;
  nothing is cached yet.
