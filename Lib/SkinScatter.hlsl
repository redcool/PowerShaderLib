#if !defined(SKIN_SCATTER_HLSL)
#define SKIN_SCATTER_HLSL

#include "TextureLib.hlsl"

/**
    Minimalist 3-Layer 4S Skin / Subsurface Scattering (Single-Pass Forward, 0 Extra RT)
    ====================================================================================
    Concept (3-Layer Skin Model):
      - Top    : Optional 1-layer high-frequency Detail normal (pores/micro-wrinkles, specular)
      - Middle : Standard PBR surface shading (mainColor already computed by caller)
      - Bottom : Blurred Albedo (via free hardware Mip-Bias, no 2nd blurred texture needed)
                 + Smooth Vertex Normal Wrapped Lambert (diffuse only, NO specular)
                 * ThicknessMask * ScatterColor
                 + Thin-region Backlit Translucency (ears / nostrils / fingers)

    Quick Usage (drop-in after PBR mainColor is computed):
    ------------------------------------------------------
      // 1) With Albedo Texture (auto Mip-Bias blurred subsurface layer):
      ApplySkinScatter(
          col.xyz,                              // inout fragment mainColor
          _BaseMap, sampler_BaseMap, uv,        // Albedo texture (supports USE_SAMPLER2D too)
          vertexNormalWS,                       // smooth vertex normal (unperturbed)
          surfaceNormalWS,                      // detail/normal-mapped surface normal
          viewDirWS,                            // normalize(camPos - worldPos)
          mainLight.direction,
          mainLight.color,
          mainLight.shadowAttenuation,
          mainLight.distanceAttenuation,
          thicknessMask,                        // [0..1] 0=thick bone, 1=thin ear/nose/skin
          _ScatterColor.rgb,                    // e.g. half3(1.0, 0.28, 0.14)
          _ScatterStrength                      // e.g. 0.5
      );

      // 2) Or with URP Light struct (when URP_Lighting.hlsl is included):
      ApplySkinScatter(
          col.xyz, _BaseMap, sampler_BaseMap, uv,
          vertexNormalWS, surfaceNormalWS, viewDirWS, mainLight,
          thicknessMask, _ScatterColor.rgb, _ScatterStrength
      );

      // 3) Low-tier / 0-extra-tap fallback (pass existing albedo instead of texture):
      ApplySkinScatterNoTex(
          col.xyz, albedo,
          vertexNormalWS, surfaceNormalWS, viewDirWS,
          lightDirWS, lightColor, shadowAtten, distanceAtten,
          thicknessMask, _ScatterColor.rgb, _ScatterStrength
      );
*/

struct SkinScatterParams
{
    half3 scatterColor;      // Subsurface tint, e.g. half3(1.0, 0.28, 0.14)
    half  scatterStrength;   // Overall front/terminator scatter strength [0..2], default 0.5
    half  blurMipBias;       // Positive Mip bias for blurred subsurface Albedo [0..5], default 2.5
    half  wrap;              // Wrapped Lambert softness [0..1], default 0.4
    half  backStrength;      // Thin-part backlit translucency strength [0..2], default 0.6
    half  backPower;         // Backlit focus exponent [1..8], default 3.0
    half  backDistortion;    // Normal distortion for backlit ray [0..1], default 0.3
    half  subsurfaceMix;     // Lit-side subsurface penetration ratio [0..1], default 0.35
    half  shadowBleed;       // Soft shadow bleed for thin parts (keeps ears glowing when backlit) [0..1], default 0.35
};

SkinScatterParams CreateDefaultSkinScatterParams(
    half3 scatterColor = half3(1.0, 0.28, 0.14),
    half scatterStrength = 0.5,
    half blurMipBias = 2.5
){
    SkinScatterParams p;
    p.scatterColor    = scatterColor;
    p.scatterStrength = scatterStrength;
    p.blurMipBias     = blurMipBias;
    p.wrap            = 0.4;
    p.backStrength    = 0.6;
    p.backPower       = 3.0;
    p.backDistortion  = 0.3;
    p.subsurfaceMix   = 0.35;
    p.shadowBleed     = 0.35;
    return p;
}

/**
    Sample blurred subsurface Albedo by reusing the hardware Mipmap chain (0 extra texture memory).
*/
half3 SampleBlurredSkinAlbedo(TEXTURE2D_PARAM(albedoTex, sampler_albedoTex), float2 uv, half blurMipBias = 2.5){
    return SAMPLE_TEXTURE2D_BIAS(albedoTex, sampler_albedoTex, uv, blurMipBias).rgb;
}

