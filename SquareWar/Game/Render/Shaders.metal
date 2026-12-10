//
//  Shaders.metal
//  Square War
//
//  Created by David Arsénio Martins.
//

#include <metal_stdlib>
using namespace metal;

struct Uniforms {
    float4x4 viewProj;
    float4x4 invViewProj;
    float4 camPos;      // xyz camera, w time
    float4 horizon;     // rgb horizon / fog colour, w fog start
    float4 zenith;      // rgb zenith colour, w fog end
    float4 sunDir;      // xyz sun direction, w ambient occlusion strength
    float4 sunColor;    // rgb sun colour, w ambient
    float4 params;      // x cloudiness, y exposure, z night vision, w directional strength
};

struct WorldVertex {
    packed_float3 position;
    packed_float2 uv;
    uchar4 a;   // layer, normal, ao, flags
    uchar4 b;   // sky, lamp, -, -
};

struct WorldOut {
    float4 position [[position]];
    float3 worldPos;
    float2 uv;
    float ao;
    float sky;
    float lamp;
    float shade;
    float3 normal;
    uint layer [[flat]];
    uint flags [[flat]];
};

constant float3 faceNormals[6] = {
    float3(1, 0, 0), float3(-1, 0, 0), float3(0, 1, 0), float3(0, -1, 0), float3(0, 0, 1), float3(0, 0, -1)
};
constant float aoCurve[4] = { 0.38, 0.6, 0.8, 1.0 };

static float luma(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }

/// Fog takes the sky's colour, warmer and brighter when looking towards the sun, like the sky behind it.
static float3 applyFog(float3 color, float3 worldPos, constant Uniforms& u) {
    float3 toPoint = worldPos - u.camPos.xyz;
    float dist = length(toPoint);
    float fog = smoothstep(u.horizon.w, u.zenith.w, dist);
    float sunward = pow(saturate(dot(toPoint / max(dist, 0.001), normalize(u.sunDir.xyz))), 6.0);
    float3 fogColor = u.horizon.rgb + u.sunColor.rgb * sunward * 0.12;
    return mix(color, fogColor, fog);
}

/// Soft light from the whole sky: faces turned up take the zenith's tint, faces turned down a warm bounce
/// from the ground. Both are normalised so only the colour changes, not the brightness.
static float3 hemisphere(float3 n, constant Uniforms& u) {
    float3 skyTint = u.zenith.rgb / max(luma(u.zenith.rgb), 0.04);
    float3 groundTint = u.horizon.rgb * float3(1.08, 0.98, 0.86);
    groundTint /= max(luma(groundTint), 0.04);
    float3 tint = mix(groundTint, skyTint, saturate(n.y * 0.5 + 0.5));
    return mix(float3(1.0), min(tint, float3(2.0)), 0.35);
}

/// Gentle highlight roll-off: values under the knee are untouched, brighter ones bend towards white
/// instead of clipping, so lamps, the sun and muzzle flashes keep their colour.
static float3 toneMap(float3 c) {
    const float knee = 0.78;
    float3 over = max(c - knee, 0.0);
    float3 rolled = knee + over / (1.0 + over / (1.0 - knee));
    float3 mapped = select(c, rolled, c > knee);
    // A touch more saturation, the pixel-art palette reads better with it.
    float l = luma(mapped);
    return max(mix(float3(l), mapped, 1.06), 0.0);
}

static float3 nightVision(float3 color, constant Uniforms& u) {
    if (u.params.z <= 0.0) { return color; }
    float l = dot(color, float3(0.3, 0.59, 0.11));
    float3 nv = float3(0.25, 1.0, 0.3) * (pow(l, 0.55) * 1.6 + 0.04);
    return mix(color, nv, u.params.z);
}

static float faceLight(float3 n, constant Uniforms& u) {
    float diffuse = max(dot(n, normalize(u.sunDir.xyz)), 0.0);
    float base = 0.62 + 0.18 * n.y - 0.08 * abs(n.x);
    return mix(1.0, base + diffuse * 0.42, u.params.w);
}

