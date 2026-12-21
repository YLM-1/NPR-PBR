#include "Packages/com.unity.render-pipelines.core/ShaderLibrary/Shadow/ShadowSamplingTent.hlsl"

sampler2D _PerObjShadowMap;
float4 _PerObjShadowMap_TexelSize;
float4x4 _PerObjM_VP;
float4 _PerObjShadowLightDir;
float _PerObjShadowDepthBias;
float _PerObjShadowSlopeBias;

#if UNITY_REVERSED_Z
    float ConvertDepthTo01(float depth)
    {
        return depth;
    }

    float ApplySlopeExtraBias(float depth, float slopeExtraBias)
    {
        return depth + slopeExtraBias;
    }

    float CompareDepth01(float receiverDepth01, float storedDepth01)
    {
        return (receiverDepth01 < storedDepth01 && receiverDepth01 >= 0.0) ? 0.0 : 1.0;
    }
#else
    float ConvertDepthTo01(float depth)
    {
        return depth * 0.5 + 0.5;
    }

    float ApplySlopeExtraBias(float depth, float slopeExtraBias)
    {
        return depth - slopeExtraBias * 2.0;
    }

    float CompareDepth01(float receiverDepth01, float storedDepth01)
    {
        return (receiverDepth01 > storedDepth01 && receiverDepth01 <= 1.0) ? 0.0 : 1.0;
    }
#endif

#if UNITY_UV_STARTS_AT_TOP
    float2 ConvertShadowUV(float2 uv)
    {
        return float2(uv.x, 1.0 - uv.y);
    }
#else
    float2 ConvertShadowUV(float2 uv)
    {
        return uv;
    }
#endif

float ComparePerObjDepth(float2 uv, float receiverDepth01)
{
    float storedDepth01 = tex2D(_PerObjShadowMap, uv).r;
    return CompareDepth01(receiverDepth01, storedDepth01);
}

float SamplePerObjShadowMapBilinear(float2 uv, float receiverDepth01)
{
    float2 texel = _PerObjShadowMap_TexelSize.xy;
    uv = clamp(uv, 0.5 * texel, 1 - 0.5 * texel);

    float2 texelCoord = uv / texel - 0.5;
    float2 baseCoord = floor(texelCoord);
    float2 f = saturate(texelCoord - baseCoord);
    float2 uv00 = (baseCoord + 0.5) * texel;

    float s00 = ComparePerObjDepth(uv00, receiverDepth01);
    float s10 = ComparePerObjDepth(uv00 + float2(texel.x, 0.0), receiverDepth01);
    float s01 = ComparePerObjDepth(uv00 + float2(0.0, texel.y), receiverDepth01);
    float s11 = ComparePerObjDepth(uv00 + texel, receiverDepth01);

    return lerp(lerp(s00, s10, f.x), lerp(s01, s11, f.x), f.y);
}

float SampleShadowTent7x7(float2 uv, float receiverDepth01)
{
    real4 texelSize = _PerObjShadowMap_TexelSize;
    real fetchesWeights[16];
    real2 fetchesUV[16];
    SampleShadow_ComputeSamples_Tent_7x7(texelSize, uv, fetchesWeights, fetchesUV);

    float visibility = 0.0;
    [unroll]
    for (int i = 0; i < 16; i++)
    {
        visibility += fetchesWeights[i] * SamplePerObjShadowMapBilinear(fetchesUV[i], receiverDepth01);
    }
    return visibility;
}

float GetPerObjectShadow(float3 posWS, float3 normalWS)
{
    float4 ndcPos = mul(_PerObjM_VP, float4(posWS, 1.0));
    ndcPos /= ndcPos.w;

    float2 shadowUV = ConvertShadowUV(ndcPos.xy * 0.5 + 0.5);

    float NdotL = saturate(dot(normalize(normalWS), normalize(_PerObjShadowLightDir.xyz)));
    float slopeExtraBias = _PerObjShadowSlopeBias * (1.0 - NdotL);
    float receiverNdcDepth = ApplySlopeExtraBias(ndcPos.z, slopeExtraBias);

    float receiverDepth01 = ConvertDepthTo01(receiverNdcDepth);
    if (any(shadowUV < 0.0) || any(shadowUV > 1.0) || receiverDepth01 < 0.0 || receiverDepth01 > 1.0)
        return 1.0;

    float lightSpaceDepth01 = ConvertDepthTo01(receiverNdcDepth + _PerObjShadowDepthBias);

#ifdef PER_OBJECT_SOFT_SHADOW
    return SampleShadowTent7x7(shadowUV, lightSpaceDepth01);
#else
    return SamplePerObjShadowMapBilinear(shadowUV, lightSpaceDepth01);
#endif
}
