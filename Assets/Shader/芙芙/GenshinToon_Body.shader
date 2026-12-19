Shader "GenshinToon/Body"
{
    Properties
    {
        [Header(Textures)]
        _BaseMap("Base Map",2D)="white"{}
        _LightMap("Light Map",2D)="white"{}

        [Header(Ramp Shadow)]
        _RampTex("Ramp Map",2D)="white"{}
        [Toggle(_USE_RAMP_SHADOW)] _UseRampShadow("Use RampMap Shadow",Range(0,1))=1
        _ShadowColor("Shadow Color",Color)=(1,1,1,1)
        _RampMapRow0("Ramp Row [ILM.a=0.0]",Range(1,5))=1
        _RampMapRow1("Ramp Row [ILM.a=0.3]",Range(1,5))=4
        _RampMapRow2("Ramp Row [ILM.a=0.5]",Range(1,5))=3
        _RampMapRow3("Ramp Row [ILM.a=0.7]",Range(1,5))=5
        _RampMapRow4("Ramp Row [ILM.a=1.0]",Range(1,5))=2

        [Header(Ramp Shading)]
        _Bright("Bright Range",Range(0,1))=0.99
        _Grey("Grey Range",Range(0,2))=1.14
        _Dark("Dark Range",Range(-1,1))=0.5

        [Header(Lighting Option)]
        _DayorNight("Manual Day(1)/Night(0)",Range(0,1))=1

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
        _OutLineColor0("Outline Color [ILM.a=0.0]",Color)=(1,0,0,1)
        _OutLineColor1("Outline Color [ILM.a=0.3]",Color)=(0,1,0,1)
        _OutLineColor2("Outline Color [ILM.a=0.5]",Color)=(0,0,1,1)
        _OutLineColor3("Outline Color [ILM.a=0.7]",Color)=(1,1,0,1)
        _OutLineColor4("Outline Color [ILM.a=1.0]",Color)=(0.5,0,1,1)
    }
    SubShader
    {
      Tags{"RenderPipeline"="UniversalRenderPipeline" "RenderType"="Opaque"}

      HLSLINCLUDE
      #pragma multi_compile _MAIN_LIGHT_SHADOWS 
      #pragma multi_compile _MAIN_LIGHT_SHADOWS_CASCADE
      #pragma multi_compile _MAIN_LIGHT_SHADOWS_SCREEN // 主光源阴影屏幕空间

      #pragma multi_compile_fragment _LIGHT_LAYERS // 光照层
      #pragma multi_compile_fragment _LIGHT_COOKIES // 光照饼干
      #pragma multi_compile_fragment _SCREEN_SPACE_OCCLUSION // 屏幕空间遮挡
      #pragma multi_compile_fragment _ADDITIONAL_LIGHT_SHADOWS // 额外光源阴影
      #pragma multi_compile_fragment _SHADOWS_SOFT // 阴影软化

      #pragma shader_feature_local _USE_RAMP_SHADOW//色阶阴影开关
      #pragma shader_feature_local _USE_FRESNEL//菲涅尔开关
      #pragma shader_feature_local _USE_METALLIC//金属度和非金属高光强度控制
      #pragma shader_feature_local _USE_Emission//自发光开关
      #pragma shader_feature_local _USE_OUTLINE//描边

      #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
      #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"


      CBUFFER_START(UnityPerMaterial)
      float4 _ShadowColor;
      float _RampMapRow0;
      float _RampMapRow1;
      float _RampMapRow2;
      float _RampMapRow3;
      float _RampMapRow4;
      float _Bright;
      float _Grey;
      float _Dark;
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
      float4 _OutLineColor0;
      float4 _OutLineColor1;
      float4 _OutLineColor2;
      float4 _OutLineColor3;
      float4 _OutLineColor4;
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
       };

       struct Universalv2f
       {
           float4 pos:SV_POSITION;
           float2 uv0:TEXCOORD0;
           float3 worldNormal:TEXCOORD1;
           float3 worldPos:TEXCOORD2;
           float3 viewNormal:TEXCOORD3;
        };
           
        float4 frag(Universalv2f i):SV_Target
        {
              Light light=GetMainLight();

              float3 N=normalize(i.worldNormal);
              float3 L=normalize(light.direction);
              float3 V=normalize(_WorldSpaceCameraPos-i.worldPos);
              float3 H=normalize(L+V);

              float4 baseMap=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv0);

              //R:区分材质  G:光影(0=常暗 0.5=受光 1=常亮)  B:高光细节  A:Ramp枚举
              float4 lightMap=SAMPLE_TEXTURE2D(_LightMap,sampler_LightMap,i.uv0);
              //return float4(lightMap.bbb,1);

              float lambert=dot(N,L);
              float gMask=smoothstep(0.2,0.3,lightMap.g);
              float halfLambert=smoothstep(0.0,_Grey,lambert+_Dark)*gMask;
              float brightMask=step(_Bright,halfLambert);

              //return float4(brightMask.xxx,1);

              float rampRow;//皮肤落在第二行1，4，3，5，2
              rampRow=lerp(_RampMapRow4,_RampMapRow3,step(lightMap.a,0.85));
              rampRow=lerp(rampRow,_RampMapRow2,step(lightMap.a,0.60));
              rampRow=lerp(rampRow,_RampMapRow1,step(lightMap.a,0.40));
              rampRow=lerp(rampRow,_RampMapRow0,step(lightMap.a,0.15));

              float dayV=1.05-rampRow*0.1;
              float nightV=0.55-rampRow*0.1;

              float isDay=_DayorNight;

              float3 rampColor=lerp(SAMPLE_TEXTURE2D_LOD(_RampTex,sampler_RampTex,float2(halfLambert,nightV),0).rgb,
                                    SAMPLE_TEXTURE2D_LOD(_RampTex,sampler_RampTex,float2(halfLambert,dayV),0).rgb,isDay);
            
              //ramp负责阴影颜色，只有阴影区域才用到ramp贴图
              float3 shaded=lerp(rampColor,halfLambert.xxx,brightMask);
              float3 diffuse=baseMap.rgb*shaded;
              //return float4(diffuse,1);
              #if _USE_RAMP_SHADOW
                  float3 finalLightColor=diffuse;
              #else
                  float3 finalLightColor=baseMap.rgb*(halfLambert*0.8+0.2);
              #endif

              //Specular
              float NdotH=saturate(dot(N,H));
              float spec=pow(NdotH,_SpecPower)*_SpecScale;
              spec*=lightMap.r;
              spec*=lightMap.b;
              float3 specColor=spec*baseMap.rgb;//元神高光部分是固有色，所以要乘BaseColor
              specColor= specColor*brightMask;//只有亮面才有高光
    
              // Metallic
              float metallicMask=0;
              float3 matmapColor=0;
              #if _USE_METALLIC
              {
                  metallicMask=1-step(lightMap.r,0.9);//遮罩区分1金属，0非金属
                  float2 matmapUV = i.viewNormal.xy*0.5+0.5;
                  matmapColor=SAMPLE_TEXTURE2D(_MetallicMatcap,sampler_MetallicMatcap,matmapUV);
                  matmapColor=lerp(_MetallicColor,baseMap.rgb,matmapColor);//游戏里的金属的边缘会反射一个类似环境色的颜色
                  matmapColor=lerp(0,matmapColor,metallicMask);
              }
              #endif
              //return float4(matmapColor,1);
             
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
              //diffuse的a通道存放的是自发光遮罩(也有可能是透明遮罩)
              float emissMask=smoothstep(0.05,1,baseMap.a);//baseMap.a有噪点
              float emission=(sin(_Time.w*_Flicker)*0.5+0.5)*_EmissionScale;
              EmissionColor=emission*baseMap.rgb*emissMask;
              #endif
            //   return 1;
            //  float3 fianlColor=specColor+matmapColor;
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
              float3 viewNormal = TransformWorldToViewDir(o.worldNormal);
              o.viewNormal=normalize(viewNormal);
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
              float4 tangent:TANGENT;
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

            float4 pos = TransformObjectToHClip(v.vertex.xyz);

            // 切线 → 观察空间 → 裁剪外扩方向
            float3 worldNormal = TransformObjectToWorldDir(v.tangent.xyz);
            float3 viewNormal = TransformWorldToViewDir(worldNormal);
            float3 clipNormal = normalize(mul((float3x3)UNITY_MATRIX_P, float4(viewNormal, 0.0))) * pos.w;

            // 宽高比修正，保证左右和上下描边一样粗
            float4 nearUpperRight = mul(unity_CameraInvProjection, float4(1, 1, UNITY_NEAR_CLIP_VALUE, _ProjectionParams.y));
            float aspect = abs(nearUpperRight.y / nearUpperRight.x);
            clipNormal.x *= aspect;

            // 裁剪空间外扩（屏幕宽度恒定，不随距离变细）
            pos.xy += 0.01 * _OutLineWidth * clipNormal.xy * v.color.a;

            o.posCS = pos;
            return o;
          }

          float4 frag(OutlineV2f i) : SV_Target
          {
              //按 lightmap.a 的材质分区选描边颜色
              float4 lightMap = SAMPLE_TEXTURE2D(_LightMap, sampler_LightMap, i.uv);

              float a1 = step(0.15, lightMap.a);  //0.3
              float a2 = step(0.40, lightMap.a);  //0.5
              float a3 = step(0.60, lightMap.a);  //0.7
              float a4 = step(0.85, lightMap.a);  //1.0

              float3 col = _OutLineColor0.rgb;
              col = lerp(col, _OutLineColor1.rgb, a1);
              col = lerp(col, _OutLineColor2.rgb, a2);
              col = lerp(col, _OutLineColor3.rgb, a3);
              col = lerp(col, _OutLineColor4.rgb, a4);

              return float4(col, 1);
          }
           ENDHLSL
         }
    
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
