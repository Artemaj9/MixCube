import simd

struct Camera {
    var yaw: Float = -0.55
    var pitch: Float = 0.38
    var distance: Float = 3.1
    var target = SIMD3<Float>(0.5, 0.5, 0.5)
    let fov: Float = 0.7

    var eye: SIMD3<Float> {
        target + distance * SIMD3<Float>(cos(pitch) * sin(yaw), sin(pitch), -cos(pitch) * cos(yaw))
    }

    func matrix(aspect: Float) -> float4x4 {
        perspective(fovY: fov, aspect: aspect, near: 0.1, far: 50)
            * lookAt(eye: eye, target: target, up: [0, 1, 0])
    }

    mutating func orbit(_ d: SIMD2<Float>) {
        yaw -= d.x * 0.01
        pitch = min(max(pitch + d.y * 0.01, -1.5), 1.5)
    }

    mutating func zoom(_ factor: Float) {
        distance = min(max(distance * factor, 1.5), 20)
    }

    mutating func pan(_ d: SIMD2<Float>, viewHeight: Float) {
        let forward = normalize(target - eye)
        let right = normalize(cross([0, 1, 0], forward))
        let up = cross(forward, right)
        let unitsPerPoint = 2 * tan(fov / 2) * distance / viewHeight
        target += (-d.x * right + d.y * up) * unitsPerPoint
    }
}
