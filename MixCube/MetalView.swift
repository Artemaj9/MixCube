import SwiftUI
import MetalKit

final class CameraView: MTKView {

    private var renderer: Renderer? { delegate as? Renderer }

    override func mouseDragged(with event: NSEvent) {
        let d = SIMD2<Float>(Float(event.deltaX), Float(event.deltaY))
        if event.modifierFlags.contains(.option) {
            renderer?.camera.pan(d, viewHeight: Float(bounds.height))
        } else {
            renderer?.camera.orbit(d)
        }
        needsDisplay = true
    }

    override func rightMouseDragged(with event: NSEvent) {
        let d = SIMD2<Float>(Float(event.deltaX), Float(event.deltaY))
        renderer?.camera.pan(d, viewHeight: Float(bounds.height))
        needsDisplay = true
    }

    override func scrollWheel(with event: NSEvent) {
        renderer?.camera.zoom(exp(-Float(event.scrollingDeltaY) * 0.01))
        needsDisplay = true
    }

    override func magnify(with event: NSEvent) {
        renderer?.camera.zoom(1 - Float(event.magnification))
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            renderer?.camera = Camera()
            needsDisplay = true
        }
    }
}

struct MetalView: NSViewRepresentable {

    var settings: Settings

    func makeCoordinator() -> Renderer {
        Renderer()
    }

    func makeNSView(context: Context) -> MTKView {
        let renderer = context.coordinator

        let view = CameraView()
        view.device = renderer.device
        view.colorPixelFormat = renderer.pixelFormat
        view.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        view.sampleCount = renderer.sampleCount
        view.clearColor = MTLClearColor(red: 0.17, green: 0.17, blue: 0.19, alpha: 1)
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        view.delegate = renderer
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.settings = settings
        view.needsDisplay = true
    }
}
