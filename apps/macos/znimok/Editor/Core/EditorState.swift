import CoreGraphics
import Foundation

/// The editor's pure interaction engine (ADR 0004, ADR 0007): the active tool, the ordered
/// annotation collection in **Stacking Order**, the current single selection, the in-progress drag,
/// and the Edit History. It is driven entirely by image-space pointer gestures and intents, so the
/// whole engine is unit-testable without a window.
///
/// Pointer gestures are three calls — `pointerDown` / `pointerDrag` / `pointerUp` — in image pixels.
/// One gesture is one undoable mutation: the live annotation array changes during the drag for
/// immediate feedback, and history is pushed once on `pointerUp` (or on `deleteSelection`). A drag
/// that produces nothing meaningful (a click with no movement, or a sub-threshold new rectangle) is
/// discarded without polluting history — the same silent-cancel instinct as Region Capture.
struct EditorState {
    /// The editor's tools — the MVP tools (Select/Move, Arrow, Rectangle, Text, Redaction), the
    /// Layer 5 additions (Crop, Line, Ellipse, Number) and Freehand.
    enum Tool: CaseIterable {
        case select, crop, arrow, line, rectangle, ellipse, freehand, text, number, redaction
    }

    /// What an Escape press resolved, so the shell knows whether to close the editor. The order mirrors
    /// the Escape cascade: the most-local active state is cancelled first, and
    /// only `nothingActive` tells the window controller to close. The in-progress Crop frame reverts
    /// ahead of the selection (ADR 0010).
    enum EscapeOutcome: Equatable {
        case canceledDraw
        case revertedCrop
        case endedTextEditing
        case clearedSelection
        case nothingActive
    }

    private(set) var tool: Tool = .select
    /// Session Style Defaults: the per-tool styles new annotations adopt. Lives outside
    /// Edit History on purpose — undo rewinds the canvas, never the user's style preferences — and
    /// is never persisted: a fresh `EditorState` per app session is the restart reset.
    private(set) var styleDefaults = SessionStyleDefaults()
    /// Back-to-front: the last element is the topmost annotation (newest on top).
    private(set) var annotations: [Annotation] = []
    private(set) var selection: Annotation.ID?
    /// The Text annotation whose on-canvas field is focused, or `nil` when no label is being edited.
    private(set) var editingText: Annotation.ID?

    /// The full captured image's size in image pixels (ADR 0007) — the bounds the Crop frame clamps to
    /// and the viewport content-bounds default. Zero for the bare `EditorState()` used by call sites
    /// and tests that never exercise crop.
    let imageSize: CGSize

    /// The committed **Crop** rect (ADR 0010) in image-pixel space, or `nil` for the uncropped full
    /// image. It lives on the undoable `EditorDocument`; the full image and every annotation
    /// coordinate are retained regardless, so widening or undoing a crop brings hidden content back
    /// intact.
    private(set) var cropRect: CGRect?

    private var drag: Drag?
    /// Whether the canvas should draw the selected annotation's frame and handles. Hidden while a
    /// Freehand stroke is being drawn, so the bounding box doesn't chase the pen.
    var showsSelectionChrome: Bool {
        if case .sketching = drag { return false }
        return true
    }
    /// The in-progress Crop frame shown while the Crop tool is active — re-opened from `cropRect` on
    /// entering the tool, edited live by handle/interior drags, and committed (or reverted) without
    /// touching Edit History until `commitCrop`. `nil` whenever the Crop tool is inactive.
    private var cropDraft: CGRect?
    private var cropDrag: CropDrag?
    private var history: EditHistory<EditorDocument>

    /// A new annotation smaller than this (in image pixels — either rectangle dimension, or an arrow's
    /// length) is treated as a stray click and discarded on mouse-up rather than committed.
    private let minimumNewObject: CGFloat = 3
    /// The Crop frame's minimum committable size — mirrors Region Capture's ~6 px floor; a smaller
    /// frame can't be committed (Enter is a no-op).
    private let minimumCrop: CGFloat = 6

