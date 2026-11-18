# Copy and save are exports, not document persistence: closing the editor discards without a prompt

The Temporary Editor holds one screenshot session and is not a document. Copy Image, Auto-Save,
Save As and drag-out are **exports**: they produce a flattened image and leave the editor open.
Nothing tracks whether the session has been "saved". So:

- Closing the editor discards the session **immediately, with no unsaved-changes prompt** and no
  auto-save.
- Starting a new capture while an editor is open replaces it **only once the new region is
  captured**. If the new capture is cancelled or too small, the existing editor stays untouched.
- There is never more than one editor window.

We chose this because a screenshot tool is used dozens of times a day for throwaway captures. A
"save changes?" dialog on every close punishes the common case to protect a rare one, and the
recovery is cheap: take the screenshot again. Replacing the editor only after a successful capture
means a mis-pressed hotkey can never destroy work in progress.

## Considered and rejected

- **Unsaved-changes prompt:** the standard macOS document behaviour, but it turns a utility into a
  document app.
- **Auto-save on close / screenshot history:** introduces a library, storage and privacy questions
  (screenshots often contain secrets) that the product deliberately avoids.
- **Multiple editor windows:** turns the Temporary Editor into a workspace.
