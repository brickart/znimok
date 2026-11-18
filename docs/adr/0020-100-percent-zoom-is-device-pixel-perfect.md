# 100% zoom means one image pixel per device pixel, not per view point

In the editor, **100% zoom is pixel-perfect**: one captured image pixel maps to one device pixel
(`scale == 1 / displayScale`), so the screenshot looks exactly as it did on screen when captured.
As a result, a full-screen capture at 100% slightly overflows the editor and has to be panned, and
the same capture at fit reads about 90%.

The usual AppKit convention, one image pixel per view **point**, would show a Retina capture at
twice its on-screen size at "100%". That makes "100%" useless for checking that a screenshot is
crisp. Since annotations live in image-pixel space (ADR 0007), the pixel-perfect definition is
also the one where 100% shows annotation strokes at their exported size.

The minimum zoom is the scale the editor opened at: fit for large captures, 100% for small ones.
Zoom is never remembered between sessions.
