import Foundation

@MainActor
final class ScreenshotViewModel: ObservableObject {
    private let service = ScreenshotService()
}
