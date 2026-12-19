#pragma once

#include "Packages/com.unity.render-pipelines.core/ShaderLibrary/Shadow/ShadowSamplingTent.hlsl"

sampler2D _PerObjShadowMap;
float4 _PerObjShadowMap_TexelSize;
float4x4 _PerObjM_V;
float4x4 _PerObjM_P;
float4x4 _PerObjM_VP;
float _PerObjShadowDepthBias;
float _PerObjShadowSlopeBias;
float _PerObjShadowLightRadius; // PCSS 用（当前 PCF 路径不会用到，声明出来避免未定义标识符）

#define LIGHT_FRUSTUM_NEAR_PLANE 0.1

#define BLOCKER_SEARCH_NUM_SAMPLES 64

#define NUM_SAMPLES 64
#define NUM_RINGS 10

#define PCF_NUM_SAMPLES NUM_SAMPLES

float rand_1to1(float x) {
    // -1 -1
    return frac(sin(x) * 10000.0);
}

float rand_2to1(float2 uv) {
    // 0 - 1
    const float a = 12.9898, b = 78.233, c = 43758.5453;
    float dt = dot(uv.xy, float2(a, b)), sn = fmod(dt, PI);
    return frac(sin(sn) * c);
}

float unpack(float4 rgbaDepth) {
    const float4 bitShift = float4(1.0, 1.0 / 256.0, 1.0 / (256.0 * 256.0), 1.0 / (256.0 * 256.0 * 256.0));
    return dot(rgbaDepth, bitShift);
}

float2 poissonDisk[NUM_SAMPLES];

void poissonDiskSamples(const in float2 randomSeed) {
    float ANGLE_STEP = TWO_PI * float(NUM_RINGS) / float(NUM_SAMPLES);
    float INV_NUM_SAMPLES = 1.0 / float(NUM_SAMPLES);

    float angle = rand_2to1(randomSeed) * TWO_PI;
    float radius = INV_NUM_SAMPLES;
    float radiusStep = radius;

    for (int i = 0; i < NUM_SAMPLES; i++) {
        poissonDisk[i] = float2(cos(angle), sin(angle)) * pow(radius, 0.75);
        radius += radiusStep;
        angle += ANGLE_STEP;
    }
}

void uniformDiskSamples(const in float2 randomSeed) {
    float randNum = rand_2to1(randomSeed);
    float sampleX = rand_1to1(randNum);
    float sampleY = rand_1to1(sampleX);

    float angle = sampleX * TWO_PI;
    float radius = sqrt(sampleY);

    for (int i = 0; i < NUM_SAMPLES; i++) {
        poissonDisk[i] = float2(radius * cos(angle), radius * sin(angle));

        sampleX = rand_1to1(sampleY);
        sampleY = rand_1to1(sampleX);

        angle = sampleX * TWO_PI;
        radius = sqrt(sampleY);
    }
}

// 单个 texel 的深度比较（1=受光，0=阴影），不依赖硬件比较采样器
float ComparePerObjDepth(float2 uv, float lightSpaceDepth) {
    float shadowMapValue = tex2D(_PerObjShadowMap, uv).r;
    #if UNITY_REVERSED_Z
    return (lightSpaceDepth < shadowMapValue && lightSpaceDepth >= 0) ? 0.0 : 1.0;
    #else
    return (lightSpaceDepth > shadowMapValue && lightSpaceDepth <= 1) ? 0.0 : 1.0;
    #endif
}

float SamplePerObjShadowMap(float4 shadowCoord) {
    // 直接读原始深度（RT Point 过滤），单独比较
    float lightSpaceDepth = shadowCoord.z + _PerObjShadowDepthBias;
    #if !UNITY_REVERSED_Z
    lightSpaceDepth = lightSpaceDepth * 0.5 + 0.5;
    #endif
    return ComparePerObjDepth(shadowCoord.xy, lightSpaceDepth);
}

// 手动双线性 PCF：先分别比较 2×2 个原始 texel 的深度（得到 0/1），再对比较结果做双线性插值。
// 不能用双线性插值后的深度去比较，否则遮挡物/背景深度混在一起会出现涂抹/圆点噪纹
float SamplePerObjShadowMapBilinear(float2 uv, float lightSpaceDepth) {
    float2 texel = _PerObjShadowMap_TexelSize.xy;
    uv = clamp(uv, 0.5 * texel, float2(1.0, 1.0) - 0.5 * texel);

    float2 texelCoord = uv / texel - 0.5;
    float2 baseCoord = floor(texelCoord);
    float2 f = saturate(texelCoord - baseCoord);
    float2 uv00 = (baseCoord + 0.5) * texel;

    float s00 = ComparePerObjDepth(uv00, lightSpaceDepth);
    float s10 = ComparePerObjDepth(uv00 + float2(texel.x, 0.0), lightSpaceDepth);
    float s01 = ComparePerObjDepth(uv00 + float2(0.0, texel.y), lightSpaceDepth);
    float s11 = ComparePerObjDepth(uv00 + texel, lightSpaceDepth);

    return lerp(lerp(s00, s10, f.x), lerp(s01, s11, f.x), f.y);
}

float BlockerSearchRadius(float zDepthReceiver) {
    #ifdef UNITY_REVERSED_Z
        return _PerObjShadowLightRadius * (1 - zDepthReceiver);
    #else
        return _PerObjShadowLightRadius * zDepthReceiver;
    #endif
}

