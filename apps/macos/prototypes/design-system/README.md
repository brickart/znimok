# PROTOTYPE · Design system (#130) — throwaway, never merged

One specimen sheet with every common element (tokens, buttons, toggles, segmented controls, fields,
Settings rows, Contextual Modifiers popover, badges, Editor header over a canvas, empty, error and
Onboarding states), in four variants of **how far the Hand-Drawn Style reaches into the chrome**:

| Key | Variant | Rule |
|---|---|---|
| A | System + hand titles | Native controls everywhere; Playpen Sans only in large titles (Onboarding variant L as-is). |
| B | System + hand moments | Native controls; hand-drawn titles with a marker, badges, and empty/error art. |
| C | Sketchbook | Rough outlines and Playpen Sans on every control (the line ADR 0013 rejected). |
| D | Crisp custom kit | Our own crisp, branded controls on a warm surface; hand-drawn only in titles and art. |

The canvas paint (arrow, rectangle, number markers, pixelation) is identical in every variant (ADR 0013).

```
./build.sh run    # ⌘[ / ⌘] cycle variants, ⌘D light/dark
./build.sh snap   # regenerate snapshots/<A-D>-<light|dark>.png
```

Snapshot caveat: offscreen rendering draws A/B's native controls in their *inactive-window* look
(grey Copy button, grey switches). Run the app to see them in the accent color.
