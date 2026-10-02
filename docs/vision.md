# Vision Document: Znymok — Native macOS Screenshot App with AI-Ready Workflows

## 1. Product Vision

We are building a fast, native-feeling macOS screenshot application for people who work with screenshots every day.

The product should combine the speed and familiarity of the native macOS Screenshot experience with the compact editing workflow of Shottr, then extend that workflow with privacy-first AI features.

The long-term vision is to create a screenshot tool that does more than capture images. It should help users prepare screenshots for communication, documentation, debugging, support, and AI-assisted work.

The app should become the fastest way to:

- capture a part of the screen;
- record a short video or GIF of what is happening on screen;
- annotate it clearly;
- hide sensitive information;
- describe what is visible;
- copy or save the result;
- send clean visual or textual context to another person or an AI tool.

The product should feel like a small system-level macOS utility, not like a heavy image editor, design tool, dashboard, or AI chat app.

The core vision:

> A fast native macOS screenshot editor inspired by Shottr, enhanced with local AI tools for hiding secrets and turning screenshots into concise LLM-ready context.

The annotations themselves are **hand-drawn** — rough strokes and a handwritten font, Excalidraw-style — because a screenshot that looks sketched by a person reads as an explanation rather than a document. This is a deliberate visual identity, shared with the marketing site, and it is reversible per user: a Clean Style preference exists for people pasting into customer-facing tickets. "Playful" is what people *notice*; AI is what the product *says*. See `docs/roadmap.md` for sequencing.

Znymok is not limited to still captures. The vision includes screen video recording — MP4 and GIF with trimming, microphone and system audio, and webcam overlay — so the same fast capture-and-share workflow applies to moving content. Video ships as a complete recording-and-editing experience once the screenshot toolset has reached depth (crop, capture modes, OCR); see `docs/roadmap.md` for sequencing.

---

## 2. Product Positioning

The product is a macOS screenshot utility for modern AI-assisted workflows.

It starts as a Shottr-like screenshot capture and annotation tool, then grows into a general capture utility: screen video recording brings it to CleanShot-class breadth, while OCR and local AI keep Shottr-class smarts — a combination neither competitor offers in one app.

Over time, it becomes an AI-ready screenshot assistant that helps users safely prepare screenshots before sharing them with teammates, support chats, documentation tools, or paid LLMs.

Possible positioning statements:

> Shottr-like screenshot speed, with local AI for privacy and LLM workflows.

> A privacy-first screenshot editor for people who work with AI.

> Capture, annotate, sanitize, and describe screenshots before sending them anywhere.

> Excalidraw for screenshots — hand-drawn annotations, local AI, nothing uploaded.

Note that "Excalidraw for screenshots" is a claim about *behavior* — rough strokes and editable annotation objects — not about sharing Excalidraw's font. Znymok uses Playpen Sans; see `docs/roadmap.md`.

The product should not position itself as a general-purpose design editor.

It should position itself as a fast daily utility for people who often need to explain what is happening on their screen.

---

## 3. Target Users

The product is designed for users who frequently capture, explain, and share screenshots.

Primary users:

- software engineers;
- product managers;
- founders;
- designers;
- QA engineers;
- technical support teams;
- technical writers;
- startup operators;
- people who work daily with ChatGPT, Claude, Cursor, Codex, or other LLM tools.

These users often take screenshots of:

- code editors;
- terminals;
- browser pages;
- admin panels;
- dashboards;
- payment tools;
- logs;
- bug reports;
- app interfaces;
- AI conversations;
- design reviews;
- customer support issues.

They need screenshots to be fast, clear, safe, and easy to share.

---

## 4. Problem

Screenshots are a daily part of modern digital work, but the workflow is still inefficient.

Users often need to:

- capture a specific part of the screen;
- point at something;
- add a short explanation;
- hide private information;
- crop unnecessary parts;
- copy the final image into Slack, Telegram, Linear, Jira, GitHub, email, ChatGPT, Claude, or Cursor.

Existing tools solve parts of this workflow, but there is still a gap.

Native macOS Screenshot is fast and familiar, but its editing capabilities are limited.

Shottr is fast and practical, but the next generation of screenshot tools should also help with privacy and AI workflows.

Paid LLM workflows create a new problem:

Users often upload screenshots to AI tools even when the image could be summarized locally. This can be expensive, token-heavy, slow, and risky when screenshots contain sensitive data.

Screenshots often include:

- API keys;
- tokens;
- emails;
- private messages;
- account IDs;
- customer data;
- browser URLs;
- payment information;
- terminal output;
- internal dashboards.

Users need a tool that helps them prepare screenshots safely and efficiently.

---

## 5. Product Solution

The product solves this with a simple workflow:

```text
Hotkey
→ native-feeling screen capture
→ compact editor
→ annotate / crop / blur
→ optionally auto-hide secrets
→ optionally describe screenshot locally
→ copy or save
```