/**
    Core minimalist 3rd-layer (bottom subsurface) scatter term (NO specular):
      1. Smooth vertex-normal Wrapped Lambert terminator/subsurface scatter
      2. Thin-region backlit translucency (3 ALU)
    Returns additive scatter radiance to be combined with fragment mainColor.
*/
half3 CalcSkinScatterColor(
    half3 blurredAlbedo,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    half3 lightDirWS,
    half3 lightColor,
    half  shadowAtten,
    half  distanceAtten,
    half  thicknessMask,
    SkinScatterParams p
){
    half thickness = saturate(thicknessMask);
    if (thickness <= 0.0001 || distanceAtten <= 0.0001)
        return 0;

    half3 nVert = normalize(vertexNormalWS);
    half3 nSurf = normalize(surfaceNormalWS);
    half  wrap  = saturate(p.wrap);

    // 1) Bottom layer: diffuse-only Wrapped Lambert using smooth vertex normal (no specular)
    half nlSurf = saturate(dot(nSurf, lightDirWS));
    half nlVert = dot(nVert, lightDirWS);
    half nlWrap = saturate((nlVert + wrap) / (1.0 + wrap));

    // Emphasize 90-deg shadow terminator blood scatter while preventing lit-side blow-out
    half wrapDelta = saturate(nlWrap - nlSurf * (1.0 - saturate(p.subsurfaceMix)));

    // Soft shadow bleed allows warm subsurface light to travel slightly past hard shadow edges
    half sssShadow = lerp(shadowAtten, saturate(shadowAtten + p.shadowBleed * thickness), wrap);
    half3 frontScatter = blurredAlbedo * p.scatterColor * (wrapDelta * p.scatterStrength * thickness * sssShadow);

    // 2) Thin-region backlit translucency (ears / nose wings / fingers)
    half3 backLightVec = -lightDirWS + nVert * p.backDistortion;
    half  backDot = saturate(dot(viewDirWS, backLightVec));
    half  backTerm = pow(backDot, max(1.0, p.backPower)) * p.backStrength * thickness;
    half  backShadow = lerp(1.0, shadowAtten, saturate(1.0 - p.shadowBleed));
    half3 backScatter = blurredAlbedo * p.scatterColor * (backTerm * backShadow);

    return (frontScatter + backScatter) * (lightColor * distanceAtten);
}

/**
    Energy-conserving diffuse helper for deep PBR integration (before adding specular):
    Blends middle PBR diffuse with bottom blurred-albedo subsurface Lambert, plus backlit translucency.
*/
half3 CalcSkinScatterDiffuse(
    half3 surfaceAlbedo,
    half3 blurredAlbedo,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    half3 lightDirWS,
    half3 lightColor,
    half  shadowAtten,
    half  distanceAtten,
    half  thicknessMask,
    SkinScatterParams p
){
    half thickness = saturate(thicknessMask);
    half3 nVert = normalize(vertexNormalWS);
    half3 nSurf = normalize(surfaceNormalWS);
    half  wrap  = saturate(p.wrap);

    half nlSurf = saturate(dot(nSurf, lightDirWS));
    half nlWrap = saturate((dot(nVert, lightDirWS) + wrap) / (1.0 + wrap));
    half sssShadow = lerp(shadowAtten, saturate(shadowAtten + p.shadowBleed * thickness), wrap);

    half3 midDiffuse = surfaceAlbedo * (nlSurf * shadowAtten);
    half3 botDiffuse = blurredAlbedo * lerp(half3(1, 1, 1), p.scatterColor, thickness) * (nlWrap * sssShadow);

    half mixWeight = saturate(p.subsurfaceMix * p.scatterStrength * thickness);
    half3 combinedDiff = lerp(midDiffuse, botDiffuse, mixWeight);

    // Thin-region backlit translucency
    half  backDot = saturate(dot(viewDirWS, -lightDirWS + nVert * p.backDistortion));
    half  backTerm = pow(backDot, max(1.0, p.backPower)) * p.backStrength * thickness;
    half  backShadow = lerp(1.0, shadowAtten, saturate(1.0 - p.shadowBleed));
    half3 backScatter = blurredAlbedo * p.scatterColor * (backTerm * backShadow);

    return (combinedDiff + backScatter) * (lightColor * distanceAtten);
}

/**
    Main drop-in entry (0-extra-tap / pre-sampled blurredAlbedo version):
    Adds minimalist 3-layer 4S skin scattering directly onto fragment mainColor.
*/
void ApplySkinScatterNoTex(
    inout float3 mainColor,
    half3 blurredAlbedo,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    half3 lightDirWS,
    half3 lightColor,
    half  shadowAtten,
    half  distanceAtten,
    half  thicknessMask,
    SkinScatterParams p
){
    mainColor += CalcSkinScatterColor(
        blurredAlbedo,
        vertexNormalWS,
        surfaceNormalWS,
        viewDirWS,
        lightDirWS,
        lightColor,
        shadowAtten,
        distanceAtten,
        thicknessMask,
        p
    );
}