float CalcBlockerAverageDepth(float4 shadowCoord) {
    poissonDiskSamples(shadowCoord.xy);
    float searchRadius = BlockerSearchRadius(shadowCoord.z);

    float sumDepth = 0;
    UNITY_LOOP
    for (int i = 0; i < 64; i++) {
        float2 sampleCoord = shadowCoord.xy + poissonDisk[i] * searchRadius;

        sumDepth += SamplePerObjShadowMap(float4(sampleCoord, shadowCoord.zw));
    }

    return sumDepth / (float)BLOCKER_SEARCH_NUM_SAMPLES;
}

float EstimatePenumbra(float blockerAverageDepth, float receiverDepth) {
    return abs(blockerAverageDepth - receiverDepth) * _PerObjShadowLightRadius;
}

float PCF(float4 shadowCoord, float filterSize) {
    poissonDiskSamples(shadowCoord.xy);
    // uniformDiskSamples(shadowCoord.xy);

    float visibility = 0.0;
    UNITY_LOOP
    for (int i = 0; i < PCF_NUM_SAMPLES; ++i) {
        float4 offset = float4(poissonDisk[i], 0.0, 0.0) * filterSize;

        visibility += SamplePerObjShadowMap(shadowCoord + offset);
    }

    visibility = visibility / float(PCF_NUM_SAMPLES);
    return visibility;
}

float PCSS(float4 shadowCoord) {
    float blockerAverageDepth = CalcBlockerAverageDepth(shadowCoord);

    float penumbraSize = EstimatePenumbra(blockerAverageDepth, shadowCoord.z);

    return PCF(shadowCoord, penumbraSize);
}

float PCF(float4 shadowCoord) {
    // 7x7 Tent PCF（16 次采样点）：每次采样做 2×2 手动“比较后双线性”，
    // 等价于硬件 PCF 的平滑度，但完全不依赖 sampler_LinearClampCompare
    real4 texelSize = _PerObjShadowMap_TexelSize;
    real fetchesWeights[16];
    real2 fetchesUV[16];
    SampleShadow_ComputeSamples_Tent_7x7(texelSize, shadowCoord.xy, fetchesWeights, fetchesUV);

    float lightSpaceDepth = shadowCoord.z + _PerObjShadowDepthBias;
    #if !UNITY_REVERSED_Z
    lightSpaceDepth = lightSpaceDepth * 0.5 + 0.5;
    #endif

    float minU = 0.5 * texelSize.x, maxU = 1.0 - 0.5 * texelSize.x;
    float minV = 0.5 * texelSize.y, maxV = 1.0 - 0.5 * texelSize.y;

    float visibility = 0.0;
    [unroll]
    for (int i = 0; i < 16; i++)
    {
        float2 uv = clamp(fetchesUV[i], float2(minU, minV), float2(maxU, maxV));
        visibility += fetchesWeights[i] * SamplePerObjShadowMapBilinear(uv, lightSpaceDepth);
    }
    return visibility;
}

float GetPerObjectShadow(float3 posWS, float3 normalWS) {
    float4 ndcPos = mul(_PerObjM_VP, float4(posWS, 1));
    ndcPos = ndcPos / ndcPos.w;

    float4 shadowCoord = float4(ndcPos.xy * 0.5 + 0.5, ndcPos.zw);

    // 掠射角额外深度偏移：把曲面自身遮挡产生的自阴影交界线推回卡通 ramp 暗部，
    // 避免受光面上出现锯齿状的自阴影线（只保留真正的投影）
    float NdotL = saturate(dot(normalize(normalWS), _MainLightPosition.xyz));
    float slopeExtraBias = _PerObjShadowSlopeBias * (1.0 - NdotL);
    #if UNITY_REVERSED_Z
        shadowCoord.z += slopeExtraBias;
    #else
        shadowCoord.z -= slopeExtraBias * 2.0;
    #endif

    // DX 平台 uv 原点在左上角
    #ifdef UNITY_UV_STARTS_AT_TOP
    shadowCoord.y = 1 - shadowCoord.y;
    #endif

    // 超出阴影图范围的像素不接收逐物体阴影
    float depth01 = shadowCoord.z;
    #if !UNITY_REVERSED_Z
        depth01 = depth01 * 0.5 + 0.5;
    #endif
    if (any(shadowCoord.xy < 0.0) || any(shadowCoord.xy > 1.0) || depth01 < 0.0 || depth01 > 1.0)
        return 1.0;

    #ifdef PER_OBJECT_SOFT_SHADOW
        // 柔和模式：7x7 Tent PCF（宽过渡，适合想偏软/次表面感的部件）
        // return PCSS(shadowCoord);
        return PCF(shadowCoord);
    #else
        // 干脆利落模式（NPR 卡通）：单次 2x2 手动双线性比较，只在 1 个纹素内做抗锯齿，
        // 不做 7x7 羽化，边缘干净利落但不会像单点/单纹素采样那样出现 1px 硬台阶
        float lightSpaceDepth = shadowCoord.z + _PerObjShadowDepthBias;
        #if !UNITY_REVERSED_Z
        lightSpaceDepth = lightSpaceDepth * 0.5 + 0.5;
        #endif
        return SamplePerObjShadowMapBilinear(shadowCoord.xy, lightSpaceDepth);
    #endif
}
