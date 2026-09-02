# PowerShaderLib

[English](README.md) | [简体中文](README.zh-CN.md)


A shared HLSL/CG include-file shader utility library used by the Power* packages (core shader dependency of the PowerXXX suite)

Package: `com.fp.powerutilities` v1.0.1 (displayName "PowerUtilities", description "PowerXXX core package"), Unity 2021.3+, MIT License.

## Features

### Lib/ — pipeline-agnostic libraries
- **PowerUtils.hlsl** — `ClipLOD` (LOD cross-fade clip with dithering), `OffsetHClipVertexZ`.
- **MathLib.hlsl** — `FastSinCos`, `AngleAxis3x3`/`RotateUV`, 2x2/3x3/4x4 matrix inverse, octahedral normal encode/decode (`EncodeNormalOct`/`DecodeNormalOct`), `ConstructVector`, `Remap`, `GetLuma`, `UVOffset`/`UVTiling`.
- **NoiseLib.hlsl**, **Common/Randoms.hlsl** (PCG random), **Kernel/KernelDefines.hlsl** (3x3/5x5 kernel offsets), **NodeLib.hlsl**, **WeatherNoiseTexture.hlsl** (multi-layer noise texture sampling).
- **Colors.hlsl**, **ColorSpace.hlsl**, **ToneMappers.hlsl** + **ACESFitted.hlsl**, **BSDF.hlsl** — color spaces, tonemapping (ACES/AMD), BRDF helpers.
- **DepthLib.hlsl** (`LinearizeDepth`, `ScreenToWorldPos`), **ScreenTextures.hlsl** (depth/opaque screen-texture declares), **Fragment.hlsl** (screen pos/uv/depth struct).
- **TextureLib.hlsl** (sampler2D ↔ Texture2D switch via `USE_SAMPLER2D`), **SampleStates.hlsl**, **BlitLib.hlsl** (fullscreen-triangle vertex), **FullscreenLib.hlsl** (NDC → screen rect, fullscreen material vars), **CSLib.hlsl** (compute-shader helpers).
- **BlurLib.hlsl** (`Gaussian7`/`BoxBlur`), **AALib.hlsl** (luma edge detection), **MaskLib.hlsl** (mask channel → intensity), **SDF.hlsl**, **ReflectionLib.hlsl** (interior-map / planar-reflection dirs), **GILib.hlsl** (lightmap decode + IBL specular), **FogLib.hlsl** / **ExpFogLib.hlsl** / **SphereFogLib.hlsl**.
- **ShadowsLib.hlsl** (soft shadow sampling), **BigShadows.hlsl**, **RenderingLayer.hlsl**, **InstancingLib.hlsl** (DOTS instancing), **MaterialLib.hlsl**, **TangentLib.hlsl** (tangent-space helpers), **CoordinateSystem.hlsl** (polar/cartesian UV), **UVMapping.hlsl** (atlas rect UV), **ParticleCustomDataLib.hlsl**, **UnityLib.hlsl** + **UnityCGCompatible.hlsl** (CG → HLSL shims), **Project/ProjectMacros.hlsl**.
- **FlowMapLib.hlsl**, **WaveLib.hlsl** (Gerstner waves), **CurvedLib.hlsl** (camera-curved positions), **BillboardLib.hlsl**, **MatCapLib.hlsl**, **ParallaxLib.hlsl** + **ParallaxMapping.hlsl** (parallax occlusion mapping), **AOLib.hlsl**.
- **NatureLib.hlsl** — nature weather shader helpers: wind (`AnimateVertex`/`WindAnimationVertex`), snow (`MixSnow`, `CalcNoiseSnowColor`), rain/ripple, cloud shadow (`CalcCloudShadow`).
- **BoxVolumeLib.hlsl** — box-volume scattering: 3D-noise-texture version (`BoxVolumeScattering_3DTex`, 3 samples, `_BOX_VOLUME_ON`) or analytical GradientNoise version (`BoxVolumeScattering_Analytical`, `_BOX_VOLUME_ANALYTICAL`), Beer-Lambert transmittance.
- **Skinned/SkinnedLib.hlsl** + **Skinned/AnimTextureLib.hlsl** — GPU skinning and animation-texture sampling (`SETUP_ANIM_INFO`).

