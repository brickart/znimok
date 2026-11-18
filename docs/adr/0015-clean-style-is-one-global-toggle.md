# Clean Style is a single app-wide toggle defaulting to hand-drawn, not a per-annotation modifier

Some users paste screenshots into customer-facing tickets where a sketched look is wrong. They get
one preference, **Clean Style**, in the Settings Window. It turns Hand-Drawn Style off everywhere:
crisp strokes and the system font. The default is hand-drawn.

We rejected the obvious alternative, a rough/crisp choice per annotation or per tool in the
Contextual Modifiers, for two reasons. Rough and crisp shapes mixed in one screenshot read as a
mistake, not a choice. And the modifier slot is a single fixed header slot that is already full.
We also rejected a theme picker, which is the first step toward the settings dashboard ADR 0017
rules out.

Defaulting to clean was rejected too: Hand-Drawn Style is the product identity (ADR 0013), and
almost nobody would discover it as an opt-in.