    /// `imageSize` is the full capture's pixel bounds the Crop frame clamps to and the content-bounds
    /// default; it defaults to zero for the many call sites and tests that never run crop.
    init(imageSize: CGSize = .zero) {
        self.imageSize = imageSize
        self.history = EditHistory(EditorDocument())
    }

    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }

    /// Whether an on-canvas text field is focused — the shell suppresses tool shortcuts and routes a
    /// click-away into `commitTextEditing` while this holds.
    var isEditingText: Bool { editingText != nil }

    /// The currently selected annotation, if any — the canvas uses it to draw the selection overlay
    /// and resize handles.
    var selectedAnnotation: Annotation? {
        guard let selection else { return nil }
        return annotations.first { $0.id == selection }
    }

    // MARK: - Tool selection

    /// Switch the active tool (header click or shortcut). Selecting a tool never clears the current
    /// selection, so you can pick Select and immediately keep working with what's already chosen.
    /// **Crop** is the exception on both counts (ADR 0010). It is the one tool that does not stay
    /// active after use: switching *away* from it commits the in-progress frame, and switching *into*
    /// it re-opens the frame from the committed crop. And entering it clears the selection, because
    /// the canvas draws the Crop frame instead of the selection outline, and what is not shown cannot
    /// be acted on (Delete, Escape). A label being edited is committed first, so editing never
    /// outlives its selection. Leaving Crop does not restore the earlier selection.
    mutating func selectTool(_ newTool: Tool) {
        if tool == .crop, newTool != .crop { commitCrop() }
        tool = newTool
        if newTool == .crop {
            commitTextEditing()
            selection = nil
            cropDraft = cropRect ?? fullImageBounds
        } else {
            cropDraft = nil
        }
        cropDrag = nil
    }

    // MARK: - Pointer gestures (image-pixel space)

    /// Begin a gesture at `point`. `handleRadius` is the grab tolerance for resize handles in image
    /// pixels (the canvas derives it from the on-screen handle size via the `CanvasTransform`).
    mutating func pointerDown(at point: CGPoint, handleRadius: CGFloat = 0) {
        // The Crop tool edits its single dimmed frame instead of annotations: a handle or the interior
        // of the frame is grabbed, annotation selection is left untouched (ADR 0010).
        if tool == .crop {
            beginCropGesture(at: point, handleRadius: handleRadius)
            return
        }
        // A selected rectangle's resize handles win first under any tool, so you can fine-tune the box
        // you just drew without leaving the Rectangle tool, and resize even where a handle overlaps
        // another annotation.
        if let selected = selectedAnnotation,
           let handle = AnnotationHitTesting.handle(of: selected, at: point, radius: handleRadius) {
            drag = .adjusting(id: selected.id, handle: handle, original: selected.shape)
            return
        }

        switch tool {
        case .select:
            // Select/Move: pick the topmost annotation under the cursor and start moving it; empty
            // space clears the selection. The handle radius doubles as the grab band so a thin arrow
            // is selectable along its line, not only dead-on.
            if let id = AnnotationHitTesting.topmost(in: annotations, at: point, tolerance: handleRadius),
               let annotation = annotations.first(where: { $0.id == id }) {
                selection = id
                drag = .moving(id: id, start: point, original: annotation.shape)
            } else {
                selection = nil
            }

        case .rectangle:
            // A Rectangle-tool drag always draws a fresh box — even when it begins inside an existing
            // one (a small box inside a highlighted region is a common screenshot need). Moving an
            // existing box is the Select/Move tool's job. The new box sits on top (newest on top) and
            // becomes selected so its handles are immediately grabbable.
            beginCreating(.rectangle(CGRect(origin: point, size: .zero)), at: point)

        case .arrow:
            // An Arrow-tool drag draws a fresh arrow from the press point; the head lands wherever the
            // drag ends. It sits on top and becomes selected so its endpoints are immediately grabbable.
            beginCreating(.arrow(start: point, end: point), at: point)

        case .line:
            // A Line-tool drag draws a fresh headless segment from the press point; it sits on top and
            // becomes selected so its endpoints are immediately grabbable.
            beginCreating(.line(start: point, end: point), at: point)

        case .ellipse:
            // An Ellipse-tool drag draws a fresh inscribed ellipse like the Rectangle tool; the new
            // ellipse sits on top and becomes selected so its handles are immediately grabbable.
            beginCreating(.ellipse(CGRect(origin: point, size: .zero)), at: point)

        case .freehand:
            // A Freehand drag samples the pointer into a fresh stroke, starting at the press point;
            // `pointerDrag` grows it. It sits on top and becomes selected like any drawn shape.
            beginCreating(.freehand(points: [point]), at: point, sketching: true)

        case .text:
            // Text places by a single click rather than a drag: drop an empty box at the press point
            // and focus it. The shell measures the typed string and writes the box back through
            // `updateEditingText`; the empty draft is discarded on commit if nothing is typed.
            placeText(at: point)

        case .number:
            // A Number Marker places by a single click (like Text, never a drag): drop a fixed badge
            // at the press point that takes the next derived number and commit it straight away. Tool
            // Persistence holds, so each click drops the next badge. No drag, resize, or handles.
            placeNumber(at: point)

        case .redaction:
            // Manual Redaction drags a fresh region like the Rectangle tool. It is appended like any
            // other annotation — the Redaction Band is a *render* ordering (ADR 0008), not a storage
            // one — and becomes selected so its handles are immediately grabbable.
            beginCreating(.redaction(CGRect(origin: point, size: .zero)), at: point)

        case .crop:
            // Handled above by `beginCropGesture`; the Crop tool never creates an annotation.
            break
        }
    }

    /// Drop a fresh empty Text annotation at `point` and enter editing. No history push yet — an empty
    /// draft is discarded on commit, and a real label is pushed once it has content.
    private mutating func placeText(at point: CGPoint) {
        let box = CGRect(origin: point, size: .zero)
        let annotation = Annotation(id: Annotation.ID(), shape: .text(box, string: ""),
                                    style: styleDefaults.style(for: tool))
        annotations.append(annotation)
        selection = annotation.id
        editingText = annotation.id
    }

    /// Drop a fixed Number Marker badge at `point`, select it, and commit it to Edit History at once —
    /// a placed badge is a real object immediately (unlike a Text draft). Its number is derived from
    /// creation order, so appending it last makes it read the next value with no bookkeeping.
    private mutating func placeNumber(at point: CGPoint) {
        let annotation = Annotation(id: Annotation.ID(), shape: .number(center: point),
                                    style: styleDefaults.style(for: tool))
        annotations.append(annotation)
        selection = annotation.id
        commit()
    }

    /// Append a fresh `shape` in the tool's style on top, select it and start the drag that draws
    /// it: a `creating` drag from `point`, or — `sketching` — one that samples a Freehand stroke.
    private mutating func beginCreating(_ shape: Annotation.Shape, at point: CGPoint,
                                        sketching: Bool = false) {
        let annotation = Annotation(id: Annotation.ID(), shape: shape,
                                    style: styleDefaults.style(for: tool))
        annotations.append(annotation)
        selection = annotation.id
        drag = sketching ? .sketching(id: annotation.id) : .creating(id: annotation.id, origin: point)
    }

    /// Continue the active gesture to `point`, updating the live annotation for immediate feedback.
    /// `shiftConstrained` applies the Shift constraints — square rectangle, snapped
    /// arrow — live as the drag moves.
    mutating func pointerDrag(to point: CGPoint, shiftConstrained: Bool = false) {
        if let cropDrag {
            // Resizing a handle or sliding the interior of the Crop frame, clamped to the full image.
            cropDraft = adjustedCropFrame(cropDrag, to: point)
            return
        }
        switch drag {
        case .creating(let id, let origin):
            setShape(id, createdShape(from: origin, to: point, constrained: shiftConstrained))
        case .sketching(let id):
            appendSample(point, toStroke: id)
        case .moving(let id, let start, let original):
            let delta = CGVector(dx: point.x - start.x, dy: point.y - start.y)
            setShape(id, original.offset(by: delta))
        case .adjusting(let id, let handle, let original):
            setShape(id, handle.adjusting(original, to: point, constrained: shiftConstrained))
        case nil:
            break
        }
    }

    /// Finish the active gesture. Commits a real change to Edit History, or silently discards a
    /// no-op (an unmoved click) or a sub-threshold new annotation.
    mutating func pointerUp(at point: CGPoint, shiftConstrained: Bool = false) {
        if cropDrag != nil {
            // The frame edit stays in the live draft — only Enter or a tool switch commits it to
            // Edit History (ADR 0010), so a frame adjustment never pushes its own entry.
            cropDrag = nil
            return
        }
        defer { drag = nil }
        guard let drag else { return }

        switch drag {
        case .creating(let id, let origin):
            let shape = createdShape(from: origin, to: point, constrained: shiftConstrained)
            if isSubThreshold(shape) {
                annotations.removeAll { $0.id == id }
                selection = nil
            } else {
                setShape(id, shape)
                commit()
            }
        case .sketching(let id):
            // A click with no drag — or a stroke that never left its first sample's spacing — has
            // fewer than two points and is discarded like any stray click.
            appendSample(point, toStroke: id)
            if let shape = annotations.first(where: { $0.id == id })?.shape, !isSubThreshold(shape) {
                commit()
            } else {
                annotations.removeAll { $0.id == id }
                selection = nil
            }
        case .moving(let id, _, let original), .adjusting(let id, _, let original):
            // Push only if the geometry actually changed (a plain click should not stack history).
            if annotations.first(where: { $0.id == id })?.shape != original {
                commit()
            }
        }
    }

    // MARK: - Text editing

    /// Update the focused label's string and its measured box. The shell measures the typed text at the
    /// font size and passes the box in image space, so the Core never touches a view or a font.
    mutating func updateEditingText(_ string: String, box: CGRect) {
        guard let id = editingText,
              let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        annotations[index].shape = .text(box, string: string)
    }

    /// Re-open a committed Text annotation for editing (Select/Move double-click). Selects it and
    /// focuses its field; a no-op for a missing or non-text annotation.
    mutating func beginEditingText(_ id: Annotation.ID) {
        guard let annotation = annotations.first(where: { $0.id == id }),
              case .text = annotation.shape else { return }
        selection = id
        editingText = id
    }

    /// Commit the focused label (Esc or click-away). An empty/whitespace box is discarded; otherwise a
    /// real change is pushed to Edit History. The active tool is untouched.
    mutating func commitTextEditing() {
        guard let id = editingText else { return }
        editingText = nil
        guard let index = annotations.firstIndex(where: { $0.id == id }) else { return }

        if isBlank(annotations[index]) {
            // An empty box is never kept. If the label already existed in history (a re-edit cleared
            // it), removing it is an undoable delete; a never-committed draft just disappears.
            let existed = history.current.annotations.contains { $0.id == id }
            annotations.remove(at: index)
            if selection == id { selection = nil }
            if existed { commit() }
        } else if annotations != history.current.annotations {
            // Push the create or the edit; an unchanged re-edit leaves history alone.
            commit()
        }
    }

    private func isBlank(_ annotation: Annotation) -> Bool {
        guard case .text(_, let string) = annotation.shape else { return false }
        return string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Escape Cascade

    /// Cancel the most-local active editor state first: an
    /// in-progress draw, then text editing (which commits the label), then the selection — and report
    /// `nothingActive` when idle so the shell closes the window.
    @discardableResult
    mutating func escape() -> EscapeOutcome {
        if drag != nil {
            cancelDraw()
            return .canceledDraw
        }
        // The in-progress Crop frame reverts to the committed crop ahead of the selection (ADR 0010):
        // a mid-drag frame, or any frame the user nudged off the committed crop, snaps back with no
        // history push — the same discard instinct as an abandoned draw.
        if tool == .crop, cropDrag != nil || cropDraft != (cropRect ?? fullImageBounds) {
            cropDrag = nil
            cropDraft = cropRect ?? fullImageBounds
            return .revertedCrop
        }
        if editingText != nil {
            commitTextEditing()
            return .endedTextEditing
        }
        if selection != nil {
            selection = nil
            return .clearedSelection
        }
        return .nothingActive
    }

    /// Abandon the in-progress gesture without committing: a being-created annotation is removed; a
    /// move/resize/endpoint drag snaps back to its original shape. No history push.
    private mutating func cancelDraw() {
        switch drag {
        case .creating(let id, _), .sketching(let id):
            annotations.removeAll { $0.id == id }
            if selection == id { selection = nil }
        case .moving(let id, _, let original), .adjusting(let id, _, let original):
            setShape(id, original)
        case nil:
            break
        }
        drag = nil
    }

    // MARK: - Crop (ADR 0010)

    /// The full image's bounds in image-pixel space — the content the Crop tool reveals and the frame
    /// clamps to.
    var fullImageBounds: CGRect { CGRect(origin: .zero, size: imageSize) }

    /// The viewport's content bounds: the **crop rect** for every tool, but the **full image** while
    /// the Crop tool is active so the frame can be dragged back outward (ADR 0010). The shell re-fits
    /// the viewport whenever this changes.
    var contentBounds: CGRect {
        tool == .crop ? fullImageBounds : (cropRect ?? fullImageBounds)
    }

    /// The in-progress Crop frame to draw while the Crop tool is active, or `nil` for every other tool.
    var cropFrame: CGRect? { tool == .crop ? cropDraft : nil }

    /// Reset the in-progress Crop frame to the full image (the header's Reset). Commit still waits for
    /// Enter or a tool switch, so Escape can still take the frame back to the committed crop.
    mutating func resetCrop() {
        guard tool == .crop else { return }
        cropDraft = fullImageBounds
        cropDrag = nil
    }

    /// Commit the in-progress Crop frame (Enter, or a tool switch). A frame at or above the ~6 px floor
    /// that differs from the committed crop pushes one history entry; a sub-threshold frame is a no-op
    /// (Enter can't commit it); an unchanged frame pushes nothing. A frame equal to the full image
    /// commits as "no crop" (`nil`).
    mutating func commitCrop() {
        guard tool == .crop, let draft = cropDraft, !isSubThreshold(crop: draft) else { return }
        let committed = draft == fullImageBounds ? nil : draft
        guard committed != cropRect else { return }
        cropRect = committed
        commit()
    }

    private mutating func beginCropGesture(at point: CGPoint, handleRadius: CGFloat) {
        let frame = cropDraft ?? fullImageBounds
        cropDraft = frame
        if let handle = ResizeHandle.hitTestOrder.first(where: {
            within($0.position(in: frame), point, radius: handleRadius)
        }) {
            cropDrag = .resizing(handle: handle, original: frame)
        } else if frame.contains(point) {
            cropDrag = .movingInterior(start: point, original: frame)
        }
    }

    /// The Crop frame produced by the active gesture, clamped to the full image: a handle drag moves
    /// its edge(s) (the dragged point clamped into bounds), an interior drag slides the whole frame
    /// without changing its size.
    private func adjustedCropFrame(_ cropDrag: CropDrag, to point: CGPoint) -> CGRect {
        switch cropDrag {
        case .resizing(let handle, let original):
            return handle.resizing(original, to: clampedToImage(point))
        case .movingInterior(let start, let original):
            let moved = original.offsetBy(dx: point.x - start.x, dy: point.y - start.y)
            return clampedToImage(frame: moved)
        }
    }

    private func isSubThreshold(crop rect: CGRect) -> Bool {
        rect.width < minimumCrop || rect.height < minimumCrop
    }

    private func clampedToImage(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, 0), imageSize.width),
                y: min(max(point.y, 0), imageSize.height))
    }

    /// Slide a fixed-size frame back inside the full image — used for interior drags, where the size
    /// is preserved and only the origin is clamped.
    private func clampedToImage(frame rect: CGRect) -> CGRect {
        let x = min(max(rect.minX, 0), max(imageSize.width - rect.width, 0))
        let y = min(max(rect.minY, 0), max(imageSize.height - rect.height, 0))
        return CGRect(x: x, y: y, width: rect.width, height: rect.height)
    }

    private func within(_ a: CGPoint, _ b: CGPoint, radius: CGFloat) -> Bool {
        abs(a.x - b.x) <= radius && abs(a.y - b.y) <= radius
    }

    // MARK: - Style commands (Session Style Defaults)

    /// The tool whose modifiers the Contextual Modifiers slot shows: the selected object's tool
    /// when something is selected (whatever tool is active), else the active tool — and `nil` with
    /// Select active and nothing selected, when the slot is empty.
    var contextualTool: Tool? {
        if let selected = selectedAnnotation { return Self.tool(for: selected.shape) }
        return tool == .select ? nil : tool
    }

    /// The style the Contextual Modifiers slot displays and edits: the selected object's style when
    /// something is selected, else the active tool's session default — and `nil` with Select active
    /// and nothing selected, when the slot is empty so controls always visibly act on something.
    var contextualStyle: Annotation.Style? {
        if let selected = selectedAnnotation { return selected.style }
        return tool == .select ? nil : styleDefaults.style(for: tool)
    }

    /// Pick a stroke color from the Contextual Modifiers slot — last-used style wins. With an object
    /// selected, the pick recolors that object (an undoable edit) *and* becomes its tool's session
    /// default; with only a tool active it sets that tool's default so the next annotation adopts
    /// it. Undo later reverts the object but never this default.
    mutating func setStrokeColor(_ color: RGBAColor) {
        applyStyle { $0.strokeColor = color }
    }

    /// Pick a stroke width (the discrete control shared by Arrow and Rectangle) — same last-used-wins
    /// semantics as every style command.
    mutating func setStrokeWidth(_ width: CGFloat) {
        applyStyle { $0.strokeWidth = width }
    }

    /// Pick a text size (the Text tool's S/M/L choice).
    mutating func setFontSize(_ size: CGFloat) {
        applyStyle { $0.fontSize = size }
    }

    /// Pick a Rectangle Fill — `nil` is the None option, a real choice with the same last-used-wins
    /// semantics as any color.
    mutating func setFillColor(_ color: RGBAColor?) {
        applyStyle { $0.fillColor = color }
    }

    /// Pick a Number Marker badge size (the Small/Medium/Large choice) — same last-used-wins semantics
    /// as every style command.
    mutating func setMarkerSize(_ size: MarkerSize) {
        applyStyle { $0.markerSize = size }
    }

    /// Pick the Manual Redaction effect (Pixelate/Blur).
    mutating func setRedactionMode(_ mode: RedactionEffect.Mode) {
        applyStyle { $0.redactionMode = mode }
    }

    /// Pick the Manual Redaction hiding power (Light/Medium/Strong).
    mutating func setRedactionStrength(_ strength: RedactionEffect.Strength) {
        applyStyle { $0.redactionStrength = strength }
    }

    /// Apply one Contextual Modifiers pick — the shared last-used-wins semantics behind every style
    /// command. With an object selected, the edit restyles that object (an undoable commit when it
    /// actually changes) *and* becomes its tool's session default; with only a tool active it sets
    /// that tool's default; with Select active and nothing selected the slot is empty, so a no-op.
    private mutating func applyStyle(_ change: (inout Annotation.Style) -> Void) {
        if let selection, let index = annotations.firstIndex(where: { $0.id == selection }) {
            let owner = Self.tool(for: annotations[index].shape)
            var toolDefault = styleDefaults.style(for: owner)
            change(&toolDefault)
            styleDefaults.set(toolDefault, for: owner)

            var restyled = annotations[index].style
            change(&restyled)
            if annotations[index].style != restyled {
                annotations[index].style = restyled
                commit()
            }
        } else if tool != .select {
            var toolDefault = styleDefaults.style(for: tool)
            change(&toolDefault)
            styleDefaults.set(toolDefault, for: tool)
        }
    }

    /// The tool that creates `shape` — the tool whose session default a restyle of that object
    /// updates, whatever tool is active when the pick happens.
    private static func tool(for shape: Annotation.Shape) -> Tool {
        switch shape {
        case .rectangle: return .rectangle
        case .arrow: return .arrow
        case .line: return .line
        case .ellipse: return .ellipse
        case .freehand: return .freehand
        case .text: return .text
        case .number: return .number
        case .redaction: return .redaction
        }
    }

    // MARK: - Delete & history

    /// Delete the selected annotation (Delete/Backspace). No-op when nothing is selected.
    mutating func deleteSelection() {
        guard let selection else { return }
        annotations.removeAll { $0.id == selection }
        self.selection = nil
        commit()
    }

    /// Reverse the last committed mutation — an annotation edit or a crop, which share one timeline via
    /// `EditorDocument` (ADR 0010). Undo after a crop re-expands the image (the shell re-fits the
    /// viewport off the restored content bounds). Selection is dropped if it pointed at an annotation
    /// the undo removed.
    mutating func undo() {
        guard history.canUndo else { return }
        restore(history.undo())
    }

    /// Re-apply the last undone mutation.
    mutating func redo() {
        guard history.canRedo else { return }
        restore(history.redo())
    }

    /// Adopt a restored `EditorDocument` (annotations + crop) and re-open the live Crop frame on it if
    /// the Crop tool is active, so an undo/redo lands on the frame the user is editing.
    private mutating func restore(_ document: EditorDocument) {
        annotations = document.annotations
        cropRect = document.cropRect
        if tool == .crop { cropDraft = cropRect ?? fullImageBounds }
        pruneSelection()
    }

    // MARK: - Private

    private enum Drag {
        case creating(id: Annotation.ID, origin: CGPoint)
        /// Drawing a Freehand stroke: each pointer sample is appended to the live stroke.
        case sketching(id: Annotation.ID)
        case moving(id: Annotation.ID, start: CGPoint, original: Annotation.Shape)
        case adjusting(id: Annotation.ID, handle: AnnotationHandle, original: Annotation.Shape)
    }

    /// An in-progress edit of the Crop frame: dragging one of its eight resize handles, or sliding its
    /// interior. Kept separate from `Drag` because crop edits the frame, not an annotation.
    private enum CropDrag {
        case resizing(handle: ResizeHandle, original: CGRect)
        case movingInterior(start: CGPoint, original: CGRect)
    }

    /// The shape a `creating` drag produces from its origin to the current point, for the active tool,
    /// with the Shift constraints folded in. The arrow tool snaps the head; the rectangle tool squares.
    private func createdShape(from origin: CGPoint, to point: CGPoint, constrained: Bool) -> Annotation.Shape {
        switch tool {
        case .arrow:
            let end = constrained ? AnnotationGeometry.angleSnapped(point, around: origin) : point
            return .arrow(start: origin, end: end)
        case .line:
            let end = constrained ? AnnotationGeometry.angleSnapped(point, around: origin) : point
            return .line(start: origin, end: end)
        case .ellipse:
            let corner = constrained ? AnnotationGeometry.squareCorner(from: origin, to: point) : point
            return .ellipse(Self.standardRect(from: origin, to: corner))
        case .redaction:
            let corner = constrained ? AnnotationGeometry.squareCorner(from: origin, to: point) : point
            return .redaction(Self.standardRect(from: origin, to: corner))
        default:
            let corner = constrained ? AnnotationGeometry.squareCorner(from: origin, to: point) : point
            return .rectangle(Self.standardRect(from: origin, to: corner))
        }
    }

    /// Whether a freshly drawn shape is too small to keep — a stray click rather than an annotation.
    private func isSubThreshold(_ shape: Annotation.Shape) -> Bool {
        switch shape {
        case .rectangle(let rect), .redaction(let rect), .ellipse(let rect):
            return rect.width < minimumNewObject || rect.height < minimumNewObject
        case .arrow(let start, let end), .line(let start, let end):
            return AnnotationGeometry.distance(from: start, to: end) < minimumNewObject
        case .freehand(let points):
            // Samples are kept only `Freehand.minimumSpacing` apart, so two points are two distinct
            // ones: anything less is a click, not a stroke.
            return points.count < 2
        case .text, .number:
            // Text and Number Markers are placed by click, never by a `creating` drag, so this path
            // is unreachable for them.
            return false
        }
    }

    /// Add a pointer sample to the Freehand stroke `id` (dropped when too close to the last one).
    private mutating func appendSample(_ point: CGPoint, toStroke id: Annotation.ID) {
        guard let index = annotations.firstIndex(where: { $0.id == id }),
              case .freehand(let points) = annotations[index].shape else { return }
        annotations[index].shape = .freehand(points: Freehand.appending(point, to: points))
    }

    private mutating func setShape(_ id: Annotation.ID, _ shape: Annotation.Shape) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        annotations[index].shape = shape
    }

    private mutating func commit() {
        history.push(document)
    }

    /// The current undoable snapshot — the annotation collection plus the committed crop rect.
    var document: EditorDocument {
        EditorDocument(annotations: annotations, cropRect: cropRect)
    }

    private mutating func pruneSelection() {
        if let selection, !annotations.contains(where: { $0.id == selection }) {
            self.selection = nil
        }
    }

    private static func standardRect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y),
               width: abs(b.x - a.x), height: abs(b.y - a.y))
    }
}

