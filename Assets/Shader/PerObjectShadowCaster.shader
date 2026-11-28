Shader "Hidden/PerObjectShadowCaster"
{
    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
        }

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

            //由 PerObjectShadowPass 每帧写入：世界 → 光源裁剪空间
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
                // 把深度写进 R 通道
                return float4(input.depth, 0.0, 0.0, 1.0);
            }
            ENDHLSL
        }
    }
}