void ApplySkinScatterNoTex(
    inout float3 mainColor,
    half3 blurredAlbedo,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    half3 lightDirWS,
    half3 lightColor,
    half  shadowAtten,
    half  distanceAtten,
    half  thicknessMask,
    half3 scatterColor = half3(1.0, 0.28, 0.14),
    half  scatterStrength = 0.5
){
    SkinScatterParams p = CreateDefaultSkinScatterParams(scatterColor, scatterStrength, 0.0);
    ApplySkinScatterNoTex(
        mainColor/**/,
        blurredAlbedo,
        vertexNormalWS,
        surfaceNormalWS,
        viewDirWS,
        lightDirWS,
        lightColor,
        shadowAtten,
        distanceAtten,
        thicknessMask,
        p
    );
}

/**
    Main drop-in entry (Mip-Bias auto-blurred Albedo version):
    Samples hardware Mip-biased Albedo internally and adds 3-layer 4S skin scatter onto mainColor.
*/
void ApplySkinScatter(
    inout float3 mainColor,
    TEXTURE2D_PARAM(albedoTex, sampler_albedoTex),
    float2 uv,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    half3 lightDirWS,
    half3 lightColor,
    half  shadowAtten,
    half  distanceAtten,
    half  thicknessMask,
    SkinScatterParams p
){
    half3 blurredAlbedo = SampleBlurredSkinAlbedo(TEXTURE2D_ARGS(albedoTex, sampler_albedoTex), uv, p.blurMipBias);
    ApplySkinScatterNoTex(
        mainColor/**/,
        blurredAlbedo,
        vertexNormalWS,
        surfaceNormalWS,
        viewDirWS,
        lightDirWS,
        lightColor,
        shadowAtten,
        distanceAtten,
        thicknessMask,
        p
    );
}

void ApplySkinScatter(
    inout float3 mainColor,
    TEXTURE2D_PARAM(albedoTex, sampler_albedoTex),
    float2 uv,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    half3 lightDirWS,
    half3 lightColor,
    half  shadowAtten,
    half  distanceAtten,
    half  thicknessMask,
    half3 scatterColor = half3(1.0, 0.28, 0.14),
    half  scatterStrength = 0.5,
    half  blurMipBias = 2.5
){
    SkinScatterParams p = CreateDefaultSkinScatterParams(scatterColor, scatterStrength, blurMipBias);
    ApplySkinScatter(
        mainColor/**/,
        TEXTURE2D_ARGS(albedoTex, sampler_albedoTex),
        uv,
        vertexNormalWS,
        surfaceNormalWS,
        viewDirWS,
        lightDirWS,
        lightColor,
        shadowAtten,
        distanceAtten,
        thicknessMask,
        p
    );
}

#if defined(URP_LIGHTING_HLSL) || defined(UNIVERSAL_LIGHTING_INCLUDED)
/**
    URP Light convenience overloads
*/
void ApplySkinScatter(
    inout float3 mainColor,
    TEXTURE2D_PARAM(albedoTex, sampler_albedoTex),
    float2 uv,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    Light light,
    half  thicknessMask,
    SkinScatterParams p
){
    ApplySkinScatter(
        mainColor/**/,
        TEXTURE2D_ARGS(albedoTex, sampler_albedoTex),
        uv,
        vertexNormalWS,
        surfaceNormalWS,
        viewDirWS,
        light.direction,
        light.color,
        light.shadowAttenuation,
        light.distanceAttenuation,
        thicknessMask,
        p
    );
}

void ApplySkinScatter(
    inout float3 mainColor,
    TEXTURE2D_PARAM(albedoTex, sampler_albedoTex),
    float2 uv,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    Light light,
    half  thicknessMask,
    half3 scatterColor = half3(1.0, 0.28, 0.14),
    half  scatterStrength = 0.5,
    half  blurMipBias = 2.5
){
    SkinScatterParams p = CreateDefaultSkinScatterParams(scatterColor, scatterStrength, blurMipBias);
    ApplySkinScatter(
        mainColor/**/,
        TEXTURE2D_ARGS(albedoTex, sampler_albedoTex),
        uv,
        vertexNormalWS,
        surfaceNormalWS,
        viewDirWS,
        light,
        thicknessMask,
        p
    );
}

void ApplySkinScatterNoTex(
    inout float3 mainColor,
    half3 blurredAlbedo,
    half3 vertexNormalWS,
    half3 surfaceNormalWS,
    half3 viewDirWS,
    Light light,
    half  thicknessMask,
    half3 scatterColor = half3(1.0, 0.28, 0.14),
    half  scatterStrength = 0.5
){
    ApplySkinScatterNoTex(
        mainColor/**/,
        blurredAlbedo,
        vertexNormalWS,
        surfaceNormalWS,
        viewDirWS,
        light.direction,
        light.color,
        light.shadowAttenuation,
        light.distanceAttenuation,
        thicknessMask,
        scatterColor,
        scatterStrength
    );
}
#endif // URP_LIGHTING_HLSL || UNIVERSAL_LIGHTING_INCLUDED

#endif // SKIN_SCATTER_HLSL
