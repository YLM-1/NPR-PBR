Shader "Hidden/PerObjectShadowCaster"
{
    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
        }

        // ==================== Pass 0: ShadowMap ====================
        // 把物体的深度写进这个物体自己的 RFloat 阴影图
        Pass
        {
            Name "PerObjectShadowCaster"
            Tags { "LightMode" = "SRPDefaultUnlit" }

            ZWrite On
            ZTest LEqual
            ColorMask R
            Cull Back

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            // 由 PerObjectShadowPass 每个物体写入一次：世界 → 光源裁剪空间
            float4x4 _PerObjectShadowMatrix;

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float depth : TEXCOORD0;
            };

            Varyings vert(Attributes input)
            {
                Varyings output;
                float3 positionWS = TransformObjectToWorld(input.positionOS.xyz);
                output.positionCS = mul(_PerObjectShadowMatrix, float4(positionWS, 1.0));
                output.depth = output.positionCS.z / output.positionCS.w;
                return output;
            }

            float4 frag(Varyings input) : SV_Target
            {
                return float4(input.depth, 0.0, 0.0, 1.0);
            }
            ENDHLSL
        }

        // ==================== Pass 1: 屏幕空间阴影体积 ====================
        // 画一个光源空间的立方体，盒内的像素采样 ShadowMap 比较深度
        Pass
        {
            Name "PerObjectShadowVolume"

            ZTest Always
            ZWrite Off
            Cull Front

            Blend One One
            BlendOp Min

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

            TEXTURE2D(_PerObjectShadowMap);
            SAMPLER(sampler_PerObjectShadowMap);

            float4x4 _PerObjectShadowMatrix;   // 世界 → 阴影 UV/深度
            float4x4 _PerObjectShadowClip;     // 世界 → 光源裁剪空间（体积盒裁剪）
            float _PerObjectShadowBias;
            float _PerObjectShadowIntensity;

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float4 screenPos : TEXCOORD0;
            };

            Varyings vert(Attributes input)
            {
                Varyings output;
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                output.screenPos = ComputeScreenPos(output.positionCS);
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                float2 screenUV = input.screenPos.xy / input.screenPos.w;

                // 1. 用相机深度重建世界坐标
                float sceneDepth = SampleSceneDepth(screenUV);
                float3 worldPos = ComputeWorldSpacePosition(screenUV, sceneDepth, UNITY_MATRIX_I_VP);

                // 2. 世界坐标投到光源裁剪空间，超出体积盒就丢弃
                float4 clipPos = mul(_PerObjectShadowClip, float4(worldPos, 1.0));
                float3 clipNDC = clipPos.xyz / clipPos.w;
                clip(1.001 - abs(clipNDC.xyz));

                // 3. 投到阴影图 UV/深度，和存进去的深度比较
                float4 shadowPos = mul(_PerObjectShadowMatrix, float4(worldPos, 1.0));
                float3 shadowNDC = shadowPos.xyz / shadowPos.w;
                float2 shadowUV = shadowNDC.xy * 0.5 + 0.5;

                float storedDepth = SAMPLE_TEXTURE2D(_PerObjectShadowMap, sampler_PerObjectShadowMap, shadowUV).r;
                float shadow = (shadowNDC.z - _PerObjectShadowBias > storedDepth) ? 0.0 : 1.0;

                return half4(lerp(1.0, shadow, _PerObjectShadowIntensity).xxx, 1.0);
            }
            ENDHLSL
        }
    }
}
