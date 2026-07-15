import AppKit
import ScreenCaptureKit

public enum CaptureError: LocalizedError {
    case noScreen
    case noPermission
    case encodingFailed

    public var errorDescription: String? {
        switch self {
        case .noScreen:
            return "หาจอที่บริเวณที่เลือกอยู่ไม่เจอ"
        case .noPermission:
            return "Plae ยังไม่ได้รับสิทธิ์บันทึกหน้าจอ (Screen Recording)"
        case .encodingFailed:
            return "แปลงภาพเป็น PNG ไม่สำเร็จ"
        }
    }
}

@MainActor
public final class ScreenCapturer {
    public init() {}

    /// จับภาพบริเวณ rect (พิกัด global AppKit) คืนเป็น PNG data
    public func capture(globalRect: CGRect) async throws -> Data {
        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(globalRect) }),
              let displayID = screen.deviceDescription[
                  NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        else { throw CaptureError.noScreen }

        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: true)
        } catch {
            // SCShareableContent จะ throw เมื่อไม่มีสิทธิ์ Screen Recording
            throw CaptureError.noPermission
        }
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw CaptureError.noScreen
        }

        // AppKit origin ล่างซ้าย → ScreenCaptureKit origin บนซ้าย (relative กับจอ)
        let sf = screen.frame
        let sourceRect = CGRect(
            x: globalRect.minX - sf.minX,
            y: sf.maxY - globalRect.maxY,
            width: globalRect.width,
            height: globalRect.height)

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.sourceRect = sourceRect
        let scale = screen.backingScaleFactor
        config.width = Int(globalRect.width * scale)
        config.height = Int(globalRect.height * scale)
        config.showsCursor = false

        let cgImage = try await SCScreenshotManager.captureImage(
            contentFilter: filter, configuration: config)
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw CaptureError.encodingFailed
        }
        return png
    }
}
