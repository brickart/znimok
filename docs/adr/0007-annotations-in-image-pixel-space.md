# Store annotation geometry in image-pixel space, not canvas-point space

The Layer 3 editor's annotations (arrows, rectangles, text, and later redactions) store all
their geometry in the captured image's **native pixel coordinates**, not in on-screen canvas
points. The canvas owns a single render/input transform (today the fit-scale that shrinks large
captures to the window; later, user zoom) that maps image pixels to view points for drawing and
maps pointer events back into image space for hit-testing and manipulation. Export draws the
annotations directly onto the image at full resolution.

We chose this because it keeps the `Annotation` model, hit-testing, and `EditHistory` a pure,
view-free `Core` module (ADR 0004) that is unit-testable without launching the app, and because
it makes rendering resolution-independent: the flattened Copy/Save output is always pixel-perfect
regardless of the current window size, and **zoom can be added later as a pure transform change
without rewriting a single stored coordinate** — which is exactly why Layer 3 defers interactive
zoom safely.

Considered and rejected: storing geometry in **canvas-point space**. It makes the initial pointer
math marginally simpler, but export resolution would then depend on the live view size, and a
future zoom would have to mutate every stored coordinate on every scale change — fragile, and it
would drag view concerns into the model, defeating the Core/shell split.