/// The editor's undoable snapshot (ADR 0010): the ordered annotation collection plus the single
/// non-destructive **Crop** rect, so a crop change and an annotation edit share one Edit History
/// timeline. `cropRect == nil` is the uncropped full image; a value is a frame in image-pixel space
/// (ADR 0007) over the retained full screenshot — annotations keep their coordinates and are merely
/// clipped to it for display and export, never culled.
struct EditorDocument: Equatable {
    var annotations: [Annotation] = []
    var cropRect: CGRect?
}

/// **Session Style Defaults**: one style per tool, starting from the Default
/// Annotation Style and updated by every style pick for the current app session only. Stored
/// sparsely — a tool the user never restyled reads the pristine default.
struct SessionStyleDefaults: Equatable {
    private var byTool: [EditorState.Tool: Annotation.Style] = [:]

    /// The style a new annotation of `tool` adopts. A tool the user never restyled reads its pristine
    /// base default — the orange-red Default Annotation Style, except Number, whose badge needs a fill
    /// the shared default doesn't carry.
    func style(for tool: EditorState.Tool) -> Annotation.Style {
        byTool[tool] ?? (tool == .number ? .numberDefault : .default)
    }

    mutating func set(_ style: Annotation.Style, for tool: EditorState.Tool) {
        byTool[tool] = style
    }
}
