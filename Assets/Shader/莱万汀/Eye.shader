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
        _OutLineOffset("描边宽度",Range(0,1)) = 0.1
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
            Name "OutLine"
            Tags {"LightMode" = "SRPDefaultUnlit"}

            Cull Off
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM
            #pragma vertex edgeVertex
            #pragma fragment edgeFrag

            struct edgedata
            {
                float4 vertex : POSITION;
                float3 normalOS : NORMAL;
                float2 packedXY : TEXCOORD2; // mesh.uv3
                float2 packedZ : TEXCOORD3;  // mesh.uv4
            };

            struct edgev2f
            {
                float4 vertex : SV_POSITION;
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
            CBUFFER_END

            edgev2f edgeVertex (edgedata v)
            {
                edgev2f o;

                float3 packed = float3(v.packedXY, v.packedZ.x);
                float lenSq = dot(packed, packed);
                float3 smoothNormalOS = lenSq > 1e-8 ? packed * rsqrt(lenSq) : normalize(v.normalOS);

                float3 positionWS = TransformObjectToWorld(v.vertex.xyz);
                float3 positionVS = TransformWorldToView(positionWS);
                float4 positionCS = TransformWViewToHClip(positionVS);

                float3 normalWS = normalize(TransformObjectToWorldNormal(smoothNormalOS));
                float3 normalVS = normalize(TransformWorldToViewDir(normalWS));

                // 把 _OutLineOffset * 0.01 的 NDC 宽度换算成当前深度下的视空间宽度
                float widthVS = (_OutLineOffset * 0.01) * positionCS.w / UNITY_MATRIX_P[1][1];

                // 将法线投影到屏幕平面；法线几乎正对相机时，用屏幕径向方向兜底
                float2 normalDir = normalVS.xy;
                float normalDirLen = length(normalDir);

                float2 radialDir = positionVS.xy;
                float radialDirLen = length(radialDir);
                radialDir = radialDirLen > 1e-5 ? radialDir / radialDirLen : float2(0, 1);
                normalDir = normalDirLen > 1e-5 ? normalDir / normalDirLen : radialDir;

                float normalBlend = smoothstep(0.05, 0.35, normalDirLen);
                float2 outlineDir = normalize(lerp(radialDir, normalDir, normalBlend) + 1e-6);

                float3 offsetVS;
                offsetVS.xy = outlineDir * widthVS;
                offsetVS.z = abs(normalVS.z) * widthVS + widthVS * 4.0;

                positionVS += offsetVS;
                o.vertex = TransformWViewToHClip(positionVS);

                return o;
            }

            float4 edgeFrag(edgev2f i) : SV_Target
            {
                return float4(0, 0, 0, 1);
            }
            ENDHLSL
        }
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
