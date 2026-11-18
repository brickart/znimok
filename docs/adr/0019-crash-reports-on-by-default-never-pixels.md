# Crash reporting is on by default with a visible opt-out, and never includes screenshot content

Znymok sends anonymous crash diagnostics (via Sentry) so the developer learns about failures users
would never bother to report. The Friends Release audience in particular will not file reports
for crashes they can work around. Reporting is **on by default** with a "Send crash reports" toggle
in the Settings Window, and turning it off stops the reporter immediately.

The constraint that the code cannot show: **a crash report is a stack trace, not your screen.**
Reports must never carry screenshot pixels, captured-image content, annotation text, clipboard
contents or personally identifying information. Screenshots routinely contain secrets, and this is
the same privacy stance as Manual Redaction. Any future breadcrumb, attachment or context added to
crash reports must be checked against this rule.

Crash reporting is not product analytics. Usage telemetry is out of scope and would need its own
decision.

## Considered and rejected

- **Opt-in:** almost nobody opts in, so crashes would go unseen, which defeats the beta.
- **No crash reporting (rely on Bug Reports):** users report usability issues, not crashes they
  can't reproduce.
