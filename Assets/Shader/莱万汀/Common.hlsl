TEXTURE2D(_LutMap);
SAMPLER(sampler_LutMap);

TEXTURE2D(_SpecularRefineMap);
SAMPLER(sampler_SpecularRefineMap);

TEXTURE2D(_CameraDepthTexture);
SAMPLER(sampler_CameraDepthTexture);

// 描边平滑法线解码：支持两种 uv3/uv4 数据布局
// uv4.y < 0.5：旧数据，uv3.xy = 对象空间法线 XY，uv4.x = Z
// uv4.y > 0.5：新数据，uv3.xy/uv4.x = 切线空间平滑法线 XYZ，使用蒙皮后的 T/B/N 重建
float3 DecodeOutlineSmoothNormal(float3 normalOS,float4 tangentOS,float2 packedXY,float2 packedZ)
{
    float3 packed = float3(packedXY, packedZ.x);
    float packedLenSq = dot(packed, packed);

    if (packedZ.y < 0.5)
    {
        return packedLenSq > 1e-8? packed * rsqrt(packedLenSq): normalize(normalOS);
    }

    float3 T = tangentOS.xyz;
    float tangentLenSq = dot(T, T);
    if (tangentLenSq < 1e-8 || abs(tangentOS.w) < 0.5)
    {
        return packedLenSq > 1e-8? packed * rsqrt(packedLenSq) : normalize(normalOS);
    }

    T *= rsqrt(tangentLenSq);
    float3 N = normalize(normalOS);
    float3 B = cross(N, T) * tangentOS.w * GetOddNegativeScale();

    float3 smoothNormalOS = packed.x * T + packed.y * B + packed.z * N;
    float smoothLenSq = dot(smoothNormalOS, smoothNormalOS);
    return smoothLenSq > 1e-8? smoothNormalOS * rsqrt(smoothLenSq): N;
}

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

    float3 specularRefineMap = SAMPLE_TEXTURE2D(_SpecularRefineMap, sampler_SpecularRefineMap, float2(U, V)).rgb;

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
    float2 positionVP = ComputeScreenPos(positionCS);
    float depth = positionCS.z / positionCS.w;//物体深度，可算透明物体
    //depth = SAMPLE_TEXTURE2D(_CameraDepthTexture, sampler_CameraDepthTexture, positionVP).r;//场景深度，不透明物体
    float linearEyeDepth = LinearEyeDepth(depth, _ZBufferParams);

    float offsetDepth = SAMPLE_TEXTURE2D(_CameraDepthTexture, sampler_CameraDepthTexture, samplePositionVP.xy).r;
    float linearEyeOffsetDepth = LinearEyeDepth(offsetDepth, _ZBufferParams);
    float rimLightDepth = saturate(linearEyeOffsetDepth - linearEyeDepth) * depthRimIntensity;
    // return rimLightDepth;
    float3 rimLightAlbedo = lerp(0.25, albedo, depthRimLerp);
    float rimLightRange = saturate(rimLightDepth + fresnel) * saturate(shadowAtten * ao) * mask;
    //return rimLightRange;
    return rimLightAlbedo * rimLightRange * rimColor;
}

float GetAnisotropicSpecular(float3 sphereNormalWS, float3 halfDir, float3 anisotropicOffset, float anisotropicRange)
{
    float3 fakeBiTangent = normalize(cross(float3(0,1,0),sphereNormalWS));
    float3 hairTangent = cross(sphereNormalWS,fakeBiTangent);
    hairTangent = normalize(hairTangent + anisotropicOffset);
    float TdotH = dot(hairTangent,halfDir);
    float specularRange = pow(sqrt(saturate(1.0 - TdotH * TdotH)), anisotropicRange);
    return specularRange;
}