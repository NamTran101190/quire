import PencilKit
import SwiftUI
import TutorCore

/// Holds the live canvas so toolbar buttons (Undo) can reach it.
@MainActor final class CanvasController {
    weak var canvas: PKCanvasView?
    func undo() { canvas?.undoManager?.undo() }
}

/// PencilKit can skip drawing strokes assigned before the view has a size. Re-assign once laid out.
final class PaperCanvasView: PKCanvasView {
    var isReassigning = false
    private var laidOutSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != laidOutSize, bounds.width > 0 else { return }
        laidOutSize = bounds.size
        guard !drawing.strokes.isEmpty else { return }
        let current = drawing
        isReassigning = true
        drawing = PKDrawing()
        drawing = current
        isReassigning = false
    }
}

/// Apple Pencil writing surface. Pencil writes; fingers pass through to the scroll view
/// around the paper unless finger drawing is on in Settings.
struct PencilCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    var allowFinger: Bool
    var controller: CanvasController?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PaperCanvasView()
        canvas.delegate = context.coordinator
        canvas.drawing = drawing
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
        canvas.drawingPolicy = allowFinger ? .anyInput : .pencilOnly
        let picker = context.coordinator.toolPicker
        picker.setVisible(true, forFirstResponder: canvas)
        picker.addObserver(canvas)
        controller?.canvas = canvas
        DispatchQueue.main.async { canvas.becomeFirstResponder() }
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        canvas.drawingPolicy = allowFinger ? .anyInput : .pencilOnly
        if canvas.drawing != drawing { canvas.drawing = drawing }
        controller?.canvas = canvas
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PencilCanvas
        let toolPicker = PKToolPicker()
        init(_ parent: PencilCanvas) { self.parent = parent }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            if (canvasView as? PaperCanvasView)?.isReassigning == true { return }
            parent.drawing = canvasView.drawing
        }
    }
}

extension PKDrawing {
    /// Black ink on white, cropped to the writing, sized for the vision model
    /// (long edge at most 1568 px). Rendered in light mode so dark-mode ink isn't white.
    func pngForGrading(in area: CGRect? = nil) -> Data? {
        let ink = area.map { a in PKDrawing(strokes: strokes.filter { a.intersects($0.renderBounds) }) } ?? self
        guard !ink.bounds.isEmpty else { return nil }
        let rect = ink.bounds.insetBy(dx: -24, dy: -24)
        let scale = min(2, 1568 / max(rect.width, rect.height))
        var image = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = ink.image(from: rect, scale: scale)
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: rect.size, format: format).pngData { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: rect.size))
            image.draw(in: CGRect(origin: .zero, size: rect.size))
        }
    }

    /// The vertical extent of each written line inside `area`, top to bottom.
    func lineBands(in area: CGRect) -> [ClosedRange<Double>] {
        let bands = strokes.map(\.renderBounds).filter { area.intersects($0) }.map { Double($0.minY)...Double($0.maxY) }
        return InkLines.group(bands)
    }
}
