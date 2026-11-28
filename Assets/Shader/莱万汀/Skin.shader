Shader "Unlit/Skin"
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

        [HDR]_RimColor("边缘光颜色",Color) = (1,1,1,1)
        _DepthRimLerp("边缘光混合",Range(0,1)) = 0.7
        _DepthRimIntensity("边缘光深度差强度",Range(0,1))=1
        _FresnelRimOffset("边缘光偏移范围",Float)=0.2
        _FresnelRimPower("边缘补光范围",Float) = 5
        _FresnelRimIntensity("边缘补光强度",Range(0,1))=1
        _RimOffset("遮罩偏移", Range(-1.0, 1.0)) = 1.0
        _RimSoftness("遮罩软硬", Range(0.0, 1.0)) = 1.0
        _RimLightMask("Rim Light Mask", 2D) = "white" {}
        _RimLightDir("边缘光方向",Vector) = (0,0,0,0)

        _NormalMap ("法线贴图",2D) = "bump"{}
        _NormalStrength("法线强度",Range(0,1)) = 1

        _RampMap("Ramp贴图",2D) = "white"{}
        _RampStrength("Ramp强度", Range(0.0, 1.0)) = 1.0

        _SSSColor("sss的颜色",Color) = (1,1,1,1)
        _SSSRange("sss范围",Range(0,1)) = 1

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

            TEXTURE2D(_LutMap);
            SAMPLER(sampler_LutMap);

            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);

            TEXTURE2D(_RampMap);
            SAMPLER(sampler_RampMap);

            TEXTURE2D(_CameraDepthTexture);
            SAMPLER(sampler_CameraDepthTexture);

            TEXTURE2D(_RimLightMask);
            SAMPLER(sampler_RimLightMask);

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

            float GetRimLightMask(float offset,float softness,float3 pos,float3 normal,float3 RimLightDir)
            {
                float3 rimDir = RimLightDir * rsqrt(max(dot(RimLightDir, RimLightDir), 1e-8));
                float NdotL = dot(normal,rimDir);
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
                float3 normalVSOffset = float3(posVS.xy + normalVS.xy * depthRimOffset, posVS.z);
                float4 samplePositionCS = TransformWViewToHClip(normalVSOffset);

                float4 samplePositionVP = ComputeScreenPos(samplePositionCS);
                samplePositionVP /= samplePositionVP.w;

                float4 positionCS = TransformWViewToHClip(posVS);
                float depth = positionCS.z / positionCS.w;
                float linearEyeDepth = LinearEyeDepth(depth, _ZBufferParams);

                float offsetDepth = SAMPLE_TEXTURE2D(_CameraDepthTexture, sampler_CameraDepthTexture, samplePositionVP.xy).r;
                float linearEyeOffsetDepth = LinearEyeDepth(offsetDepth, _ZBufferParams);
                float rimLightDepth = saturate(linearEyeOffsetDepth - linearEyeDepth) * depthRimIntensity;

                float3 rimLightAlbedo = lerp(0.25, albedo, depthRimLerp);
                float rimLightRange = saturate(rimLightDepth + fresnel) * saturate(shadowAtten * ao) * mask;
                return rimLightAlbedo * rimLightRange * rimColor;
            }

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

                float3 albedoColor_Light = pow(albedoColor,_AlbedoStrength);
                float3 albedoColor_Dark = albedoColor_Light*_AlbedoDarkStrength;

                #ifdef _APPLYLUTENABLE_ON
                albedoColor_Dark = lerp(albedoColor, ApplyLut2D(TEXTURE2D_ARGS(_LutMap, sampler_LutMap), albedoColor, 32), _LutStrength) * _AlbedoDarkStrength;
                #endif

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
