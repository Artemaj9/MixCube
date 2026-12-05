import MetalKit

struct Vertex {
    var position: SIMD3<Float>
    var color: SIMD3<Float>
}

struct Uniforms {
    var mvp: float4x4
    var viewport = SIMD2<Float>(1, 1)
    var lineWidth: Float = 1
    var pointSize: Float = 1
}

final class Renderer: NSObject, MTKViewDelegate {

    let device: MTLDevice
    let queue: MTLCommandQueue
    let pixelFormat = MTLPixelFormat.bgra8Unorm
    let sampleCount = 4

    let linePipeline: MTLRenderPipelineState
    let pointPipeline: MTLRenderPipelineState
    let thickPipeline: MTLRenderPipelineState
    let cubeBuffer: MTLBuffer

    var camera = Camera()

    var settings = Settings() {
        didSet { if settings != oldValue { rebuild() } }
    }

    let segments = 64
    var modes: [MixMode] = []
    var curveBuffer: MTLBuffer?
    var pointBuffer: MTLBuffer?
    var stripBuffer: MTLBuffer?

    override init() {
        device = MTLCreateSystemDefaultDevice()!
        queue = device.makeCommandQueue()!

        let library = device.makeDefaultLibrary()!
        linePipeline = Renderer.makePipeline(device, library, "basicVertex", "flatFragment", pixelFormat, sampleCount)
        pointPipeline = Renderer.makePipeline(device, library, "basicVertex", "pointFragment", pixelFormat, sampleCount)
        thickPipeline = Renderer.makePipeline(device, library, "thickVertex", "flatFragment", pixelFormat, sampleCount)

        let cube = Renderer.cubeEdges()
        cubeBuffer = device.makeBuffer(bytes: cube, length: cube.count * MemoryLayout<Vertex>.stride)!

        super.init()
        rebuild()
    }

    static func makePipeline(_ device: MTLDevice, _ library: MTLLibrary,
                             _ vertex: String, _ fragment: String,
                             _ pixelFormat: MTLPixelFormat, _ sampleCount: Int) -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: vertex)
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
        descriptor.colorAttachments[0].pixelFormat = pixelFormat
        descriptor.rasterSampleCount = sampleCount
        return try! device.makeRenderPipelineState(descriptor: descriptor)
    }

    static func cubeEdges() -> [Vertex] {
        var vertices: [Vertex] = []
        for i in 0..<8 {
            let p = SIMD3<Float>(Float(i & 1), Float((i >> 1) & 1), Float((i >> 2) & 1))
            for axis in 0..<3 where p[axis] == 0 {
                var q = p
                q[axis] = 1
                vertices.append(Vertex(position: p, color: p))
                vertices.append(Vertex(position: q, color: q))
            }
        }
        return vertices
    }

    private func makeBuffer(_ vertices: [Vertex]) -> MTLBuffer? {
        vertices.isEmpty ? nil : device.makeBuffer(bytes: vertices, length: vertices.count * MemoryLayout<Vertex>.stride)
    }

    private func rebuild() {
        let a = settings.colorA.rgb, b = settings.colorB.rgb
        modes = settings.activeModes

        var curves: [Vertex] = []
        var points = [Vertex(position: settings.place(a), color: a),
                      Vertex(position: settings.place(b), color: b)]
        var strips: [Vertex] = []

        for (row, mode) in modes.enumerated() {
            let top = 1 - 2 * Float(row) / Float(modes.count)
            let bottom = 1 - 2 * (Float(row) + 0.9) / Float(modes.count)
            for i in 0...segments {
                let t = Float(i) / Float(segments)
                let c = mixColors(a, b, t, mode)
                let lineColor = settings.ownColor ? c : mode.lineColor
                curves.append(Vertex(position: settings.place(c), color: lineColor))
                let x = t * 2 - 1
                strips.append(Vertex(position: [x, top, 0], color: c))
                strips.append(Vertex(position: [x, bottom, 0], color: c))
            }
            let m = mixColors(a, b, settings.t, mode)
            points.append(Vertex(position: settings.place(m), color: m))
        }

        curveBuffer = makeBuffer(curves)
        pointBuffer = makeBuffer(points)
        stripBuffer = makeBuffer(strips)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { }

    func draw(in view: MTKView) {
        guard let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass)
        else { return }

        let width = Float(view.drawableSize.width)
        let height = Float(view.drawableSize.height)
        let scale = height / Float(view.bounds.height)
        let stripsHeight = Float(modes.count) * Float(Layout.stripHeight) * scale
        let cubeHeight = height - stripsHeight

        encoder.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(width), height: Double(cubeHeight), znear: 0, zfar: 1))

        var uniforms = Uniforms(mvp: camera.matrix(aspect: width / cubeHeight))
        uniforms.viewport = [width, cubeHeight]
        uniforms.lineWidth = 3 * scale
        encoder.setRenderPipelineState(linePipeline)
        encoder.setVertexBuffer(cubeBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: 24)

        if let curveBuffer {
            encoder.setRenderPipelineState(thickPipeline)
            encoder.setVertexBuffer(curveBuffer, offset: 0, index: 0)
            for row in 0..<modes.count {
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4,
                                       instanceCount: segments, baseInstance: row * (segments + 1))
            }
        }

        if let pointBuffer {
            encoder.setRenderPipelineState(pointPipeline)
            encoder.setVertexBuffer(pointBuffer, offset: 0, index: 0)
            uniforms.pointSize = 14 * scale
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: 2)
            if !modes.isEmpty {
                uniforms.pointSize = 9 * scale
                encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
                encoder.drawPrimitives(type: .point, vertexStart: 2, vertexCount: modes.count)
            }
        }

        if let stripBuffer {
            encoder.setViewport(MTLViewport(originX: 0, originY: Double(cubeHeight), width: Double(width), height: Double(stripsHeight), znear: 0, zfar: 1))
            uniforms.mvp = matrix_identity_float4x4
            encoder.setRenderPipelineState(linePipeline)
            encoder.setVertexBuffer(stripBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            for row in 0..<modes.count {
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: row * 2 * (segments + 1), vertexCount: 2 * (segments + 1))
            }
        }

        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }
}
