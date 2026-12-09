#if !defined(SCREEN_TEXTURES_HLSL) 
#define SCREEN_TEXTURES_HLSL

#include "DepthLib.hlsl"

/***
    define SKIP_DEPTH ,when use DeclareDepthTexture.hlsl
    define SKIP_OPAQUE , when use DeclareOpaqueTexture.hlsl
*/
// check urp DeclareDepthTexture.hlsl collision
#if !defined(SKIP_DEPTH)
TEXTURE2D_FLOAT(_CameraDepthTexture);
SAMPLER(sampler_CameraDepthTexture);
#endif

#if !defined(SKIP_OPAQUE)
TEXTURE2D(_CameraOpaqueTexture);
SAMPLER(sampler_CameraOpaqueTexture);
#endif

#if !defined(SKIP_NORMAL)
TEXTURE2D(_CameraNormalsTexture);
SAMPLER(sampler_CameraNormalsTexture);
#endif

/*
    get depth 
    gl : return [-1,1]
    others: return [1,0]
*/
float GetScreenDepth(TEXTURE2D_PARAM(tex,state),float2 screenUV){
    float depth = SAMPLE_TEXTURE2D(tex,state,screenUV).x;

    // for GL, [0,1] ->[-1,1]
    #if !defined(UNITY_REVERSED_Z)
        depth = depth * 2-1;
    #endif
    return depth;
}


/**
    get rawDepth
*/
float GetScreenDepth(float2 screenUV){
    return SAMPLE_TEXTURE2D(_CameraDepthTexture,sampler_CameraDepthTexture,screenUV).x;
}

float4 GetScreenColor(float2 screenUV){
    return SAMPLE_TEXTURE2D(_CameraOpaqueTexture, sampler_CameraOpaqueTexture, (screenUV));
}

float3 ScreenToWorld(float2 suv){
    float rawDepth = GetScreenDepth(suv);
    return ScreenToWorldPos(suv,rawDepth,UNITY_MATRIX_I_VP);
}

float3 CalcWorldNormal(float3 worldPos){
    return normalize(cross(ddy(worldPos),ddx(worldPos)));
}

float3 GetScreenNormal(float2 screenUV){
    return SAMPLE_TEXTURE2D(_CameraNormalsTexture,sampler_CameraNormalsTexture,screenUV).xyz * 2 - 1;
}

//=========================================================================
//  Unbiased screen-space normal reconstruction from a depth buffer.
//  参考：Yuwen Wu (atyuwen) "Accurate Normal Reconstruction from a Depth Buffer"
//        与 János Turánszki (Wicked Engine) "Improved Normal Reconstruction from Depth"
//  无需额外 DepthNormals Pass / _CameraNormalsTexture，通过 ±1px / ±2px
//  深度外推误差择优挑选同平面一侧求切向量，避免边缘黑边与 2x2 块化。
//
//  tap layout :  | z | x | * | y | w |    ('*' = center)
//                H = (left1, right1, left2, right2)
//                V = (down1, up1,    down2, up2)
//=========================================================================

/**
    将线性 0..1 深度（Linear01Depth = eyeZ / far）+ screenUV 精确还原为世界坐标。
    原因：复用 DepthLib.hlsl 的 ScreenToWorldPos 反推远平面射线端点，再按 linearDepth01
    沿射线插值，自动兼容 UNITY_UV_STARTS_AT_TOP、UNITY_REVERSED_Z 与相机矩阵约定。
*/
float3 Linear01DepthToWorldPos(float2 uv, float linearDepth01){
    #if defined(UNITY_REVERSED_Z)
        float farRawDepth = 0.0;
    #else
        float farRawDepth = 1.0;
    #endif
    float3 farWorldPos = ScreenToWorldPos(uv, farRawDepth, UNITY_MATRIX_I_VP);
    return lerp(_WorldSpaceCameraPos, farWorldPos, saturate(linearDepth01));
}

/**
    安全归一化：避免天空盒等极远/退化平面叉积为零向量导致 NaN。
*/
float3 SafeNormalizeScreenNormal(float3 normalVector){
    float lengthSquared = dot(normalVector, normalVector);
    return lengthSquared > 1e-12 ? normalVector * rsqrt(lengthSquared) : float3(0.0, 1.0, 0.0);
}

/**
    核心（基于原始硬件深度 rawDepth，推荐用于 _CameraDepthTexture）：
    透视投影下硬件 rawDepth 本身与 1/eyeZ 呈线性关系，直接用 (2*d1 - d2) 外推
    既无除零风险，又省去 9 次 LinearizeDepth，且通过 ScreenToWorldPos 自动兼容透视/正交与 Reversed-Z。
*/
float3 ReconstructNormalFromRawDepthCore(float rawDepth, float4 H, float4 V, float2 uv, float2 texelSize){
    float2 he = abs((2.0 * H.xy - H.zw) - rawDepth);
    float3 center = ScreenToWorldPos(uv, rawDepth, UNITY_MATRIX_I_VP);

    float3 hDeriv;
    // 选择外推误差更小（与中心像素更可能共面）的一侧，保持方向指向 +screenUV.x（同 ddx）
    if (he.x > he.y)
        hDeriv = ScreenToWorldPos(uv + float2(texelSize.x, 0.0), H.y, UNITY_MATRIX_I_VP) - center;
    else
        hDeriv = center - ScreenToWorldPos(uv - float2(texelSize.x, 0.0), H.x, UNITY_MATRIX_I_VP);

    float2 ve = abs((2.0 * V.xy - V.zw) - rawDepth);

    float3 vDeriv;
    // 保持方向指向 +screenUV.y（同 ddy）
    if (ve.x > ve.y)
        vDeriv = ScreenToWorldPos(uv + float2(0.0, texelSize.y), V.y, UNITY_MATRIX_I_VP) - center;
    else
        vDeriv = center - ScreenToWorldPos(uv - float2(0.0, texelSize.y), V.x, UNITY_MATRIX_I_VP);

    // 与 CalcWorldNormal = normalize(cross(ddy, ddx)) 保持完全一致的法线朝向
    return SafeNormalizeScreenNormal(cross(vDeriv, hDeriv));
}