vertex WorldOut world_vertex(uint vid [[vertex_id]],
                             const device WorldVertex* vertices [[buffer(0)]],
                             constant Uniforms& u [[buffer(1)]]) {
    WorldVertex v = vertices[vid];
    WorldOut out;
    float3 p = float3(v.position);
    out.position = u.viewProj * float4(p, 1.0);
    out.worldPos = p;
    out.uv = float2(v.uv);
    out.layer = v.a.x;
    out.ao = aoCurve[min(uint(v.a.z), 3u)];
    out.flags = v.a.w;
    out.sky = float(v.b.x) / 255.0;
    out.lamp = float(v.b.y) / 255.0;
    out.normal = faceNormals[min(uint(v.a.y), 5u)];
    out.shade = faceLight(out.normal, u);
    return out;
}

fragment float4 world_fragment(WorldOut in [[stage_in]],
                               texture2d_array<float> atlas [[texture(0)]],
                               sampler smp [[sampler(0)]],
                               constant Uniforms& u [[buffer(1)]]) {
    float4 tex = atlas.sample(smp, in.uv, in.layer);
    if ((in.flags & 2u) != 0u && tex.a < 0.5) { discard_fragment(); }
    float3 color;
    if ((in.flags & 1u) != 0u) {
        color = tex.rgb * 1.8;
    } else {
        float ao = mix(1.0, in.ao, u.sunDir.w);
        float sky = pow(in.sky, 1.5);
        float3 sunLight = u.sunColor.rgb * sky * in.shade + u.sunColor.w * 0.18 * sky * hemisphere(in.normal, u);
        float3 lampLight = float3(1.0, 0.78, 0.5) * pow(in.lamp, 1.7) * 1.35;
        float3 light = max(sunLight, lampLight) + float3(0.035, 0.035, 0.05);
        color = tex.rgb * light * ao;
    }
    color *= u.params.y;
    color = nightVision(color, u);
    color = applyFog(color, in.worldPos, u);
    return float4(toneMap(color), tex.a);
}

// MARK: - Sky

struct SkyOut {
    float4 position [[position]];
    float2 ndc;
};

vertex SkyOut sky_vertex(uint vid [[vertex_id]]) {
    float2 p = float2((vid << 1) & 2, vid & 2) * 2.0 - 1.0;
    SkyOut out;
    out.position = float4(p, 1.0, 1.0);
    out.ndc = p;
    return out;
}

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float valueNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i), b = hash21(i + float2(1, 0)), c = hash21(i + float2(0, 1)), d = hash21(i + float2(1, 1));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

