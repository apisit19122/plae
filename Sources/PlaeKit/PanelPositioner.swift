import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public enum PanelPositioner {
    /// คืนตำแหน่ง origin ของ panel (พิกัด AppKit: origin ล่างซ้าย)
    public static func origin(
        selection: CGRect,
        panelSize: CGSize,
        screenVisibleFrame vf: CGRect,
        gap: CGFloat = 8
    ) -> CGPoint {
        var y = selection.minY - gap - panelSize.height
        if y < vf.minY {
            y = selection.maxY + gap
        }
        let x = min(max(selection.minX, vf.minX), vf.maxX - panelSize.width)
        return CGPoint(x: x, y: y)
    }
}