/**
    核心（基于线性 0..1 深度贴图）：
    在倒数深度（1 / linearDepth01）空间做无奇点 5-tap 外推择优，避免 2*H.zw - H.xy == 0 除零 NaN。
*/
float3 ReconstructNormalCore(float depth, float4 H, float4 V, float2 uv, float2 texelSize){
    float invCenter = rcp(max(depth, 1e-6));
    float4 invH = rcp(max(H, (float4)1e-6));
    float4 invV = rcp(max(V, (float4)1e-6));

    float2 he = abs((2.0 * invH.xy - invH.zw) - invCenter);
    float3 center = Linear01DepthToWorldPos(uv, depth);

    float3 hDeriv;
    if (he.x > he.y)
        hDeriv = Linear01DepthToWorldPos(uv + float2(texelSize.x, 0.0), H.y) - center;
    else
        hDeriv = center - Linear01DepthToWorldPos(uv - float2(texelSize.x, 0.0), H.x);

    float2 ve = abs((2.0 * invV.xy - invV.zw) - invCenter);

    float3 vDeriv;
    if (ve.x > ve.y)
        vDeriv = Linear01DepthToWorldPos(uv + float2(0.0, texelSize.y), V.y) - center;
    else
        vDeriv = center - Linear01DepthToWorldPos(uv - float2(0.0, texelSize.y), V.x);

    // 与 CalcWorldNormal = normalize(cross(ddy, ddx)) 保持完全一致的法线朝向
    return SafeNormalizeScreenNormal(cross(vDeriv, hDeriv));
}

/**
    Reconstruct a screen-space world normal from a LINEARIZED depth texture (0, 1].
    Usage :
        float3 n = ReconstructNormal(_SomeLinearDepthTex, uv, 1.0f / _ScreenSize.xy);
*/
float3 ReconstructNormal(TEXTURE2D_PARAM(depthTex, depthSampler), float2 uv, float2 texelSize){
    float depth = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv, 0).x;

    float4 H;
    H.x = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv - float2(texelSize.x * 1.0, 0.0), 0).x;
    H.y = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv + float2(texelSize.x * 1.0, 0.0), 0).x;
    H.z = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv - float2(texelSize.x * 2.0, 0.0), 0).x;
    H.w = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv + float2(texelSize.x * 2.0, 0.0), 0).x;

    float4 V;
    V.x = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv - float2(0.0, texelSize.y * 1.0), 0).x;
    V.y = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv + float2(0.0, texelSize.y * 1.0), 0).x;
    V.z = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv - float2(0.0, texelSize.y * 2.0), 0).x;
    V.w = SAMPLE_TEXTURE2D_LOD(depthTex, depthSampler, uv + float2(0.0, texelSize.y * 2.0), 0).x;

    return ReconstructNormalCore(depth, H, V, uv, texelSize);
}

/**
    直接基于 Unity _CameraDepthTexture 原始硬件深度重建改良世界空间法线（无需 DepthNormals Pass）。
    使用 SAMPLE_TEXTURE2D_LOD(..., 0) 避免在动态分支（branch_if）内触发 HLSL X4121 渐变警告。
*/
float3 GetScreenNormalFromDepth(float2 screenUV){
    float2 texelSize = 1.0 / _ScaledScreenParams.xy;
    float rawDepth = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV, 0).x;

    float4 H;
    H.x = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV - float2(texelSize.x * 1.0, 0.0), 0).x;
    H.y = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV + float2(texelSize.x * 1.0, 0.0), 0).x;
    H.z = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV - float2(texelSize.x * 2.0, 0.0), 0).x;
    H.w = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV + float2(texelSize.x * 2.0, 0.0), 0).x;

    float4 V;
    V.x = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV - float2(0.0, texelSize.y * 1.0), 0).x;
    V.y = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV + float2(0.0, texelSize.y * 1.0), 0).x;
    V.z = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV - float2(0.0, texelSize.y * 2.0), 0).x;
    V.w = SAMPLE_TEXTURE2D_LOD(_CameraDepthTexture, sampler_CameraDepthTexture, screenUV + float2(0.0, texelSize.y * 2.0), 0).x;

    return ReconstructNormalFromRawDepthCore(rawDepth, H, V, screenUV, texelSize);
}

/**
    兼容旧命名别名（供 BoxLighting.shader 等直接调用）。
*/
float3 GetScreenNormalImproved(float2 screenUV){
    return GetScreenNormalFromDepth(screenUV);
}

#endif //SCREEN_TEXTURES_HLSL