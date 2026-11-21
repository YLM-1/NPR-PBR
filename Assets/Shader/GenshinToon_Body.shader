Shader "GenshinToon/Body"
{
    Properties
    {
        // _Bright("Bright",Range(0,2))=0
        [Header(Textures)]
        _BaseMap("Base Map",2D)="white"{}
        _LightMap("Light Map",2D)="white"{}
        [Toggle(_USE_LIGHTMAP_AO)] _UseLightMapAO("Use LightMap AO",Range(0,1))=1

        [Header(Ramp Shadow)]
        _RampTex("Ramp Map",2D)="white"{}
        [Toggle(_USE_RAMP_SHADOW)] _UseRampShadow("Use RampMap Shadow",Range(0,1))=1
        _ShadowRampWidth("Shadow Ramap Width",Float)=1
        _ShadowPosition("Shadow Position",Float)=0.55
        _ShadowSoftness("Shadow Softness",Float)=0.5
        [Toggle] _UseRampShadow2("Use RampMap Shadow2",Range(0,1))=1
        [Toggle] _UseRampShadow3("Use RampMap Shadow3",Range(0,1))=1
        [Toggle] _UseRampShadow4("Use RampMap Shadow4",Range(0,1))=1
        [Toggle] _UseRampShadow5("Use RampMap Shadow5",Range(0,1))=1

        [Header(Lighting Option)]
        _DayorNight("Day or Light",Range(0,1))=0

        [Header(Spec Option)]
        _SpecPower("Spec Power",Float)=1
        _SpecScale("Spec Scale",Float)=1

        [Header(Metallic Option)]
        [Toggle(_USE_METALLIC)] _UseMetallic("Use Metallic",Range(0,1))=1
        _MetallicMatcap("Metallic Matcap",2D)="white"{}
        _MetallicMatmapBrightness("Metallic Matmap Brightness",Float)=1
        _MetallicColor("Metallic Color",Color)=(1,1,1,1)

        [Header(Fresnel Options)]
        [Toggle(_USE_FRESNEL)] _UseFresnel ("Use Fresnel", Range(0, 1)) = 1
        _FresnelColor ("Fresnel Color", Color) = (1, 1, 1, 1)
        _FresnelPower ("Fresnel Power", Range(0,10)) = 1.5
        _FresnelScale ("Fresnel Scaler", Range(0,1)) = 0.02

        [Header(Emission Option)]
        [Toggle(_USE_Emission)] _UseEmission("Use Emission",Range(0,1))=1
        _Flicker("flicker",Float)=1
        _EmissionScale("Emission Scale",Float)=1

        [Header(Outline Option)]
        [Toggle(_USE_OUTLINE)] _UseOutLine("Use OutLine",Range(0,1))=1
        _OutLineWidth("Out Line Width",Float)=1
        _OutLineColor("Out Line Color",Color)=(0,0,0,1)
    }
    SubShader
    {
      Tags{
            "RenderPipeline"="UniversalRenderPipeline"
            "RenderType"="Opaque"
          }

      HLSLINCLUDE
      #pragma multi_compile _MAIN_LIGHT_SHADOWS 
      #pragma multi_compile _MAIN_LIGHT_SHADOWS_CASCADE
      #pragma multi_compile _MAIN_LIGHT_SHADOWS_SCREEN // 主光源阴影屏幕空间

      #pragma multi_compile_fragment _LIGHT_LAYERS // 光照层
      #pragma multi_compile_fragment _LIGHT_COOKIES // 光照饼干
      #pragma multi_compile_fragment _SCREEN_SPACE_OCCLUSION // 屏幕空间遮挡
      #pragma multi_compile_fragment _ADDITIONAL_LIGHT_SHADOWS // 额外光源阴影
      #pragma multi_compile_fragment _SHADOWS_SOFT // 阴影软化

      #pragma shader_feature_local _USE_LIGHTMAP_AO//AO开关
      #pragma shader_feature_local _USE_RAMP_SHADOW//色阶阴影开关
      #pragma shader_feature_local _USE_FRESNEL//菲涅尔开关
      #pragma shader_feature_local _USE_METALLIC//金属度和非金属高光强度控制
      #pragma shader_feature_local _USE_Emission//自发光开关
      #pragma shader_feature_local _USE_OUTLINE//描边

      #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
      #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"


      CBUFFER_START(UnityPerMaterial)
      float _ShadowRampWidth;
      float _ShadowPosition;
      float _ShadowSoftness;
      float _UseRampShadow2;
      float _UseRampShadow3;
      float _UseRampShadow4;
      float _UseRampShadow5;
      float _DayorNight;
      float4 _FresnelColor;
      float _FresnelPower;
      float _FresnelScale;
      float _MetallicMatmapBrightness;
      float4 _MetallicColor;
      float _SpecPower;
      float _SpecScale;
      float _Flicker;
      float _EmissionScale;
      float _OutLineWidth;
      float4 _OutLineColor;
      //float _Bright;
      CBUFFER_END

      TEXTURE2D(_BaseMap);
      SAMPLER(sampler_BaseMap);

      TEXTURE2D(_LightMap);
      SAMPLER(sampler_LightMap);

      TEXTURE2D(_RampTex);
      SAMPLER(sampler_RampTex);

      TEXTURE2D(_MetallicMatcap);
      SAMPLER(sampler_MetallicMatcap);

      struct Universalappdata
      {
          float4 vertex:POSITION;
          float2 uv0:TEXCOORD0;
          float2 uv1:TEXCOORD1;
          float3 normal:NORMAL;
          float4 color:COLOR;
       };

       struct Universalv2f
       {
           float4 pos:SV_POSITION;
           float2 uv0:TEXCOORD0;
           float3 worldNormal:TEXCOORD1;
           float4 color:TEXCOORD2;
           float3 worldPos:TEXCOORD3;
           float3 viewNormal:TEXCOORD4;
        };
           
        float RampShadowID(float input, float useShadow2, float useShadow3, float useShadow4, float useShadow5,  float shadowValue1, float shadowValue2, float shadowValue3, float shadowValue4, float shadowValue5)
        {
           
            float v1 = step(0.6, input) * step(input, 0.8); 
            float v2 = step(0.4, input) * step(input, 0.6); 
            float v3 = step(0.2, input) * step(input, 0.4); 
            float v4 = step(input, 0.2);                  

            
            float blend12 = lerp(shadowValue1, shadowValue2, useShadow2);
            float blend15 = lerp(shadowValue1, shadowValue5, useShadow5);
            float blend13 = lerp(shadowValue1, shadowValue3, useShadow3);
            float blend14 = lerp(shadowValue1, shadowValue4, useShadow4);

            
            float result = blend12;               
            result = lerp(result, blend15, v1);    
            result = lerp(result, blend13, v2);    
            result = lerp(result, blend14, v3);   
            result = lerp(result, shadowValue1, v4); 

            return result;
         }

        float4 frag(Universalv2f i):SV_Target
        {
              Light light=GetMainLight();
              float4 vertexColor=i.color;

              float3 N=normalize(i.worldNormal);
              float3 L=normalize(light.direction);
              float3 V=normalize(_WorldSpaceCameraPos-i.worldPos);
              float3 H=normalize(L+V);

              float4 baseMap=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv0);

              //r->区分金属度和非金属的高光强度
              //g->AO
              //b->非金属高光阈值和金属高光强度。
              // a->ramp的v通道
              float4 lightMap=SAMPLE_TEXTURE2D(_LightMap,sampler_LightMap,i.uv0);

              //half_lambert
              float LdotN=dot(N,L);
              float half_LdotN=LdotN*0.5+0.5;
              half_LdotN*=half_LdotN;
              float half_lambert=half_LdotN;
              //float lambertstep=smoothstep(0.1,0.3,half_lambert);
              //float shadowFactor=lerp(0,half_lambert,lambertstep);

              //AO
              float ambient=0;
              #if _USE_LIGHTMAP_AO
              ambient=lightMap.g; //阴影阈值
              #endif
            

              //Shadow
              float shadow=(ambient+half_lambert)*0.5;
              //阴影区域有的不太干净，亮暗对比更加明显
              shadow=lerp(shadow,1,step(0.95,ambient));
              shadow=lerp(shadow,0,step(ambient,0.05));

              float isShadowArea=step(shadow,_ShadowPosition);
              //float shadowPosition=(_ShadowPosition-shadowFactor)/_ShadowPosition;
              float shadowDepth=saturate((_ShadowPosition-shadow)/_ShadowPosition);
              shadowDepth=pow(shadowDepth,_ShadowSoftness);

              float rampWidthFactor=vertexColor.g*2*_ShadowRampWidth;
             
              //Ramp
              float rampU=1-saturate(shadowDepth/rampWidthFactor);
              float rampID=RampShadowID(lightMap.a,_UseRampShadow2,_UseRampShadow3,_UseRampShadow4,_UseRampShadow5,1,2,3,4,5);//根据ramp.a选择ID
              float rampV=0.45-(rampID-1)*0.1;//官方
              float2 rampDayUV=float2(rampU,rampV+0.5);
              float3 rampDayColor=SAMPLE_TEXTURE2D(_RampTex,sampler_RampTex,rampDayUV).rgb;
              float2 rampNightUV=float2(rampU,rampV);
              float3 rampNightColor=SAMPLE_TEXTURE2D(_RampTex,sampler_RampTex,rampNightUV).rgb;
              float3 rampColor=lerp(rampDayColor,rampNightColor,_DayorNight);

              #if _USE_RAMP_SHADOW
                  float3 finalLightColor=baseMap.rgb*rampColor*(isShadowArea?1:1.2);
              #else
                   float3 finalLightColor=baseMap.rgb*half_lambert*(shadow+0.2);
              #endif

              //Specular
              float NdotH=saturate(dot(N,H));
              float spec=pow(NdotH,_SpecPower)*_SpecScale;
              spec*=lightMap.r;
              spec*=lightMap.b;
              float3 specColor=spec*baseMap.rgb;//元神高光部分是固有色，所以要乘BaseColor
              float specMask=1-isShadowArea;
              specColor= specColor*specMask;
          

              // Metallic
              float metallicMask=0;
              float3 matmapColor=0;
              #if _USE_METALLIC
              {
                  metallicMask=1-step(lightMap.r,0.9);//遮罩区分1金属，0非金属
                  float2 matmapUV=i.viewNormal.xy*0.5+0.5;
                  matmapColor=SAMPLE_TEXTURE2D(_MetallicMatcap,sampler_MetallicMatcap,matmapUV);
                  matmapColor=lerp(_MetallicColor,baseMap.rgb,matmapColor);
                  matmapColor=lerp(0,matmapColor,metallicMask);
              }
              #endif
             
              //Fresnel
              float3 fresnelColor=0;
              #if _USE_FRESNEL
                  float fresnel=1-saturate(dot(N,V));
                  fresnel=pow(fresnel,_FresnelPower);
                  fresnel=step(0.5,fresnel)*_FresnelScale;
                  fresnelColor=fresnel*_FresnelColor.rgb*baseMap.rgb;
              #endif

              float3 EmissionColor=0;
              #if _USE_Emission
              //Emission
              float emissMask=smoothstep(0,1,baseMap.a);
              float emission=(sin(_Time.w*_Flicker)*0.5+0.5)*_EmissionScale;
              EmissionColor=emission*baseMap.rgb*emissMask;
              #endif

             //float3 fianlColor=specColor+matmapColor;
             float3 fianlColor=finalLightColor*step(lightMap.r, 0.9)+matmapColor+fresnelColor+EmissionColor+specColor;
              // float3 fianlColor=matmapColor+fresnelColor+specColor;
              return float4(fianlColor,1);

        }

      ENDHLSL


        Pass
        {
          Name "UniversalForward"
          Tags{"LightMode"="head" }
          Cull Back

          HLSLPROGRAM
          #pragma vertex vert
          #pragma fragment frag

          Universalv2f vert(Universalappdata v)
          {
              Universalv2f o;
              o.pos=TransformObjectToHClip(v.vertex.xyz);
              o.worldPos=TransformObjectToWorld(v.vertex.xyz);
              o.uv0=v.uv0;
              o.worldNormal=TransformObjectToWorldNormal(v.normal);
              float3 viewNormal = mul((float3x3)GetWorldToViewMatrix(), o.worldNormal);
              o.viewNormal=normalize(viewNormal);
              o.color=v.color;
              return o; 
          }

          ENDHLSL
        }
        Pass
        {
          Name "UniversalBack"
          Tags{"LightMode"="back" }
          Cull Front

          HLSLPROGRAM
          #pragma vertex vert
          #pragma fragment frag

          Universalv2f vert(Universalappdata v)
          {
              Universalv2f o;
              o.pos=TransformObjectToHClip(v.vertex.xyz);
              o.uv0=v.uv1;
              o.worldNormal=TransformObjectToWorldNormal(v.normal);
              o.color=v.color;
              return o; 
          }
          ENDHLSL
        }

        Pass
        {
          Name "OutLine"
          Tags{"LightMode"="edge" }
          Cull Front // 剔除正面，只渲染背面，从而把外扩后的壳露在外面

          HLSLPROGRAM
          #pragma vertex vert
          #pragma fragment frag

          struct Outlinedata
          {
              float4 vertex:POSITION;
              float2 uv:TEXCOORD0;
              float3 normal:NORMAL;
              float4 color:COLOR;
          };

          struct OutlineV2f
          {
              float4 posCS:SV_POSITION;
              float2 uv:TEXCOORD0;
          };

          OutlineV2f vert(Outlinedata v)
          {
            OutlineV2f o;
            o.uv = v.uv;

            // 1. 将顶点和法线转到世界空间
            float3 posWS = TransformObjectToWorld(v.vertex.xyz);
            float3 normalWS = TransformObjectToWorldNormal(v.normal);

            // 2. 转换到观察空间 (View Space)
            float3 posVS = TransformWorldToView(posWS);
            float3 normalVS = TransformWorldToViewDir(normalWS);
            normalVS.z=-0.5;

            // 3. 法线外扩核心
            posVS.xy += normalVS.xy * _OutLineWidth * 0.01*v.color.a;

            // 4. 将外扩后的观察空间坐标，通过投影矩阵转换到裁剪空间，并赋值给输出的变量
            o.posCS = mul(GetViewToHClipMatrix(), float4(posVS, 1.0));
            return o;
          }

          float4 frag(OutlineV2f i) : SV_Target
          {
              return _OutLineColor;
          }
           ENDHLSL
         }

        //UsePass "Hidden/ShowVertexColor/OutLine"

    

        Pass
        {
            Name "ShadowCaster"
            Tags{"LightMode"="ShadowCaster"}
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Off

            HLSLPROGRAM
            #pragma multi_compile_instancing // 启用GPU实例化编译
            #pragma multi_compile _ DOTS_INSTANCING_ON // 启用DOTS实例化编译
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW // 启用点光源阴影

            #pragma vertex vert
            #pragma fragment frag

            float3 _LightDirection;
            float3 _LightPosition;

            struct appdata
            {
                float4 vertex:POSITION;
                float3 normal:NORMAL;
             };

             struct v2f
             {
                 float4 pos:SV_POSITION;
                 float3 normal:TEXCOORD0;
              };

             // 将阴影的世界空间顶点位置转换为适合阴影投射的裁剪空间位置
             float4 GetShadowPositionHClip(appdata input)
            {
            float3 positionWS = TransformObjectToWorld(input.vertex.xyz); // 将本地空间顶点坐标转换为世界空间顶点坐标
            float3 normalWS = TransformObjectToWorldNormal(input.normal); // 将本地空间法线转换为世界空间法线

            #if _CASTING_PUNCTUAL_LIGHT_SHADOW // 点光源
                 float3 lightDirectionWS = normalize(_LightPosition - positionWS); // 计算光源方向
            #else // 平行光
                  float3 lightDirectionWS = _LightDirection; // 使用预定义的光源方向
             #endif

             float4 positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDirectionWS)); // 应用阴影偏移

             // 根据平台的Z缓冲区方向调整Z值
             #if UNITY_REVERSED_Z // 反转Z缓冲区
                 positionCS.z = min(positionCS.z, UNITY_NEAR_CLIP_VALUE); // 限制Z值在近裁剪平面以下
             #else // 正向Z缓冲区
                  positionCS.z = max(positionCS.z, UNITY_NEAR_CLIP_VALUE); // 限制Z值在远裁剪平面以上
             #endif

              return positionCS; // 返回裁剪空间顶点坐标
             }

            v2f vert(appdata v)
            {
                v2f o;
                o.pos=GetShadowPositionHClip(v);
                return o;
            }

            float4 frag(v2f i):SV_Target
            {
                return 0;
            }

            ENDHLSL
         }

    }
}
