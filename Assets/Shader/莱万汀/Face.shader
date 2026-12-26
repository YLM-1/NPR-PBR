Shader "Unlit/Face"
{
    Properties
    {
        [Space]
        [Header(Direct Albedo)]
        _BaseMap ("基础色贴图", 2D) = "white" {}
        _AlbedoColor("基础色",Color)= (1,1,1,1)
        _AlbedoStrength("基础色亮部强度",Range(0,10))= 1
        _AlbedoDarkStrength("基础色暗部强度",Range(0,1))= 1
        _AlbedoDarkSaturation("基础色暗部饱和度",Range(0,2))= 1
        [Toggle(_APPLYLUTENABLE_ON)] _ApplyLutEnable("应用LUT",Float)= 0
        _LutMap("LUT贴图",2D)="white"{}
        _LutStrength("LUT强度",Range(0,1))= 1

        [Space]
        [Header(Face)]
        _SDFMap("SDF贴图",2D) = "white"{}
        _SDFSoftness("SDF硬度",Float) = 0.2
        _ShadowStrength("阴影强度", Range(0, 1)) = 1
        _FaceMask("脸部遮罩",2D) = "white"{}
        _SpecularIntensity("高光强度",Range(0,2)) = 1
        [HDR]_SpecularColor("高光颜色",Color) = (1,1,1,1)
        _LipMask("嘴唇高光遮罩贴图",2D) = "white"{}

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
        _RimLightDir("边缘光方向",Vector) = (0,0,0,0)

        [Space]
        [Header(Base Map)]
        _RampMap("Ramp贴图",2D) = "white"{}
        _RampStrength("Ramp强度", Range(0.0, 1.0)) = 1.0

        _SSSColor("sss的颜色",Color) = (1,1,1,1)
        _SSSRange("sss范围",Range(0,1)) = 1

        [Space]
        _OutLineColor("描边颜色",Color) = (1,1,1,1)
        _OutLineOffset("描边宽度",Range(0,1)) = 0.1
        _ZBias("描边深度偏移", Range(0,0.001)) = 0.0001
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
            #pragma shader_feature PER_OBJECT_SOFT_SHADOW

            #include "PerObjectShadowMap.hlsl"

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
            float _SDFSoftness;
            float _SpecularIntensity;
            float4 _SpecularColor;
            float _ShadowStrength;
            float _OutLineOffset;
            float _ZBias;
            float4 _OutLineColor;
            CBUFFER_END

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            TEXTURE2D(_FaceMask);
            SAMPLER(sampler_FaceMask);


            TEXTURE2D(_RampMap);
            SAMPLER(sampler_RampMap);

            TEXTURE2D(_SDFMap);
            SAMPLER(sampler_SDFMap);

            TEXTURE2D(_LipMask);
            SAMPLER(sampler_LipMask);

            float3 _FaceForward;
            float3 _FaceRight;
            float3 _FaceUp;
            float3 _HeadPosition;
            float3 _FacePositionOS;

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
                //Normal
                float3 normalWS = i.normalWS;
                
                Light light = GetMainLight(TransformWorldToShadowCoord(i.posWS.xyz));//阴影贴图是从光源视角生成的，所以我们需要把posWS转换到光源对应的阴影空间。
                float3 viewDir = normalize(_WorldSpaceCameraPos.xyz-i.posWS.xyz);
                float NdotL = saturate(dot(normalWS.xyz, light.direction));
                float NdotV = saturate(dot(normalWS.xyz, viewDir));
                float3 lightDir = normalize(light.direction);

                //Albedo
                float4 AlbedoMap = SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv);
                float3 albedoColor = AlbedoMap.rgb * _AlbedoColor.rgb;

                //SSS
                float sssArea = saturate(_SSSRange*(1 - NdotV));
                float3 sssColor = lerp(float3(1,1,1),_SSSColor.rgb,sssArea);
                albedoColor *= sssColor;
                //return float4(albedoColor,1);

                float3 albedoColor_Light = pow(albedoColor,_AlbedoStrength);
                float3 albedoColor_Dark = albedoColor_Light;
                #ifdef _APPLYLUTENABLE_ON
                //基础部分和皮肤分别使用了两张Lut，主要作用于暗部的颜色校正。
                albedoColor_Dark = lerp(albedoColor, ApplyLut2D(TEXTURE2D_ARGS(_LutMap, sampler_LutMap), albedoColor, 32), _LutStrength);
                #endif
                albedoColor_Dark = albedoColor_Dark * _AlbedoDarkStrength;
                float grey = dot(float3(0.2126, 0.7152, 0.0722),albedoColor_Dark);
                albedoColor_Dark = lerp(grey,albedoColor_Dark,_AlbedoDarkSaturation);

                //Mask
                float4 faceMask = SAMPLE_TEXTURE2D(_FaceMask,sampler_FaceMask,i.uv);
                float specularMask = faceMask.a;//这张图存的是脸部左右两边的边缘光

                // ----------------------- SDF direct diffuse start ----------------------
                float3 faceForwardDir = normalize(_FaceForward);
                float3 faceRightDir = normalize(_FaceRight);
                float3 faceUpDir = normalize(_FaceUp);
                float faceNoV = dot(faceForwardDir,viewDir);

                //采样SDF
                float4 sdfRight = SAMPLE_TEXTURE2D(_SDFMap,sampler_SDFMap,i.uv);
                float4 sdfLeft = SAMPLE_TEXTURE2D(_SDFMap,sampler_SDFMap,float2(1-i.uv.x,i.uv.y));

                float3 lightOnFacePlane = lightDir - faceUpDir * dot(lightDir, faceUpDir);
                float3 facePlaneLightDir = lightOnFacePlane * rsqrt(max(dot(lightOnFacePlane, lightOnFacePlane), 1e-4));
                float sdf_dot = dot(facePlaneLightDir, faceForwardDir);//区分前后
                float LOR = step(dot(facePlaneLightDir, faceRightDir), 0.0);//区分左右:1为左，0为右（规定以人物视角分左右）
                float4 activeSDF = lerp(sdfRight,sdfLeft,LOR);
                //return float4(activeSDF.ggg,1);

                // SDF 软阈值比较：_SDFSoftness 控制边缘过渡宽度（0 接近硬边，越大越软）
                float softShadow = max(_SDFSoftness * 0.5, 1e-4);
                float frontLit = smoothstep(1.0 - sdf_dot - softShadow, 1.0 - sdf_dot + softShadow, activeSDF.g);
                float dotRemap = saturate(sdf_dot + 1.0);            // [-1,1] -> [0,1]
                float backLit  = smoothstep(1.0 - dotRemap - softShadow, 1.0 - dotRemap + softShadow, activeSDF.r);

                // 0 = 光在正面（用 frontLit），1 = 光在背面（用 backLit）
                float channelBlend = 1.0 - smoothstep(-softShadow, softShadow, sdf_dot);
                float sdfLit = min(saturate(lerp(frontLit, backLit, channelBlend)), 1.0);
                float sdfMask = lerp(1.0, sdfLit, saturate(_ShadowStrength));

                // 逐物体阴影：用世界坐标采 PerObjectShadowCamera 那张阴影图
                float perObjectShadow = GetPerObjectShadow(i.posWS, normalWS);
                // 调试：输出未乘 _ShadowStrength 的原始遮罩
                //return float4(perObjectShadow.xxx,1);
                perObjectShadow = lerp(1.0, perObjectShadow, saturate(_ShadowStrength));

                float sdfRampU = sdfMask;
                float4 sdfRampColor = SAMPLE_TEXTURE2D(_RampMap, sampler_RampMap, float2(sdfRampU, 0.5));
                sdfRampColor = lerp(1, sdfRampColor, _RampStrength);
                float3 sdfDiffuseColor = lerp(albedoColor_Dark, albedoColor_Light, sdfMask) * sdfRampColor.rgb;
                // return float4(sdfDiffuseColor,1);
                // ----------------------- Lambert direct diffuse start ----------------------
                float rampUV = NdotL * 0.5 + 0.5;
                float4 rampColor = SAMPLE_TEXTURE2D(_RampMap, sampler_RampMap, float2(rampUV, 0.5));
                rampColor.rgb =  lerp(float3(1.0, 1.0, 1.0), rampColor.rgb, _RampStrength);
                float lambertMask = lerp(1.0, rampColor.a, saturate(_ShadowStrength));
                float3 NdotLDiffuseColor = lerp(albedoColor_Dark,albedoColor_Light,lambertMask)*rampColor.rgb;
                float3 diffuseColor = lerp(sdfDiffuseColor, NdotLDiffuseColor,0.4);

                float3 baseDiffuseLighting = diffuseColor * light.color * perObjectShadow ;
                //return float4(diffuseColor,1);

                //Rim + Specular
                //嘴唇高光
                float lipOffset = dot(viewDir,faceRightDir)*0.05;
                float lipMask = SAMPLE_TEXTURE2D(_LipMask,sampler_LipMask,float2(i.uv.x+lipOffset,i.uv.y)).r;
                lipMask *= 1 - step(sdf_dot,0);
                
                float halfFaceMask = step(i.uv.x,0.5);
                halfFaceMask = lerp(halfFaceMask,1 - halfFaceMask,LOR);
                float fresnelMask = _SpecularIntensity * saturate(faceNoV - 0.75);//只有相机几乎正对脸时才有高光
                specularMask = specularMask *halfFaceMask*fresnelMask*saturate(sdf_dot) + lipMask*2;

                //return float4(specularMask.xxx,1);
                float3 specularColor = specularMask * _SpecularColor.rgb * light.color * perObjectShadow;

                float3 finalColor = baseDiffuseLighting + specularColor;
                return float4(finalColor, 1);
            }
            ENDHLSL
        }
        Pass
        {
            Name "OutLine"
            Tags {"LightMode" = "LaevCharacterOutline"}

            Cull Front
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM
            #pragma vertex edgeVertex
            #pragma fragment edgeFrag

            struct edgedata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
                float3 normalOS : NORMAL;
                float4 tangentOS : TANGENT;
                float2 packedXY : TEXCOORD2; // mesh.uv3
                float2 packedZ : TEXCOORD3;  // mesh.uv4
            };

            struct edgev2f
            {
                float4 vertex : SV_POSITION;
                float2 uv : TEXCOORD0;
            };

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
            float4 _AlbedoColor;
            float _AlbedoStrength;
            float _AlbedoDarkStrength;
            float _AlbedoDarkSaturation;
            float _ApplyLutEnable;
            float _LutStrength;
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
            float _SDFSoftness;
            float _SpecularIntensity;
            float4 _SpecularColor;
            float _ShadowStrength;
            float _OutLineOffset;
            float _ZBias;
            float4 _OutLineColor;
            CBUFFER_END

            edgev2f edgeVertex (edgedata v)
            {
                edgev2f o;

                float3 smoothNormalOS = DecodeOutlineSmoothNormal(v.normalOS, v.tangentOS, v.packedXY, v.packedZ);

                float3 positionWS = TransformObjectToWorld(v.vertex.xyz);
                float3 positionVS = TransformWorldToView(positionWS);
                float4 positionCS = TransformWViewToHClip(positionVS);

                // 切线空间平滑法线 -> 视图空间 -> 裁剪空间屏幕方向
                float3 smoothNormalVS = mul((float3x3)UNITY_MATRIX_IT_MV, smoothNormalOS);
                float2 clipNormal2D = mul((float2x3)UNITY_MATRIX_P, smoothNormalVS);
                float2 normal2D = normalize(clipNormal2D);

                float2 screen = GetScaledScreenParams().xy;
                float aspectRatio = abs(screen.x / screen.y);
                normal2D.x /= aspectRatio;

                float widthNDC = _OutLineOffset * 0.02;
                positionCS.xy += normal2D * widthNDC * positionCS.w;
                #if UNITY_REVERSED_Z
                    positionCS.z -= _ZBias;
                #else
                    positionCS.z += _ZBias;
                #endif

                o.uv = v.uv;
                o.vertex = positionCS;
                return o;
            }

            float4 edgeFrag(edgev2f i) : SV_Target
            {
                float3 baseColor = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv).rgb * _AlbedoColor.rgb;
                return float4(baseColor * _OutLineColor.rgb, 1);
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormals"
            Tags{"LightMode"="DepthNormals"}
            ZWrite On
            Cull Off

            HLSLPROGRAM
            #pragma vertex DepthNormalsVert
            #pragma fragment DepthNormalsFrag

            CBUFFER_START(UnityPerMaterial)
            float4 _AlbedoColor;
            float _AlbedoStrength;
            float _AlbedoDarkStrength;
            float _AlbedoDarkSaturation;
            float _ApplyLutEnable;
            float _LutStrength;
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
            float _SDFSoftness;
            float _SpecularIntensity;
            float4 _SpecularColor;
            float _ShadowStrength;
            float _OutLineOffset;
            float _ZBias;
            float4 _OutLineColor;
            CBUFFER_END

            struct DepthNormalsAttributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
            };

            struct DepthNormalsVaryings
            {
                float4 positionCS : SV_POSITION;
                float3 normalWS : TEXCOORD0;
            };

            DepthNormalsVaryings DepthNormalsVert(DepthNormalsAttributes input)
            {
                DepthNormalsVaryings output;
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                output.normalWS = TransformObjectToWorldNormal(input.normalOS);
                return output;
            }

            half4 DepthNormalsFrag(DepthNormalsVaryings input) : SV_Target
            {
                float3 normalWS = normalize(input.normalWS);
                return half4(normalWS, 0.0);
            }
            ENDHLSL
        }

        Pass
        {
            Name "PerObjShadowCaster"
            Tags { "LightMode" = "PerObjShadowCaster" }
            ColorMask 0
            ZTest Less
            ZWrite On
            Cull Off

            HLSLPROGRAM
            #pragma vertex PerObjShadowVert
            #pragma fragment PerObjShadowFrag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            float4x4 _PerObjM_VP;

            struct PerObjShadowAttributes
            {
                float4 positionOS : POSITION;
            };

            struct PerObjShadowVaryings
            {
                float4 positionCS : SV_POSITION;
            };

            PerObjShadowVaryings PerObjShadowVert(PerObjShadowAttributes IN)
            {
                PerObjShadowVaryings o;
                VertexPositionInputs posInputs = GetVertexPositionInputs(IN.positionOS.xyz);
                o.positionCS = mul(_PerObjM_VP, float4(posInputs.positionWS, 1));
                return o;
            }

            void PerObjShadowFrag(PerObjShadowVaryings IN)
            {
            }
            ENDHLSL
        }

    }
}