### URPLib/ — URP-specific
- **URP_MainLightShadows.hlsl** — main-light shadow: cascade index, `TransformWorldToShadowCoord`, `ApplyShadowBias`, soft shadows; **URP_AdditionalLightShadows.hlsl** — additional-light shadow maps.
- **URP_Lighting.hlsl** — URP `Light` struct, `GetMainLight`/`GetAdditionalLight`, distance/angle attenuation; **Lighting.hlsl** — `CalcLight` (MinimalistCookTorrance), additional-lights loop, custom `GetLight` for dir/spot/point; **LightingAtten.hlsl** — distance/angle attenuation math.
- **URP_GI.hlsl** (probe weights + GI), **URP_Input.hlsl** (lighting inputs/constants), **URP_Fog.hlsl** (URP fog + simple fog), **URP_MotionVectors.hlsl**, **URP_DebugDisplay.hlsl**.
- **MetaPass.hlsl** / **PBR1_MetaPass.hlsl** — lightmap/meta pass; **ShadowCasterPass.hlsl** — shadow-caster pass (overridable `_MainTex`/`_Cutoff`, weather wind support).
- **Fullscreen.hlsl** — legacy, use **BlitLib.hlsl** instead.

### UITK/ — UI Toolkit (UIE) shader support
- **UnityUIE.cginc** — UIE compatibility layer (appdata/v2f for UIE, render types, texture slots, gamma↔linear helpers).
- **UITKDeclares.hlsl** — UIE declarations/keywords; **UITKFunctions.hlsl** — default `uie_custom_vert`/`uie_custom_frag` calling `SurfaceDescriptionFunction` + overridable `UpdateSurfaceFunc` macro; **UIShim.hlsl** — fixes HLSLSupport.cginc ↔ SRP include conflicts; **DebugMipmapStreamingMacros.hlsl**.
- **UITK_Default.shader** and **UITK_RadialFade.shader** (`ShaderGraphs/UITK_RadialFade`) — example UITK shaders; RadialFade adds a radial alpha fade with optional ramp map (`_RAMP_MAP_ON`).

### Resources/Shaders — utility passes (driven by CommandBuffer / `cmd.BlitTriangle`)
- **CopyColor.shader**, **CopyDepth.shader**, **CopyColorAndDepth.shader** ('Hidden/Utils/*'), **CombineTextures.shader** (channel recombine), **CommonBlur.shader**.
- Compute: **ColorConvert.compute** (color-space convert + GT6 tonemap), **TextureTools.compute** (clear/copy textures), **CS_RectUpdate.compute**.

### Test/
- Test shaders: **TestBlur**, **testDither**, **testGlitch**, **TestCoordinate**, **TestMathLib**, **TestNoiseLib** (+ materials).

## Folder structure

```
PowerShaderLib/
├─ Lib/                  # pipeline-agnostic hlsl (Common/, Kernel/, Project/, Skinned/)
├─ URPLib/               # URP-specific lighting / shadows / fog / passes
├─ UITK/                 # UI Toolkit shader helpers + example shaders
├─ Resources/Shaders/    # blit / copy / compute utility passes
├─ Test/                 # test shaders & materials
├─ package.json          # com.fp.powerutilities v1.0.1 (PowerUtilities)
└─ LICENSE               # MIT
```

## Usage / Setup

- Include the `.hlsl` files from your shaders; most files depend on URP (`com.unity.render-pipelines.universal` / `.core`), Unity 2021.3+.
- Utility passes (`CopyColor`, `CopyDepth`, `CopyColorAndDepth`, `CombineTextures`) are designed to be blitted via CommandBuffer (`cmd.BlitTriangle`, see PowerUtilities).
- UITK shaders: include `UITKDeclares.hlsl` + `UITKFunctions.hlsl`, then `#define UpdateSurfaceFunc UpdateSurface` to customize the surface.
- `ShadowCasterPass.hlsl`: `#define USE_SAMPLER2D` before including for a sampler2D-based shadow-caster pass.

## Notes

- `package.json` registers the package as `com.fp.powerutilities` / "PowerUtilities" ("PowerXXX core package").
- MIT License, Copyright (c) 2022 ken.