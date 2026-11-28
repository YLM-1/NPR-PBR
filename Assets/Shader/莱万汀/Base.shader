Shader "Unlit/Base"
{
    Properties
    {
        _BaseMap ("基础色贴图", 2D) = "white" {}
        _AlbedoColor("基础色",Color)= (1,1,1,1)
        _AlbedoStrength("基础色亮部强度",Range(0,10))= 1
        _AlbedoDarkStrength("基础色暗部强度",Range(0,1))= 1
        _AlbedoDarkSaturation("基础色暗部饱和度",Range(0,2))= 1
        [Toggle(_APPLYLUTENABLE_ON)] _ApplyLutEnable("应用LUT",Float)= 0
        _LutMap("LUT贴图",2D)="white"{}
        _LutStrength("LUT强度",Range(0,1))= 1

        [Toggle(_SPECULARREFINEENABLE_ON)] _SpecularArrefineenable("高光修正开关",int) = 0
        _SpecularRefineMap("高光修正贴图",2D) = "white"{}
        _SpecularRefineIntensity("高光修正强度",Range(0,1)) = 0.5

        _EnvColor("环境光颜色", Color) = (1,1,1,1)
        _EnvLightStrength("环境强度", Range(0.0, 1.0)) = 1.0

        [HDR]_RimColor("边缘光颜色",Color) = (1,1,1,1)
        _DepthRimLerp("边缘光混合",Range(0,1)) = 0.7
        _DepthRimIntensity("边缘光深度差强度",Range(0,1))=1
        _FresnelRimOffset("边缘光偏移范围",Float)=0.2
        _FresnelRimPower("边缘补光范围",Float) = 5
        _FresnelRimIntensity("边缘补光强度",Range(0,1))=1
        _RimOffset("遮罩偏移", Range(-1.0, 1.0)) = 1.0
        _RimSoftness("遮罩软硬", Range(0.0, 1.0)) = 1.0
        _RimLightDir("边缘光方向",Vector) = (0,0,0,0)

        _RMOMap("RMO贴图", 2D) = "white" {}
        _MetallicStrength("金属度强度",Float)= 1
        _RoughnessStrength("粗糙度强度",Float)= 1
        _OcclusionStrength("AO强度",Range(0,1))= 1

        _NormalMap ("法线贴图",2D) = "bump"{}
        _NormalStrength("法线强度",Range(0,1)) = 1

        _RampMap("Ramp贴图",2D) = "white"{}
        _RampStrength("Ramp强度", Range(0.0, 1.0)) = 1.0

        _EmissionMap ("自发光贴图", 2D) = "white" {}
        [HDR]_EmissionColor("自发光颜色",Color)= (0,0,0,1)

        [Toggle(_EFFECTSENABLE_ON)] _EffectsEnable("启用特效层",Float)= 0
        _EffectsMap ("特效贴图", 2D) = "white" {}
        [HDR]_EffectsColor("特效颜色",Color)= (1,1,1,1)
    }
    SubShader
    {
        Tags {"RenderPipeline" = "UniversalPupeline" "RenderType"="Opaque" "Queue"="Geometry" }

        HLSLINCLUDE
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
        ENDHLSL
        Pass
        {
            Name "Base" 
            Tags { "LightMode" = "UniversalForward" }
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #pragma shader_feature_local _EFFECTSENABLE_ON
            #pragma shader_feature_local _APPLYLUTENABLE_ON
            #pragma shader_feature_local _SPECULARREFINEENABLE_ON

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
                float4 screenPos : TEXCOORD5;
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
            CBUFFER_END

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            TEXTURE2D(_LutMap);
            SAMPLER(sampler_LutMap);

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

            TEXTURE2D(_PerObjectShadowMap);
            SAMPLER(sampler_PerObjectShadowMap);

            TEXTURE2D(_SpecularRefineMap);
            SAMPLER(sampler_SpecularRefineMap);

            TEXTURE2D(_CameraDepthTexture);
            SAMPLER(sampler_CameraDepthTexture);

            float4x4 _PerObjectShadowMatrix;
            float _PerObjectShadowBias;
            float _PerObjectShadowStrength;

            float3 ApplyLut2D(TEXTURE2D_PARAM(_LutMap, sampler_LutMap), float3 originalColor, int lutSize)
            {
                float3 color = saturate(originalColor);
                
                // LUT贴图的实际尺寸: 宽度 = lutSize * lutSize, 高度 = lutSize  (例如32x32x32的LUT -> 贴图尺寸为 1024 x 32)
                float maxIndex = (float)lutSize - 1.0;
                
                // Blue通道决定在哪两个切片之间插值
                float blueIndex = color.b * maxIndex;
                float blueFloor = floor(blueIndex);
                float blueCeil = min(blueFloor + 1.0, maxIndex);
                float blueFrac = blueIndex - blueFloor; // 两个切片之间的插值因子
                
                // 计算像素中心偏移，避免边缘采样问题  每个小格子在UV空间中的大小
                float2 texelSize = 1.0 / float2((float)lutSize * (float)lutSize, (float)lutSize);
                float2 halfTexel = 0.5 * texelSize;
                
                // 在每个切片内部，R对应X轴，G对应Y轴  UV范围需要从半个像素开始，到(1 - 半个像素)结束
                //1.0 / lutSize：一张切片的完整宽度,texelSize.x：一个像素的宽度,相减：得到第一个像素中心到最后一个像素中心的距离
                float innerU = halfTexel.x + color.r * (1.0 / (float)lutSize - texelSize.x);
                float v = halfTexel.y + color.g * (1.0 - texelSize.y);
                
                // 第一个切片的U坐标（加上切片偏移）
                float u1 = innerU + blueFloor / (float)lutSize;
                // 第二个切片的U坐标
                float u2 = innerU + blueCeil / (float)lutSize;
                
                // 采样两个相邻的Blue切片
                float3 color1 = SAMPLE_TEXTURE2D_LOD(_LutMap, sampler_LutMap, float2(u1, v), 0).rgb;
                float3 color2 = SAMPLE_TEXTURE2D_LOD(_LutMap, sampler_LutMap, float2(u2, v), 0).rgb;
                
                // 在两个切片之间线性插值
                float3 lutColor = lerp(color1, color2, blueFrac);
                
                return lutColor;
            }


            // ----------------------- BRDF -----------------------
            float D_DistributionGGX(float NDotH, float roughness)
            {
                float a2 = roughness * roughness;
                float NDotH2 = NDotH * NDotH;
                float numerator = a2;
                float denominator = NDotH2 * (a2 - 1.0) + 1.0;
                denominator = PI * denominator * denominator;
                return numerator / max(denominator, 0.001);
            }

            float3 F_FrenelSchlick(float NdotV, float3 F0)
            {
                return F0 + (1.0 - F0) * pow(1.0 - NdotV, 5.0);
            }

            float GeometrySchlickGGX(float a, float roughness)
            {
                float r = roughness + 1.0;
                float k = r * r / 8.0;
                float numerator = a;
                float denominator = a * (1.0 - k) + k;
                return numerator / max(denominator, 0.001);
            }

            float G_GeometrySmith(float NdotV, float NdotL, float roughness)
            {
                float ggx1 = GeometrySchlickGGX(NdotV, roughness);
                float ggx2 = GeometrySchlickGGX(NdotL, roughness);
                return ggx1 * ggx2;
            }

            float3 GetSpecularRefine(float3 brdfSpecular, float metallic, float roughness, float NdotH)
            {
                //U：GGX 的 D 项（少了乘 PI），V：金属度/粗糙度
                float roughness2 = roughness * roughness;
                float denom = NdotH * NdotH * (roughness2 - 1.0) + 1.0;
                float U = roughness2 / (denom * denom);
                U = U * roughness2;
                float V = (1.0 - metallic) * roughness;

                float3 specularRefineMap = SAMPLE_TEXTURE2D(
                    _SpecularRefineMap, sampler_SpecularRefineMap, float2(U, V)).rgb;

                brdfSpecular *= specularRefineMap;
                return brdfSpecular;
            }

            float3 EnvBRDFApprox( float3 SpecularColor, float Roughness, float NdotV )
            {
                // [ Lazarov 2013, "Getting More Physical in Call of Duty: Black Ops II" ]
                // Adaptation to fit our G term.
                const half4 c0 = { -1, -0.0275, -0.572, 0.022 };
                const half4 c1 = { 1, 0.0425, 1.04, -0.04 };
                half4 r = Roughness * c0 + c1;
                half a004 = min( r.x * r.x, exp2( -9.28 * NdotV ) ) * r.x + r.y;
                half2 AB = half2( -1.04, 1.04 ) * a004 + r.zw;

                // Anything less than 2% is physically impossible and is instead considered to be shadowing
                // Note: this is needed for the 'specular' show flag to work, since it uses a SpecularColor of 0
                AB.y *= saturate( 50.0 * SpecularColor.g );

                return SpecularColor * AB.x + AB.y;
            }


            float GetRimLightMask(float offset,float softness,float3 pos,float3 normal,float3 RimLightDir)
            {
                float NdotL = dot(normal,normalize(RimLightDir));
                //通过物体在世界空间中的位置，控制边缘光出现在哪里
                float rimPosMask = smoothstep(offset - softness,offset + softness ,pos.x);
                //通过物体表面的朝向，控制哪些方向的表面能够产生边缘光
                float rimDirMask = smoothstep(offset - softness,offset + softness ,NdotL);
                float mask = rimPosMask * rimDirMask;
                return mask;
            }

            float3 GetRimLightColor(float3 albedo,float3 posWS,float3 normalWS,float3 viewDir,float depthRimOffset,float depthRimIntensity,float depthRimLerp,float rimOffset,float power,float rimIntensity,
                                   float shadowAtten,float ao,float mask,float3 rimColor)
            {
                //获取NoV边缘光：
                float fresnel = saturate(pow(1-saturate(dot(normalWS,float3(viewDir.x + rimOffset,viewDir.y,viewDir.z))),power)*rimIntensity);
                //获取深度边缘光：NdotV只能实现衣服、皮肤这些，像头发的边缘光看起来并不像是NoV来实现的，头发更像是深度边缘光；
                float3 posVS = TransformWorldToView(posWS);
                float3 normalVS = TransformWorldToViewDir(normalWS); 
                float3 normalVSOffset = (posVS.xy + normalVS.xy * depthRimOffset, posVS.z);
                float4 samplePositionCS = TransformWViewToHClip(float4(normalVSOffset,1));

                float4 samplePositionVP = ComputeScreenPos(samplePositionCS);
                samplePositionVP /= samplePositionVP.w;

                float depth = samplePositionCS.z;
                float linearEyeDepth = LinearEyeDepth(depth,_ZBufferParams);

                float offsetDepth = SAMPLE_TEXTURE2D(_CameraDepthTexture,sampler_CameraDepthTexture,linearEyeDepth);
                float linearEyeOffsetDepth = LinearEyeDepth(offsetDepth, _ZBufferParams);
                float rimLightDepth = saturate(linearEyeOffsetDepth - linearEyeDepth) * depthRimIntensity;

                float3 rimLightAbledo = albedo;
                float rimLightRange = saturate(rimLightDepth + fresnel) * saturate(shadowAtten * ao) * mask;
                float3 riamLightColor = rimLightAbledo * rimLightRange * rimColor.rgb;
                return riamLightColor;
            }

            v2f vert (appdata v)
            {
                v2f o;
                o.uv.xy = v.uv0;
                o.uv.zw = v.uv1;
                o.vertex = TransformObjectToHClip(v.vertex.xyz);
                o.posWS = TransformObjectToWorld(v.vertex.xyz);
                o.screenPos = ComputeScreenPos(o.vertex);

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

                //Effects
                float3 effectsColor = 0.0;
                #ifdef _EFFECTSENABLE_ON
                    float4 EffectsMap = SAMPLE_TEXTURE2D(_EffectsMap,sampler_EffectsMap,i.uv.zw);
                    effectsColor = EffectsMap.rgb * _EffectsColor.rgb;
                #endif

                //shadow（逐物体阴影：世界坐标 → 光源裁剪空间 → 对比深度）
                float3 shadow = 1;
                if (_PerObjectShadowStrength > 0.001)
                {
                    float4 shadowCS = mul(_PerObjectShadowMatrix, float4(i.posWS, 1.0));
                    float3 shadowNDC = shadowCS.xyz / shadowCS.w;
                    float2 shadowUV = shadowNDC.xy * 0.5 + 0.5;

                    float storedDepth = SAMPLE_TEXTURE2D(_PerObjectShadowMap, sampler_PerObjectShadowMap, shadowUV).r;
                    bool inside = all(shadowUV >= 0.0) && all(shadowUV <= 1.0);
                    bool occluded = inside && (shadowNDC.z - _PerObjectShadowBias > storedDepth);

                    shadow = occluded ? 0.0 : 1.0;
                    shadow = lerp(float3(1.0, 1.0, 1.0), shadow, _PerObjectShadowStrength);
                }

                Light light = GetMainLight(TransformWorldToShadowCoord(i.posWS.xyz));//阴影贴图是从光源视角生成的，所以我们需要把posWS转换到光源对应的阴影空间。
                float3 viewDir = normalize(_WorldSpaceCameraPos.xyz-i.posWS.xyz);
                float3 halfDir = normalize(viewDir + light.direction);
                float3 reflectDir = normalize(reflect(-viewDir, normalWS.xyz));
                float NdotH = saturate(dot(normalWS.xyz, halfDir));
                float NdotL = saturate(dot(normalWS.xyz, light.direction));
                float NdotV = saturate(dot(normalWS.xyz, viewDir));

                // Ramp:这个A通道后续会拿来做亮暗颜色分层。
                float rampUV = NdotL * 0.5 + 0.5;
                float4 rampColor = SAMPLE_TEXTURE2D(_RampMap, sampler_RampMap, float2(rampUV, 0.5));
                rampColor.rgb =  lerp(float3(1.0, 1.0, 1.0), rampColor.rgb, _RampStrength);

                // ----------------------- direct diffuse start -----------------------
                //亮/暗基础色 + LUT
                float3 albedoColor_Light = pow(saturate(albedoColor), _AlbedoStrength);
                float3 albedoColor_Dark = albedoColor_Light * _AlbedoDarkStrength;
                #ifdef _APPLYLUTENABLE_ON
                //LUT（颜色查找表）:根据当前颜色，查找经过艺术化调整后的新颜色
                    albedoColor_Dark = lerp(albedoColor, ApplyLut2D(TEXTURE2D_ARGS(_LutMap, sampler_LutMap), albedoColor, 32), _LutStrength) * _AlbedoDarkStrength;
                #endif
                float grey = dot(albedoColor_Dark, float3(0.2126, 0.7152, 0.0722));
                albedoColor_Dark = lerp(grey.xxx, albedoColor_Dark, _AlbedoDarkSaturation);

                float kd = 0.96*(1-metallic);//就算非金属依旧会有0.04的反射
                float3 brdfDiffuse_Light = kd*albedoColor_Light;
                float3 brdfDiffuse_Dark = kd*albedoColor_Dark;

                float lightAndDarkRamp = min(min(shadow.r, ao), rampColor.a);
                float3 brdfDiffuse  = lerp(brdfDiffuse_Dark,brdfDiffuse_Light,lightAndDarkRamp)*rampColor.rgb;
                float3 baseDiffuseLighting = brdfDiffuse * INV_PI * NdotL* light.shadowAttenuation;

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

                float3 baseSpecularLighting = numerator / denominator * light.color.rgb * light.shadowAttenuation;

                float3 directLighting = baseDiffuseLighting + baseSpecularLighting;

                 // ----------------------- indirect diffuse start ----------------------
                float3 SH = SampleSH(normalWS.xyz);
                float3 indirectDiffuseLighting = saturate(SH*brdfDiffuse);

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
                float rimMask = GetRimLightMask(_RimOffset,_RimSoftness,i.posWS,normalWS,_RimLightDir.xyz);
                float3 rimColor = GetRimLightColor(albedoColor,i.posWS,normalWS,viewDir,_DepthRimOffset,_DepthRimIntensity,_DepthRimLerp,_FresnelRimOffset,_FresnelRimPower,_FresnelRimIntensity,
                                                   light.shadowAttenuation,ao,rimMask,_RimColor);

                float3 finalColor = directLighting + indirectLighting + rimColor + emissiveColor + effectsColor;
                return float4(finalColor, 1);
            }
            ENDHLSL
        }

    }
}
