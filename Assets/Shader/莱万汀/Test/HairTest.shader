Shader "Unlit/HairTest"
{
    Properties
    {
        _AnistropicMap("Anisotropic Map", 2D) = "white" {}
        _BaseColor("Base Color", Color) = (1,1,1,1)
        _Offset("Offset", Float) = 0.5
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        LOD 100

        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"


            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
                float4 tangent : TANGENT;
                float3 normal : NORMAL;
            };

            struct v2f
            {
                float2 uv : TEXCOORD0;
                float4 vertex : SV_POSITION;
                float3 normalWS : TEXCOORD1;
                float3 tangentWS : TEXCOORD2;
                float3 bitangentWS : TEXCOORD3;
                float3 positionWS : TEXCOORD4;
            };

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;
                float _Offset;
            CBUFFER_END

            TEXTURE2D(_AnistropicMap);
            SAMPLER(sampler_AnistropicMap);

            v2f vert (appdata v)
            {
                v2f o;
                o.uv = v.uv;
                o.vertex = TransformObjectToHClip(v.vertex);
                o.positionWS = TransformObjectToWorld(v.vertex).xyz;
                o.tangentWS = normalize(TransformObjectToWorldDir(v.tangent.xyz));
                o.normalWS = normalize(TransformObjectToWorldNormal(v.normal));
                o.bitangentWS = normalize(cross(o.normalWS, o.tangentWS)*v.tangent.w);
                return o;
            }

            float4 frag (v2f i) : SV_Target
            {
                Light light = GetMainLight();
                float anisotropicMapColor = SAMPLE_TEXTURE2D(_AnistropicMap, sampler_AnistropicMap, float2(i.uv.x*50,i.uv.y)).r*2-1;
                float3 lightDir = normalize(light.direction);
                float3 viewDir = normalize(_WorldSpaceCameraPos - i.positionWS.xyz);
                float3 halfDir = normalize(viewDir + lightDir);
                float TdotH = dot(normalize(i.tangentWS + i.normalWS*(_Offset+anisotropicMapColor)), halfDir);
                float BdotH = dot(normalize(i.bitangentWS+i.normalWS*_Offset+anisotropicMapColor), halfDir);
                float anisotropy = pow(saturate(sqrt(1-BdotH * BdotH)),400)*2;

                float TdotH2 = dot(normalize(i.tangentWS + i.normalWS*(_Offset*2+anisotropicMapColor)), halfDir);
                float BdotH2 = dot(normalize(i.bitangentWS+i.normalWS*(_Offset*2+anisotropicMapColor)), halfDir);
                float anisotropy2 = pow(saturate(sqrt(1-BdotH2 * BdotH2)),400)*4;
                float3 anisotropyColor = (anisotropy + anisotropy2)/2 + _BaseColor.rgb; // Example anisotropy color based on the anisotropy value
                return float4(anisotropyColor,1);
            }
            ENDHLSL
        }
    }
}
