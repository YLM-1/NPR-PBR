Shader "Unlit/Hair"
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
        _UpLightOffset("顶光偏移", Range(-2.0, 2.0)) = 1.0
        _UpLightColor("顶光颜色",Color) = (1,1,1,1)
        [Toggle(_APPLYLUTENABLE_ON)] _ApplyLutEnable("应用LUT",Float)= 0
        _LutMap("LUT贴图",2D)="white"{}
        _LutStrength("LUT强度",Range(0,1))= 1

        [Sapce]
        [Header(Mask)]
        _HairMask("头发遮罩",2D) = "white"{}
        _HairLine("头发线条",2D) = "white"{}
        _HairLineColor("头发线条颜色",Color) = (1,1,1,1)

        [Space]
        [Header(Anisotropic)]
        _AnisotropicMap("各向异性贴图",2D) = "white"{}
        _AnisotropicStrength("Anisotropic Strength", Float) = 1.0
        _AnisotropicOffset("Anisotropic Offset", Float) = 0.0
        _AnisotropicOffsetBack("Anisotropic Offset Back", Float) = 0.0
        _AnisotropicRange("Anisotropic Range", Range(0,1000)) = 400
        _CutOffset("Cut Offset", Range(-1,1)) = 1.0
        _CutOffsetBack("Cut Offset Back", Range(-1,1)) = 1.0

        [HDR] _OuterSpecularColor("外圈高光颜色", Color) = (0.0, 0.0, 0.0, 0.0)
        [HDR] _InsideSpecularColor("内圈高光颜色", Color) = (0.0, 0.0, 0.0, 0.0)

         _RoughnessStrength("粗糙度", Range(0.0, 1.0)) = 1.0
        [HDR]_EnvColor("Env Color", Color) = (0,0,0,0)
        _EnvLightStrength("Env Light Strength", Range(0.0, 1.0)) = 1.0
         _AOStrength("头发阴影强度",Range(0,1)) = 1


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

        _NormalMap ("法线贴图",2D) = "bump"{}
        _NormalStrength("法线强度",Range(0,1)) = 1

        _RampMap("Ramp贴图",2D) = "white"{}
        _RampStrength("Ramp强度", Range(0.0, 1.0)) = 1.0

        _ShadowStrength("阴影强度", Range(0, 1)) = 1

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
            float _AOStrength;
            float4 _HairLineColor;
            float _UpLightOffset;
            float4 _UpLightColor;
            float _AnisotropicStrength;
            float _AnisotropicOffset;
            float _AnisotropicOffsetBack;
            float _AnisotropicRange;
            float _CutOffset;
            float _CutOffsetBack;
            float4 _OuterSpecularColor;
            float4 _InsideSpecularColor;
            float _RoughnessStrength;
            float4 _EnvColor;
            float _EnvLightStrength;
            float _ShadowStrength;
            float _OutLineOffset;
            float _ZBias;
            float4 _OutLineColor;
            CBUFFER_END

            float3 _FaceUp;

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);

            TEXTURE2D(_RampMap);
            SAMPLER(sampler_RampMap);


            TEXTURE2D(_HairMask);
            SAMPLER(sampler_HairMask);

            TEXTURE2D(_HairLine);
            SAMPLER(sampler_HairLine);

            TEXTURE2D(_AnisotropicMap);
            SAMPLER(sampler_AnisotropicMap);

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

                //Mask
                float4 hairMask = SAMPLE_TEXTURE2D(_HairMask,sampler_HairMask,i.uv);
                float hairLine = SAMPLE_TEXTURE2D(_HairLine,sampler_HairLine,i.uv).r;
                float hairFront = hairMask.r;//前发/后发分区，驱动高光切换
                float specularMask = hairMask.g ;//高光遮罩
                float ao = lerp(1,max(hairMask.b,hairMask.a),_AOStrength);

                //Normal
                float4 normalMap = SAMPLE_TEXTURE2D(_NormalMap,sampler_NormalMap,i.uv);

                //normalTS:细节法线 → 参与光照
                float3 normalTS;
                normalTS.xy = (normalMap.rg*2-1)*_NormalStrength;
                normalTS.z = sqrt(saturate(1.0 - dot(normalTS.xy, normalTS.xy)));
                float3 normalWS = normalize(mul(TBN,normalTS));

                //softNormalTS：平滑法线 → 用于高光/rim（关键：让高光形状稳定、不受细节法线干扰）
                float3 normalSoftTS;
                normalSoftTS.xy = (normalMap.ba*2-1)*_NormalStrength;
                normalSoftTS.z = sqrt(saturate(1.0 - dot(normalSoftTS.xy,normalSoftTS.xy)));
                float3 normalSoftWS = normalize(mul(TBN,normalSoftTS));
                
                Light light = GetMainLight(TransformWorldToShadowCoord(i.posWS.xyz));//阴影贴图是从光源视角生成的，所以我们需要把posWS转换到光源对应的阴影空间。
                float3 viewDir = normalize(_WorldSpaceCameraPos.xyz-i.posWS.xyz);
                float NdotL = saturate(dot(normalWS.xyz, light.direction));
                float NdotV = saturate(dot(normalWS.xyz, viewDir));
                float3 halfDir = normalize(light.direction.rgb+viewDir);
                float3 faceUp = normalize(_FaceUp);
                float3 reflectDir = reflect(viewDir,normalWS);

                // Ramp:这个A通道后续会拿来做亮暗颜色分层。
                float rampUV = NdotL * 0.5 + 0.5;
                float4 rampColor = SAMPLE_TEXTURE2D(_RampMap, sampler_RampMap, float2(rampUV, 0.5));
                rampColor.rgb =  lerp(float3(1.0, 1.0, 1.0), rampColor.rgb, _RampStrength);

                // ----------------------- direct diffuse start -----------------------
                albedoColor = lerp(albedoColor,albedoColor * _HairLineColor.rgb,hairLine);
                float3 albedoColor_Light = pow(albedoColor,_AlbedoStrength);
                float3 albedoColor_Dark = albedoColor_Light;
                #ifdef _APPLYLUTENABLE_ON
                albedoColor_Dark = lerp(albedoColor, ApplyLut2D(TEXTURE2D_ARGS(_LutMap, sampler_LutMap), albedoColor, 32), _LutStrength);
                #endif
                albedoColor_Dark = albedoColor_Dark* _AlbedoDarkStrength;
                float grey = dot(float3(0.2126, 0.7152, 0.0722),albedoColor_Dark);
                albedoColor_Dark = lerp(grey,albedoColor_Dark,_AlbedoDarkSaturation);

                //伪造的“天光/顶光”:让不管主光从哪来、头顶都有一层稳定的软亮部。
                float upNdotL = saturate(dot(normalWS,faceUp)*0.5 + 0.5 + _UpLightOffset);
                float3 upLightColor = albedoColor * _UpLightColor.rgb;
                // 逐物体阴影：用世界坐标采 PerObjectShadowCamera 那张阴影图
                float perObjectShadow = GetPerObjectShadow(i.posWS, normalSoftWS);
                // 调试：输出未乘 _ShadowStrength 的原始遮罩
                //return float4(perObjectShadow.xxx,1);
                perObjectShadow = lerp(1.0, perObjectShadow, saturate(_ShadowStrength));
                float toonMask = lerp(1.0, rampColor.a, saturate(_ShadowStrength));
                float3 diffuseColor = lerp(lerp(albedoColor_Dark,albedoColor_Light,toonMask)*rampColor.rgb,upLightColor,upNdotL);
                float3 baseDiffuseLighting = diffuseColor * light.color * perObjectShadow;
                //return float4(baseDiffuseLighting,1);

                // ----------------------- direct specular start ----------------------
                float  fresnelMask = saturate(dot(normalSoftWS,viewDir));
                fresnelMask = fresnelMask * fresnelMask * fresnelMask;

                float anisotropicMap = SAMPLE_TEXTURE2D(_AnisotropicMap,sampler_AnisotropicMap,i.uv).r;
                float anisotropicNoise = anisotropicMap * 2 - 1;

                //用“另一条平行偏移过的光环”把主高光环刮掉一块，做出“一边柔和、一边有硬切口”的月牙形高光。
                //“这里离光环中心有多近”，环上有值=1，环外=0。

                //前发/后发各选一个“切口离主环多远”
                float cutOffsetLerp = lerp(_CutOffset, _CutOffsetBack,hairFront);//前0，后1
                //前发/后发各选一个“主环在头部的哪个高度”
                float anisotropicOffsetLerp = lerp(_AnisotropicOffset, _AnisotropicOffsetBack, hairFront);
                
                // 切口
                float3 anisotropicCutOffset = normalSoftWS * (anisotropicNoise * _AnisotropicStrength + anisotropicOffsetLerp + cutOffsetLerp);
                float specularCutRange = GetAnisotropicSpecular(normalSoftWS,halfDir, anisotropicCutOffset,_AnisotropicRange);
                float cutSpecularMask = 1- smoothstep(0.0, 0.1, specularCutRange);
                specularMask = saturate(cutSpecularMask * fresnelMask * specularMask * (1.0 - hairLine));

                //主高光
                float3 anisotropicOffset = normalSoftWS * (anisotropicNoise * _AnisotropicStrength + anisotropicOffsetLerp);
                float specularRange = GetAnisotropicSpecular(normalSoftWS, halfDir, anisotropicOffset, _AnisotropicRange);
                
                float3 baseSpecularLighting = specularMask*specularRange*lerp(_OuterSpecularColor.rgb,_InsideSpecularColor.rgb,hairFront); 
                //return float4(baseSpecularLighting,1);
                // ----------------------- indirect diffuse start ----------------------
                float3 environment = SampleSH(normalWS);
                float3 indirectDiffuseLighting = saturate(environment * diffuseColor)*0.5;

                // ----------------------- indirect specular start ----------------------
                float3 specularLD = GlossyEnvironmentReflection(reflectDir, _RoughnessStrength, ao);
                float3 specularDFG = EnvBRDFApprox(specularMask * specularRange, _RoughnessStrength, NdotV);
                float3 indirectSpecularLighting = clamp(0.0, 10.0, specularLD) * specularDFG * _EnvColor.rgb * _EnvLightStrength;
                
                //Rim
                float combinedRimMask = GetRimLightMask(_RimOffset, _RimSoftness, i.posWS, normalWS, _RimLightDir.xyz);
                float rimLightMask = saturate(max(0, dot(normalSoftWS, viewDir)));
                float3 rimColor = GetRimLightColor(albedoColor, i.posWS, normalWS, viewDir,
                                                        _DepthRimOffset, _DepthRimIntensity, _DepthRimLerp,
                                                        _FresnelRimOffset, _FresnelRimPower, _FresnelRimIntensity,
                                                        perObjectShadow, 1.0, combinedRimMask, _RimColor.rgb);
                float3 color = saturate((baseDiffuseLighting + baseSpecularLighting + indirectDiffuseLighting + indirectSpecularLighting + rimColor) * ao);
                //color = saturate((baseDiffuseLighting + baseSpecularLighting + indirectDiffuseLighting + indirectSpecularLighting) *ao);
                return float4(color,1);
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
            float _AOStrength;
            float4 _HairLineColor;
            float _UpLightOffset;
            float4 _UpLightColor;
            float _AnisotropicStrength;
            float _AnisotropicOffset;
            float _AnisotropicOffsetBack;
            float _AnisotropicRange;
            float _CutOffset;
            float _CutOffsetBack;
            float4 _OuterSpecularColor;
            float4 _InsideSpecularColor;
            float _RoughnessStrength;
            float4 _EnvColor;
            float _EnvLightStrength;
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
            float _AOStrength;
            float4 _HairLineColor;
            float _UpLightOffset;
            float4 _UpLightColor;
            float _AnisotropicStrength;
            float _AnisotropicOffset;
            float _AnisotropicOffsetBack;
            float _AnisotropicRange;
            float _CutOffset;
            float _CutOffsetBack;
            float4 _OuterSpecularColor;
            float4 _InsideSpecularColor;
            float _RoughnessStrength;
            float4 _EnvColor;
            float _EnvLightStrength;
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
