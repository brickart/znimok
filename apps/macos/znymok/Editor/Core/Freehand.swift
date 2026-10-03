import CoreGraphics
import Foundation

/// The pure geometry of a **Freehand** stroke (CONTEXT.md): how a drag's samples are kept, how the
/// stored points are smoothed, how a point hits the stroke, and how a bounding-box resize scales it.
/// View-free Core (ADR 0004), every point in image pixels (ADR 0007).
///
/// The stored points are the drag's samples. Everything drawn or hit-tested goes through
/// `smoothed(_:)` first — the uniform Catmull-Rom curve through them — so the Hand-Drawn Style
/// roughness (`RoughStroke`, ADR 0012) is applied to the smoothed path and never to raw samples,
/// and hand tremor and stylistic jitter never compound into mush.
enum Freehand {

    /// A dragged sample closer than this (in image pixels) to the last kept point is dropped, so a
    /// slow drag does not pile up sub-pixel tremor, and a click without a real drag keeps only its
    /// press point — fewer than two points, which is never committed.
    static let minimumSpacing: CGFloat = 2

    /// Points the smoothed path has per span between two stored points: the stored point and
    /// `subdivisions - 1` points along the Catmull-Rom curve after it. Fixed, whatever the span's
    /// length, so the smoothed path — and the random draws its roughening consumes — has the same
    /// number of points however the stroke is moved or resized (ADR 0012: resizing deforms, never
    /// re-rolls).
    static let subdivisions = 4

    // MARK: - Sampling

    /// `points` with `sample` appended, unless it lies within `minimumSpacing` of the last kept
    /// point. The first sample is always kept.
    static func appending(_ sample: CGPoint, to points: [CGPoint]) -> [CGPoint] {
        guard let last = points.last else { return [sample] }
        guard AnnotationGeometry.distance(from: last, to: sample) >= minimumSpacing else { return points }
        return points + [sample]
    }

    // MARK: - Smoothing

    /// The smoothed path through `points`: the uniform Catmull-Rom curve `RoughStroke.catmullRom`
    /// builds through them, sampled `subdivisions` times per span. Every stored point is on it
    /// exactly (emitted untouched), in order, with the curve's own points between them. Fewer than
    /// two points have no curve and are returned as they are.
    static func smoothed(_ points: [CGPoint]) -> [CGPoint] {
        guard var start = points.first, points.count > 1 else { return points }
        var smoothed = [start]
        smoothed.reserveCapacity((points.count - 1) * subdivisions + 1)
        for segment in RoughStroke.catmullRom(through: points, closed: false) {
            guard case .cubic(let control1, let control2, let end) = segment else { continue }
            let span = RoughStroke.Edge(start: start, control1: control1, control2: control2, end: end)
            for step in 1..<subdivisions {
                smoothed.append(span.point(at: CGFloat(step) / CGFloat(subdivisions)))
            }
            smoothed.append(end)
            start = end
        }
        return smoothed
    }

    // MARK: - Hit testing

    /// The shortest distance from `point` to the stroke through `points`, measured to the segments
    /// of its smoothed path — the ideal geometry, never the rough paint (ADR 0012). A one-point
    /// stroke is its point; an empty one is infinitely far.
    static func distance(from point: CGPoint, toStroke points: [CGPoint]) -> CGFloat {
        let path = smoothed(points)
        guard let first = path.first else { return .infinity }
        guard path.count > 1 else { return AnnotationGeometry.distance(from: point, to: first) }
        var nearest = CGFloat.infinity
        for index in 1..<path.count {
            nearest = min(nearest,
                          AnnotationGeometry.distance(from: point, toSegment: path[index - 1], path[index]))
        }
        return nearest
    }

    // MARK: - Bounding box and resize

    /// The axis-aligned box spanning every stored point — the box a Freehand stroke is selected,
    /// outlined and resized by. `.zero` for no points.
    static func boundingRect(of points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return .zero }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in points.dropFirst() {
            minX = min(minX, point.x); maxX = max(maxX, point.x)
            minY = min(minY, point.y); maxY = max(maxY, point.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Every point mapped from the box `from` into the box `to`, keeping its relative position — the
    /// bounding-box resize that scales the whole stroke. An axis along which `from` is flat has
    /// nothing to scale, so the points keep their offset from the box's edge along it.
    static func scaled(_ points: [CGPoint], from: CGRect, to: CGRect) -> [CGPoint] {
        func map(_ value: CGFloat, _ fromMin: CGFloat, _ fromSize: CGFloat,
                 _ toMin: CGFloat, _ toSize: CGFloat) -> CGFloat {
            fromSize > 0 ? toMin + (value - fromMin) * toSize / fromSize : toMin + (value - fromMin)
        }
        return points.map { point in
            CGPoint(x: map(point.x, from.minX, from.width, to.minX, to.width),
                    y: map(point.y, from.minY, from.height, to.minY, to.height))
        }
    }
}
