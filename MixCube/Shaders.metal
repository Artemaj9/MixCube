#include <metal_stdlib>
using namespace metal;

struct Vertex {
    float3 position;
    float3 color;
};

struct Uniforms {
    float4x4 mvp;
    float2 viewport;
    float lineWidth;
    float pointSize;
};

struct VertexOut {
    float4 position [[position]];
    float3 color;
    float pointSize [[point_size]];
};

vertex VertexOut basicVertex(uint id [[vertex_id]],
                             const device Vertex *vertices [[buffer(0)]],
                             constant Uniforms &uniforms [[buffer(1)]]) {
    Vertex v = vertices[id];
    VertexOut out;
    out.position = uniforms.mvp * float4(v.position, 1);
    out.color = v.color;
    out.pointSize = uniforms.pointSize;
    return out;
}

fragment float4 flatFragment(VertexOut in [[stage_in]]) {
    return float4(in.color, 1);
}

fragment float4 pointFragment(VertexOut in [[stage_in]], float2 coord [[point_coord]]) {
    float r = length(coord - 0.5) * 2;
    if (r > 1) discard_fragment();
    return r > 0.72 ? float4(1) : float4(in.color, 1);
}

vertex VertexOut thickVertex(uint vid [[vertex_id]],
                             uint iid [[instance_id]],
                             const device Vertex *vertices [[buffer(0)]],
                             constant Uniforms &uniforms [[buffer(1)]]) {
    Vertex a = vertices[iid];
    Vertex b = vertices[iid + 1];
    float4 pa = uniforms.mvp * float4(a.position, 1);
    float4 pb = uniforms.mvp * float4(b.position, 1);

    float2 half_size = uniforms.viewport * 0.5;
    float2 sa = pa.xy / pa.w * half_size;
    float2 sb = pb.xy / pb.w * half_size;

    float2 d = sb - sa;
    float2 dir = length(d) > 1e-4 ? normalize(d) : float2(1, 0);
    float2 normal = float2(-dir.y, dir.x);

    bool atB = vid >= 2;
    float side = (vid % 2 == 0) ? -1.0 : 1.0;
    float2 offset = normal * side * uniforms.lineWidth * 0.5;

    VertexOut out;
    out.position = atB ? pb : pa;
    out.position.xy += offset / half_size * out.position.w;
    out.color = atB ? b.color : a.color;
    out.pointSize = 1;
    return out;
}
