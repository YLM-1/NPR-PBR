Shader "Unlit/Eye"
{
    Properties
    {
         [Header(RenderingMode)]
         [KeywordEnum(Eyeball, Eyebrow)] _EyeType ("启用瞳孔渲染模式", Int) = 0

        _BaseMap ("基础色贴图", 2D) = "white" {}
        _AlbedoColor("基础色",Color)= (1,1,1,1)
        _AlbedoStrength("基础色亮部强度",Range(0,10))= 1

        [Header(Specular)]
        _SpecularMask("高光遮罩",2D) = "white"{}
        _SpecularColor("高光颜色",Color) = (1,1,1,1)
        _ParallaxDepth("视差深度",Range(0,1)) = 1

        [Header(MatCap)]
        _EnvMatCap("Env MatCap",2D) = "white"{}
        _EnvMatCapIntensity("Env MatCap Intensity",Float) = 1

        [Header(Reflection MatCap)]
        _RefMatCap("Ref MatCap",2D) = "white"{}
        _RefMatCapIntensity("Ref MatCap Intensity",Float) = 1
        _RefMatCapColor("Ref MatCap Color",Color) = (1,1,1,1)

        [Space]
        _OutLineColor("描边颜色",Color) = (1,1,1,1)
        _OutLineOffset("描边宽度",Range(0,1)) = 0.1
        _ZBias("描边深度偏移", Range(0,0.001)) = 0.0001
    }
    SubShader
    {
        Tags {"RenderPipeline" = "UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry" }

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

            #pragma shader_feature_local _ _EYETYPE_EYEBALL _EYETYPE_EYEBROW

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

            float _ParallaxDepth;
            float _EnvMatCapIntensity;
            float4 _SpecularColor;
            float _RefMatCapIntensity;
            float4 _RefMatCapColor;
            float _OutLineOffset;
            float _ZBias;
            float4 _OutLineColor;
            CBUFFER_END

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            TEXTURE2D(_SpecularMask);
            SAMPLER(sampler_SpecularMask);

            TEXTURE2D(_EnvMatCap);
            SAMPLER(sampler_EnvMatCap);

            TEXTURE2D(_RefMatCap);
            SAMPLER(sampler_RefMatCap);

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

                float3 color = 0;
                float3 baseSpecularLighting = 0;
                float3 indirectSpecularLighting = 0;
                //Albedo
                float4 AlbedoMap = SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv.xy);
                float3 albedoColor = AlbedoMap.rgb * _AlbedoColor.rgb;
                float albedoAlpha = AlbedoMap.a;
                float3 specMask = SAMPLE_TEXTURE2D(_SpecularMask,sampler_SpecularMask,i.uv);
                //return float4(specMask.xxx,1);

                #ifdef _EYETYPE_EYEBALL
                float3 viewDirWS = normalize(_WorldSpaceCameraPos.xyz - i.posWS);
                float3 viewDirTS = normalize(mul(viewDirWS,TBN));                                                                          
                float2 parallaxUV = i.uv + viewDirTS.xy/viewDirTS.z*_ParallaxDepth*0.1;
                parallaxUV = lerp(i.uv,parallaxUV,specMask);//只在高光点有视差

                //------------------ direct Lambert --------------------
                AlbedoMap =SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,parallaxUV);
                albedoColor = lerp(pow(AlbedoMap.rgb * _AlbedoColor.rgb, _AlbedoStrength), AlbedoMap.rgb * _SpecularColor.rgb, specMask);
                albedoAlpha = AlbedoMap.a;

                //------------------ direct Specular --------------------
                baseSpecularLighting = lerp(0.0, SAMPLE_TEXTURE2D(_RefMatCap, sampler_RefMatCap, i.uv.xy).rgb, _RefMatCapIntensity) * _RefMatCapColor.rgb;

                //------------------ indirect specular ------------------
                //采样matMap:利用UV构建假的法线
                float2 centeredUV = (i.uv - 0.5)*2;//0-1转换到-1-1
                float sphereZ = sqrt(max(0.0, 1.0 - dot(centeredUV, centeredUV)));
                float3 fakeNormalTS = normalize(float3(centeredUV.x,centeredUV.y,sphereZ));
                float3 fakeNormalWS = normalize(mul(TBN,fakeNormalTS));
                float3 fakeNormalVS = TransformWorldToView(fakeNormalWS);
                float2 matCapUV = fakeNormalVS.xy * 0.5 + 0.5;
                indirectSpecularLighting = SAMPLE_TEXTURE2D(_EnvMatCap, sampler_EnvMatCap, matCapUV)*_EnvMatCapIntensity;
                
                color = albedoColor + baseSpecularLighting + indirectSpecularLighting;
                #elif _EYETYPE_EYEBROW
                 // Albedo
                 albedoColor = pow(albedoColor, _AlbedoStrength);
                 albedoAlpha = AlbedoMap.a;
                 color = albedoColor;
                #endif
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
            float _ParallaxDepth;
            float _EnvMatCapIntensity;
            float4 _SpecularColor;
            float _RefMatCapIntensity;
            float4 _RefMatCapColor;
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

            float _ParallaxDepth;
            float _EnvMatCapIntensity;
            float4 _SpecularColor;
            float _RefMatCapIntensity;
            float4 _RefMatCapColor;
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
