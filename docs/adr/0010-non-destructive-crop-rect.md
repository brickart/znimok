# Non-destructive crop: a crop rect over the retained full image

Layer 5's Crop tool stores a single **crop rectangle** in image-pixel space and keeps the full
captured image resident, rather than slicing the `CGImage` down and discarding the trimmed pixels.
The crop only bounds what the canvas shows and what Copy/Save flatten and export; annotations keep
their original image-pixel coordinates (ADR 0007) and are merely clipped to the frame for display
and export. Widening the frame later — or undoing the crop — reveals previously hidden content
intact, because nothing was ever destroyed.

We chose this because it is the same move ADR 0007 already made for zoom: a viewport/bounds property
layered over untouched image-pixel geometry, not a mutation of it. It keeps crop fully reversible
(drag the frame back out, or Cmd+Z), makes Manual Redaction's "sample the original screenshot
pixels" guarantee (ADR 0008) hold automatically since the original is never altered, lets Line,
Ellipse, and Number markers ignore that crop exists, and reduces crop in Edit History to one more
field on the document snapshot (`{annotations, cropRect}`) rather than a coordinate-rewriting
migration. The costs are carrying the full image in memory and clipping at flatten time — both cheap.

## Considered and rejected

**Destructive crop** — slice the `CGImage` to the crop region, translate every stored annotation by
the crop origin, and drop the outside pixels. The export becomes trivially "the image is the crop,"
but every stored coordinate shifts on each crop, redaction would then sample the *cropped* original
(weakening ADR 0008), re-expanding a crop is impossible except via undo, and crop drags view/mutation
concerns into a model the rebuild deliberately keeps pure. The marginal export simplification did not
justify losing reversibility and the clean Core split.

## Consequences

- Export bounds are the crop rect, not the full image bounds.
- The `CanvasViewport`'s content bounds are the crop rect for every tool except Crop itself, which
  reveals the full image so the frame can be dragged back outward; committing or undoing a crop
  re-fits the viewport.
- Edit History snapshots a small document value (`{annotations, cropRect}`) instead of a bare
  annotation array, so crop and annotation edits share one undo timeline.

## Amendments

- 2026-12-14, "Entering Crop clears the selection" (#101): entering Crop commits any label being
  edited and clears the selection. The canvas draws the Crop frame instead of the selection outline,
  and what is not shown cannot be acted on, so Delete and Escape never reach a hidden annotation.
  Leaving Crop does not restore the selection.
