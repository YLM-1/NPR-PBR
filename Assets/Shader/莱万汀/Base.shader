Shader "Unlit/Base"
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
        [Header(Direct Specular)]
        [Toggle(_SPECULARREFINEENABLE_ON)] _SpecularArrefineenable("高光修正开关",int) = 0
        _SpecularRefineMap("高光修正贴图",2D) = "white"{}
        _SpecularRefineIntensity("高光修正强度",Range(0,1)) = 0.5

        [Space]
        [Header(Indirect Specular)]
        _EnvColor("环境光颜色", Color) = (1,1,1,1)
        _EnvLightStrength("环境强度", Range(0.0, 1.0)) = 1.0

        [Space]
        [Header(RimLight)]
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
        _RMOMap("RMO贴图", 2D) = "white" {}
        _MetallicStrength("金属度强度",Float)= 1
        _RoughnessStrength("粗糙度强度",Float)= 1
        _OcclusionStrength("AO强度",Range(0,1))= 1

        _NormalMap ("法线贴图",2D) = "bump"{}
        _NormalStrength("法线强度",Range(0,1)) = 1

        _RampMap("Ramp贴图",2D) = "white"{}
        _RampStrength("Ramp强度", Range(0.0, 1.0)) = 1.0

        _ShadowStrength("阴影强度", Range(0, 1)) = 1

        _EmissionMap ("自发光贴图", 2D) = "white" {}
        [HDR]_EmissionColor("自发光颜色",Color)= (0,0,0,1)

        [Toggle(_EFFECTSENABLE_ON)] _EffectsEnable("启用特效层",Float)= 0
        _EffectsMap ("特效贴图", 2D) = "white" {}
        [HDR]_EffectsColor("特效颜色",Color)= (1,1,1,1)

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

            #pragma shader_feature _EFFECTSENABLE_ON
            #pragma shader_feature _APPLYLUTENABLE_ON
            #pragma shader_feature _SPECULARREFINEENABLE_ON
            #pragma shader_feature PER_OBJECT_SOFT_SHADOW

            #include "PerObjectShadowMap.hlsl"

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv0 : TEXCOORD0;
                float2 uv1 : TEXCOORD1;
                float4 tangent : TANGENT;
                float3 normal : NORMAL;
            };

            struct v2f
            {
                float4 uv : TEXCOORD0;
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
            float _MetallicStrength;
            float _RoughnessStrength;
            float _OcclusionStrength;
            float _NormalStrength;
            float _RampStrength;
            float4 _EmissionColor;
            float4 _EffectsColor;
            float _EffectsEnable;
            float _SpecularRefineIntensity;
            float _SpecularArrefineenable;
            float4 _EnvColor;
            float _EnvLightStrength;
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
            float _ShadowStrength;
            float _OutLineOffset;
            float _ZBias;
            float4 _OutLineColor;
            CBUFFER_END

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            TEXTURE2D(_RMOMap);
            SAMPLER(sampler_RMOMap);

            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);

            TEXTURE2D(_RampMap);
            SAMPLER(sampler_RampMap);

            TEXTURE2D(_EmissionMap);
            SAMPLER(sampler_EmissionMap);

            TEXTURE2D(_EffectsMap);
            SAMPLER(sampler_EffectsMap);

            v2f vert (appdata v)
            {
                v2f o;
                o.uv.xy = v.uv0;
                o.uv.zw = v.uv1;
                o.vertex = TransformObjectToHClip(v.vertex.xyz);
                o.posWS = TransformObjectToWorld(v.vertex.xyz);

                //TBN
                float3 normalWS = TransformObjectToWorldNormal(v.normal);
                float3 tangentWS = normalize(TransformObjectToWorldDir(v.tangent.xyz));
                float3 binormalWS = cross(normalWS, tangentWS) * v.tangent.w;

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
                float4 AlbedoMap = SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv.xy);
                float3 albedoColor = AlbedoMap.rgb * _AlbedoColor.rgb;
                float albedoAlpha = AlbedoMap.a;

                //RMO贴图： R: 金属度  G：反射率 B:AO  A: 光滑度
                float4 RMOMap = SAMPLE_TEXTURE2D(_RMOMap,sampler_RMOMap,i.uv.xy);
                float metallic = RMOMap.r * _MetallicStrength;
                float reflectivity = RMOMap.g;//让美术对非金属区域应用不同的反射率而存在的，而非0.04恒定值。
                float roughness = (1.0 - RMOMap.a) * _RoughnessStrength;
                float ao = lerp(1.0, RMOMap.b, _OcclusionStrength);

                //Normal
                float3 normalTS = UnpackNormalScale(SAMPLE_TEXTURE2D(_NormalMap,sampler_NormalMap,i.uv.xy),_NormalStrength).rgb;
                float3 normalWS = normalize(mul(TBN,normalTS));

                //Emission
                float4 EmissionMap = SAMPLE_TEXTURE2D(_EmissionMap,sampler_EmissionMap,i.uv.xy);
                float3 emissiveColor = EmissionMap.rgb * _EmissionColor.rgb;

                //Effects:特效贴图
                float3 effectsColor = 0.0;
                #ifdef _EFFECTSENABLE_ON
                    float4 EffectsMap = SAMPLE_TEXTURE2D(_EffectsMap,sampler_EffectsMap,i.uv.zw);
                    effectsColor = EffectsMap.rgb * _EffectsColor.rgb;
                #endif

                //shadow（逐物体阴影：用世界坐标投到 PerObjectShadowCamera 那张阴影图里采样）
                // 用几何/平滑法线算斜率偏移，避免法线贴图细节噪声把 bias 抖出麻点
                float perObjectShadow = GetPerObjectShadow(i.posWS, normalize(i.normalWS));
                // 调试：输出未乘 _ShadowStrength 的原始遮罩
                //return float4(perObjectShadow.xxx,1);
                perObjectShadow = lerp(1.0, perObjectShadow, saturate(_ShadowStrength));
                Light light = GetMainLight(TransformWorldToShadowCoord(i.posWS.xyz));//阴影贴图是从光源视角生成的，所以我们需要把posWS转换到光源对应的阴影空间。
                float3 viewDir = normalize(_WorldSpaceCameraPos.xyz-i.posWS.xyz);
                float3 halfDir = normalize(viewDir + light.direction);
                float3 reflectDir = normalize(reflect(-viewDir, normalWS.xyz));
                float NdotH = saturate(dot(normalWS.xyz, halfDir));
                float NdotL = saturate(dot(normalWS.xyz, light.direction));
                float NdotV = saturate(dot(normalWS.xyz, viewDir));

                // Ramp:这个A通道后续会拿来做亮暗颜色分层。
                float rampUV = NdotL * 0.5 + 0.5;
                //ramp图的rgb是颜色映射用来映射明暗交界部分,w通道是NoL映射，后面会做亮暗分层
                float4 rampColor = SAMPLE_TEXTURE2D(_RampMap, sampler_RampMap, float2(rampUV, 0.5));
                rampColor.rgb =  lerp(float3(1.0, 1.0, 1.0), rampColor.rgb, _RampStrength);
                //return float4(rampColor.rgb,1);

                // ----------------------- direct diffuse start -----------------------
                //亮/暗基础色 + LUT
                float3 albedoColor_Light = pow(saturate(albedoColor), _AlbedoStrength);
                float3 albedoColor_Dark = albedoColor_Light;
                #ifdef _APPLYLUTENABLE_ON
                //LUT（颜色查找表）:根据当前颜色，查找经过艺术化调整后的新颜色,这里主要用在皮肤
                    albedoColor_Dark = lerp(albedoColor, ApplyLut2D(TEXTURE2D_ARGS(_LutMap, sampler_LutMap), albedoColor, 32), _LutStrength);
                #endif
                albedoColor_Dark = albedoColor_Dark*_AlbedoDarkStrength;
                float grey = dot(albedoColor_Dark, float3(0.2126, 0.7152, 0.0722));
                albedoColor_Dark = lerp(grey.xxx, albedoColor_Dark, _AlbedoDarkSaturation);

                float kd = 0.96*(1-metallic);//kd为漫反射系数，就算非金属依旧会有0.04的反射
                float3 brdfDiffuse_Light = kd*albedoColor_Light;
                float3 brdfDiffuse_Dark = kd*albedoColor_Dark;

                float toonMask = lerp(1.0, rampColor.a, saturate(_ShadowStrength));
                float3 brdfDiffuse  = lerp(brdfDiffuse_Dark,brdfDiffuse_Light,toonMask)*rampColor.rgb;
                float3 baseDiffuseLighting = brdfDiffuse * INV_PI * NdotL* light.color * perObjectShadow;

                // ----------------------- direct specular start ----------------------
                //计算F0 = m*F + (1-m)*F
                float3 brdfSpecular = lerp(0.04 * reflectivity, albedoColor.rgb, metallic);

                 #ifdef _SPECULARREFINEENABLE_ON
                       brdfSpecular = lerp(brdfSpecular,GetSpecularRefine(brdfSpecular, metallic, roughness, NdotH),_SpecularRefineIntensity);
                #endif

                float d = D_DistributionGGX(NdotH,roughness);
                float3 f = F_FrenelSchlick(NdotV,brdfSpecular);
                float g = G_GeometrySmith(NdotV, NdotL, roughness);

                float3 numerator = d * g * f;
                float denominator = max(4 * NdotV * NdotL, 0.001);

                float3 baseSpecularLighting = numerator / denominator * light.color.rgb * perObjectShadow;

                float3 directLighting = baseDiffuseLighting + baseSpecularLighting;

                 // ----------------------- indirect diffuse start ----------------------
                float3 SH = SampleSH(normalWS.xyz);
                float3 indirectDiffuseLighting = saturate(SH*brdfDiffuse) * ao;

                // ----------------------- indirect specular start ----------------------
                //环境采样:获取环境反射光
                //GlossyEnvironmentReflection() 是 Unity URP 提供的内置环境反射采样函数
                float3 specularLD = GlossyEnvironmentReflection(reflectDir,roughness,ao);
                // float mip_roughness=roughness*(1.7-0.7*roughness)*6;
                // float3 specularLD = SAMPLE_TEXTURECUBE_LOD(unity_SpecCube0 ,samplerunity_SpecCube0 ,reflectDir,mip_roughness).rgb;
                // float greySpecular = dot(float3(0.2126,0.7152,0.0722),specularLD);

                //BRDF近似:在给定材质属性和观察方向的情况下，表面应该如何响应环境反射光
                float3 specularDFG = EnvBRDFApprox(brdfSpecular, roughness, NdotV);
                float3 indirectSpecularLighting = specularDFG * specularLD * _EnvColor.rgb *_EnvLightStrength;

                float3 indirectLighting = indirectDiffuseLighting+indirectSpecularLighting;
                // RimLight:终末地的边缘光并不是全身都有，且强度不统一
                //float3 posOS = TransformWorldToObject(float4(i.posWS,1));
                float rimMask = GetRimLightMask(_RimOffset,_RimSoftness,i.posWS,normalWS,_RimLightDir.xyz);
                float3 rimColor = GetRimLightColor(albedoColor,i.posWS,normalWS,viewDir,_DepthRimOffset,_DepthRimIntensity,_DepthRimLerp,_FresnelRimOffset,_FresnelRimPower,_FresnelRimIntensity,
                                                   light.shadowAttenuation,ao,rimMask,_RimColor.rgb);
                //return float4(rimMask.xxx,1);
                float3 finalColor = directLighting + indirectLighting + rimColor + emissiveColor + effectsColor;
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
            float _MetallicStrength;
            float _RoughnessStrength;
            float _OcclusionStrength;
            float _NormalStrength;
            float _RampStrength;
            float4 _EmissionColor;
            float4 _EffectsColor;
            float _EffectsEnable;
            float _SpecularRefineIntensity;
            float _SpecularArrefineenable;
            float4 _EnvColor;
            float _EnvLightStrength;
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
            float _MetallicStrength;
            float _RoughnessStrength;
            float _OcclusionStrength;
            float _NormalStrength;
            float _RampStrength;
            float4 _EmissionColor;
            float4 _EffectsColor;
            float _EffectsEnable;
            float _SpecularRefineIntensity;
            float _SpecularArrefineenable;
            float4 _EnvColor;
            float _EnvLightStrength;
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
