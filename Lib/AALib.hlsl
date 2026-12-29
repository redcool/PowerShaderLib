#if !defined(AA_LIB_HLSL)
#define AA_LIB_HLSL

#include "MathLib.hlsl"

/**
    Find edge by color luma
*/
float CalcEdgeLuma(TEXTURE2D_PARAM(tex,texSampler),float2 uv,float4 texelSize,float edgeThreshold,half texelSizeScale=1.5){
    float2 delta = texelSize.xy * texelSizeScale;
    
    float4 c0 = SAMPLE_TEXTURE2D(tex,texSampler,uv);
    float4 c1 = SAMPLE_TEXTURE2D(tex,texSampler,uv - float2(delta.x,0));
    float4 c2 = SAMPLE_TEXTURE2D(tex,texSampler,uv + float2(delta.x,0));
    float4 c3 = SAMPLE_TEXTURE2D(tex,texSampler,uv - float2(0,delta.y));
    float4 c4 = SAMPLE_TEXTURE2D(tex,texSampler,uv + float2(0,delta.y));

    float a = GetLuma(c0);
    float b = GetLuma(c1);
    float c = GetLuma(c2);
    float d = GetLuma(c3);
    float e = GetLuma(c4);

    float maxLuma = Max5(a,b,c,d,e);
    float minLuma = Min5(a,b,c,d,e);
    half isEdge = (maxLuma - minLuma) > edgeThreshold;
    return isEdge;
}

/**
    variance [0.15 , 0.25]
    threshold [.18 , .2]
*/
float GeometricSpecularAA(float3 worldNormal, float roughness, float variance, float threshold)
{
    // 1. 计算世界空间法线的屏幕空间偏导数
    float3 dndu = ddx(worldNormal);
    float3 dndv = ddy(worldNormal);

    // 2. 估算像素内法线变化引起的方差
    float kernelRoughness2 = 2.0 * variance * (dot(dndu, dndu) + dot(dndv, dndv));

    // 3. 钳制最大增量，避免几何边缘产生过强的模糊伪影
    float clampedKernelRoughness2 = min(kernelRoughness2, threshold);

    // 4. 叠加到原始 alpha^2 上（注意：roughness 为感知粗糙度时需先平方）
    float alpha = roughness * roughness;
    float filteredAlpha2 = saturate(alpha * alpha + clampedKernelRoughness2);

    return filteredAlpha2; // 直接传入 D_GGX(NdotH, filteredAlpha2)
}

#endif //AA_LIB_HLSL