fragment float4 sky_fragment(SkyOut in [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    float4 far = u.invViewProj * float4(in.ndc, 1.0, 1.0);
    float3 dir = normalize(far.xyz / far.w - u.camPos.xyz);
    float h = dir.y;
    float3 color = mix(u.horizon.rgb, u.zenith.rgb, pow(saturate(h), 0.55));
    color = mix(color, u.horizon.rgb * 0.82, saturate(-h * 3.0));

    float3 sd = normalize(u.sunDir.xyz);
    float d = dot(dir, sd);
    color += u.sunColor.rgb * (pow(saturate(d), 48.0) * 0.45 + pow(saturate(d), 6.0) * 0.12);
    if (d > 0.0) {
        float3 right = normalize(cross(sd, float3(0, 1, 0)));
        float3 up = cross(right, sd);
        float2 q = float2(dot(dir, right), dot(dir, up)) / d;
        float box = max(abs(q.x), abs(q.y));
        if (box < 0.055) { color = mix(color, float3(1.0, 0.97, 0.88) * 2.2, 1.0); }
        else if (box < 0.075) { color = mix(color, u.sunColor.rgb * 1.4, 0.6); }
    }

    float cloudiness = u.params.x;
    if (h > 0.02 && cloudiness > 0.0) {
        float height = 140.0;
        float t = (height - u.camPos.y) / h;
        float2 world = u.camPos.xz + dir.xz * t;
        float2 drift = float2(u.camPos.w * 1.6, u.camPos.w * 0.4);
        float2 cell = floor((world + drift) / 12.0);
        float n = valueNoise(cell * 0.18) * 0.7 + valueNoise(cell * 0.5 + 7.0) * 0.3;
        if (n > 1.0 - cloudiness * 0.75) {
            float fade = saturate(1.0 - t / 1600.0);
            float edge = hash21(cell + 3.1) * 0.08;
            float3 cloud = mix(float3(1.0, 0.99, 0.97), u.horizon.rgb, 0.18) * (0.95 + edge);
            color = mix(color, cloud, 0.88 * fade);
        }
    }
    color *= u.params.y;
    color = nightVision(color, u);
    return float4(toneMap(color), 1.0);
}

// MARK: - Instanced cubes (entities, particles, decals, weapon in hand)

struct CubeInstance {
    float4x4 model;
    float4 color;
    float4 params;   // x light, y emissive, z texture layer (< 0 none), w fog (1 = apply)
};

struct CubeOut {
    float4 position [[position]];
    float3 worldPos;
    float3 normal;
    float2 uv;
    float4 color;
    float4 params;
};

constant float3 cubeCorners[8] = {
    float3(-0.5, -0.5, -0.5), float3(0.5, -0.5, -0.5), float3(0.5, 0.5, -0.5), float3(-0.5, 0.5, -0.5),
    float3(-0.5, -0.5, 0.5), float3(0.5, -0.5, 0.5), float3(0.5, 0.5, 0.5), float3(-0.5, 0.5, 0.5)
};
constant uint cubeIndices[36] = {
    1, 2, 6, 1, 6, 5,   // +X
    4, 7, 3, 4, 3, 0,   // -X
    3, 7, 6, 3, 6, 2,   // +Y
    4, 0, 1, 4, 1, 5,   // -Y
    5, 6, 7, 5, 7, 4,   // +Z
    0, 3, 2, 0, 2, 1    // -Z
};
constant float2 quadUV[6] = { float2(0, 1), float2(0, 0), float2(1, 0), float2(0, 1), float2(1, 0), float2(1, 1) };

vertex CubeOut cube_vertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                           const device CubeInstance* instances [[buffer(0)]],
                           constant Uniforms& u [[buffer(1)]]) {
    CubeInstance inst = instances[iid];
    uint face = vid / 6;
    float3 local = cubeCorners[cubeIndices[vid]];
    float4 world = inst.model * float4(local, 1.0);
    CubeOut out;
    out.position = u.viewProj * world;
    out.worldPos = world.xyz;
    out.normal = normalize((inst.model * float4(faceNormals[face], 0.0)).xyz);
    out.uv = quadUV[vid % 6];
    out.color = inst.color;
    out.params = inst.params;
    return out;
}

fragment float4 cube_fragment(CubeOut in [[stage_in]],
                              texture2d_array<float> atlas [[texture(0)]],
                              sampler smp [[sampler(0)]],
                              constant Uniforms& u [[buffer(1)]]) {
    float4 base = in.color;
    if (in.params.z >= 0.0) {
        float4 tex = atlas.sample(smp, in.uv, uint(in.params.z));
        base = float4(base.rgb * tex.rgb, base.a * tex.a);
    }
    float3 color;
    if (in.params.y > 0.5) {
        color = base.rgb * 1.6;
    } else {
        float diffuse = max(dot(in.normal, normalize(u.sunDir.xyz)), 0.0);
        float shade = 0.58 + 0.2 * in.normal.y + diffuse * 0.4;
        color = base.rgb * shade * in.params.x * mix(float3(1.0), hemisphere(in.normal, u), 0.6);
    }
    color *= u.params.y;
    color = nightVision(color, u);
    if (in.params.w > 0.5) { color = applyFog(color, in.worldPos, u); }
    return float4(toneMap(color), base.a);
}
