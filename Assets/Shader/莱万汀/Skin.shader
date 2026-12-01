Shader "Unlit/Skin"
{
    Properties
    {
        [Space]
        [Header(Direct Diffuse)]
        _BaseMap ("基础色贴图", 2D) = "white" {}
        _AlbedoColor("基础色",Color)= (1,1,1,1)
        _AlbedoStrength("基础色亮部强度",Range(0,10))= 1
        _AlbedoDarkStrength("基础色暗部强度",Range(0,1))= 1
        _AlbedoDarkSaturation("基础色暗部饱和度",Range(0,2))= 1
        [Toggle(_APPLYLUTENABLE_ON)] _ApplyLutEnable("应用LUT",Float)= 0
        _LutMap("LUT贴图",2D)="white"{}
        _LutStrength("LUT强度",Range(0,1))= 1

        [Space]
        [Header(Base Map)]
        _NormalMap ("法线贴图",2D) = "bump"{}
        _NormalStrength("法线强度",Range(0,1)) = 1

        _RampMap("Ramp贴图",2D) = "white"{}
        _RampStrength("Ramp强度", Range(0.0, 1.0)) = 1.0

        _SSSColor("sss的颜色",Color) = (1,1,1,1)
        _SSSRange("sss范围",Range(0,1)) = 1

        [Space]
        [Header(Rim)]
        [HDR]_RimColor("边缘光颜色",Color) = (1,1,1,1)
        _DepthRimLerp("边缘光混合",Range(0,1)) = 0.7
        _DepthRimIntensity("边缘光深度差强度",Range(0,1))=1
        _DepthRimOffset("Depth Rim Offset", Range(-2,2)) = 0.005
        _FresnelRimOffset("边缘光偏移范围",Float)=0.2
        _FresnelRimPower("边缘补光范围",Float) = 5
        _FresnelRimIntensity("边缘补光强度",Range(0,1))=1
        _RimOffset("遮罩偏移", Range(-1.0, 1.0)) = 1.0
        _RimSoftness("遮罩软硬", Range(0.0, 1.0)) = 1.0
        _RimLightMask("Rim Light Mask", 2D) = "white" {}
        _RimLightDir("边缘光方向",Vector) = (0,0,0,0)

    }
    SubShader
    {
        Tags {"RenderPipeline" = "UniversalPupeline" "RenderType"="Opaque" "Queue"="Geometry" }

        HLSLINCLUDE
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Common.hlsl"
        ENDHLSL
        Pass
        {
            Name "Base" 
            Tags { "LightMode" = "UniversalForward" }
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #pragma shader_feature_local _APPLYLUTENABLE_ON

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv0 : TEXCOORD0;
                float4 tangent : TANGENT;
                float3 normal : NORMAL;
            };

            struct v2f
            {
                float2 uv : TEXCOORD0;
                float4 vertex : SV_POSITION;
                float3 tangentWS : TEXCOORD1;
                float3 binormalWS : TEXCOORD2;
                float3 normalWS : TEXCOORD3;
                float3 posWS : TEXCOORD4;
            };

            CBUFFER_START(UnityPerMaterial)
            float4 _AlbedoColor;
            float _AlbedoStrength;
            float _AlbedoDarkStrength;
            float _AlbedoDarkSaturation;
            float _ApplyLutEnable;
            float _LutStrength;
            float _NormalStrength;
            float _RampStrength;
            float _RimOffset;
            float _RimSoftness;
            float4 _RimLightDir;
            float _FresnelRimOffset;
            float _FresnelRimPower;
            float _FresnelRimIntensity;
            float _DepthRimOffset;
            float _DepthRimLerp;
            float _DepthRimIntensity;
            float4 _RimColor;
            float _SSSRange;
            float4 _SSSColor;
            CBUFFER_END

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);

            TEXTURE2D(_RampMap);
            SAMPLER(sampler_RampMap);

            TEXTURE2D(_RimLightMask);
            SAMPLER(sampler_RimLightMask);

            v2f vert (appdata v)
            {
                v2f o;
                o.uv = v.uv0;
                o.vertex = TransformObjectToHClip(v.vertex.xyz);
                o.posWS = TransformObjectToWorld(v.vertex.xyz);

                //TBN
                float3 normalWS = TransformObjectToWorldNormal(v.normal);
                float3 tangentWS = normalize(TransformObjectToWorldDir(v.tangent.xyz));
                float3 binormalWS = cross(normalWS, tangentWS) * (v.tangent.w < 0.0 ? -1.0 : 1.0);

                o.normalWS = normalWS;
                o.tangentWS = tangentWS;
                o.binormalWS = binormalWS;

                return o;
            }

            float4 frag (v2f i) : SV_Target
            {
                //TBN（行向量：切线、副切线、法线）
                float3x3 TBN = transpose(float3x3(normalize(i.tangentWS),normalize(i.binormalWS),normalize(i.normalWS)));

                //Albedo
                float4 AlbedoMap = SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv);
                float3 albedoColor = AlbedoMap.rgb * _AlbedoColor.rgb;

                //Normal
                float3 normalTS = UnpackNormalScale(SAMPLE_TEXTURE2D(_NormalMap,sampler_NormalMap,i.uv),_NormalStrength).rgb;
                float3 normalWS = normalize(mul(TBN,normalTS));
                
                Light light = GetMainLight(TransformWorldToShadowCoord(i.posWS.xyz));//阴影贴图是从光源视角生成的，所以我们需要把posWS转换到光源对应的阴影空间。
                float3 viewDir = normalize(_WorldSpaceCameraPos.xyz-i.posWS.xyz);
                float NdotL = saturate(dot(normalWS.xyz, light.direction));
                float NdotV = saturate(dot(normalWS.xyz, viewDir));

                //SSS
                float sssArea = saturate(_SSSRange*(1 - NdotV));
                float3 sssColor = lerp(float3(1,1,1),_SSSColor.rgb,sssArea);
                albedoColor *= sssColor;

                // Ramp:这个A通道后续会拿来做亮暗颜色分层。
                float rampUV = NdotL * 0.5 + 0.5;
                float4 rampColor = SAMPLE_TEXTURE2D(_RampMap, sampler_RampMap, float2(rampUV, 0.5));
                rampColor.rgb =  lerp(float3(1.0, 1.0, 1.0), rampColor.rgb, _RampStrength);

                //----------------- Diffuse -----------------
                float3 albedoColor_Light = pow(albedoColor,_AlbedoStrength);
                float3 albedoColor_Dark = albedoColor_Light;

                #ifdef _APPLYLUTENABLE_ON
                albedoColor_Dark = lerp(albedoColor, ApplyLut2D(TEXTURE2D_ARGS(_LutMap, sampler_LutMap), albedoColor, 32), _LutStrength);
                #endif
                albedoColor_Dark = albedoColor_Dark * _AlbedoDarkStrength;

                float grey = dot(float3(0.2126, 0.7152, 0.0722),albedoColor_Dark);
                albedoColor_Dark = lerp(grey,albedoColor_Dark,_AlbedoDarkSaturation);

                float3 diffuseColor = lerp(albedoColor_Dark,albedoColor_Light,rampColor.a)*rampColor.rgb;
                float3 baseDiffuseLighting = diffuseColor * light.color * light.shadowAttenuation;

                //Rim
                float rimMask = SAMPLE_TEXTURE2D(_RimLightMask, sampler_RimLightMask, i.uv).r;
                float combinedRimMask = rimMask * GetRimLightMask(_RimOffset, _RimSoftness, i.posWS, normalWS, _RimLightDir.xyz);
                float3 rimColor = GetRimLightColor(albedoColor, i.posWS, normalWS, viewDir,
                                                   _DepthRimOffset, _DepthRimIntensity, _DepthRimLerp,
                                                   _FresnelRimOffset, _FresnelRimPower, _FresnelRimIntensity,
                                                   light.shadowAttenuation, 1.0, combinedRimMask, _RimColor.rgb);

                float3 finalColor = baseDiffuseLighting + rimColor;
                return float4(finalColor, 1);
            }
            ENDHLSL
        }

    }
}
