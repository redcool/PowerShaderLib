# PowerShaderLib

[English](README.md) | [简体中文](README.zh-CN.md)

## 简介

PowerShaderLib 是一套由 Power* 系列包共享使用的 HLSL/CG 头文件着色器工具库（PowerXXX 系列共享着色器工具库），也是 PowerXXX 的核心着色器依赖包。它不包含完整着色器，而是提供可在其他 Power* 包中直接 `#include` 的数学、噪声、光照、GI（全局光照）、雾效、UV、贴图采样、blit、计算着色器等通用工具函数，以及与 URP（通用渲染管线）相关的阴影、光照、雾效、MetaPass、ShadowCasterPass 等专用头文件，还包含 UI Toolkit（UIE）着色器辅助文件与示例着色器。

包信息：`com.fp.powerutilities` v1.0.1（displayName 为 "PowerUtilities"，description 为 "PowerXXX core package"），支持 Unity 2021.3 及以上版本，使用 MIT 许可证。

## 功能特性（Features）

### Lib/ —— 与渲染管线无关的通用库
- **PowerUtils.hlsl** —— `ClipLOD`（使用抖动（dithering）进行 LOD 交叉淡入裁剪）、`OffsetHClipVertexZ`。
- **MathLib.hlsl** —— `FastSinCos`、`AngleAxis3x3`/`RotateUV`、2x2/3x3/4x4 矩阵求逆、八面体法线编码/解码（`EncodeNormalOct`/`DecodeNormalOct`）、`ConstructVector`、`Remap`、`GetLuma`、`UVOffset`/`UVTiling`。
- **NoiseLib.hlsl**、**Common/Randoms.hlsl**（PCG 随机数）、**Kernel/KernelDefines.hlsl**（3x3/5x5 卷积核偏移）、**NodeLib.hlsl**、**WeatherNoiseTexture.hlsl**（多层噪声贴图采样）。
- **Colors.hlsl**、**ColorSpace.hlsl**、**ToneMappers.hlsl** + **ACESFitted.hlsl**、**BSDF.hlsl** —— 色彩空间、色调映射（ACES/AMD）、BRDF 辅助函数。
- **DepthLib.hlsl**（`LinearizeDepth`、`ScreenToWorldPos`）、**ScreenTextures.hlsl**（深度/不透明屏幕贴图声明）、**Fragment.hlsl**（屏幕坐标/UV/深度结构体）。
- **TextureLib.hlsl**（通过 `USE_SAMPLER2D` 在 sampler2D ↔ Texture2D 之间切换）、**SampleStates.hlsl**、**BlitLib.hlsl**（全屏三角形顶点）、**FullscreenLib.hlsl**（NDC → 屏幕矩形、全屏材质变量）、**CSLib.hlsl**（计算着色器辅助函数）。
- **BlurLib.hlsl**（`Gaussian7`/`BoxBlur`）、**AALib.hlsl**（亮度边缘检测）、**MaskLib.hlsl**（遮罩通道 → 强度）、**SDF.hlsl**、**ReflectionLib.hlsl**（内景贴图/平面反射方向）、**GILib.hlsl**（光照贴图解码 + IBL 高光）、**FogLib.hlsl** / **ExpFogLib.hlsl** / **SphereFogLib.hlsl**。
- **ShadowsLib.hlsl**（软阴影采样）、**BigShadows.hlsl**、**RenderingLayer.hlsl**、**InstancingLib.hlsl**（DOTS 实例化）、**MaterialLib.hlsl**、**TangentLib.hlsl**（切线空间辅助函数）、**CoordinateSystem.hlsl**（极坐标/笛卡尔 UV）、**UVMapping.hlsl**（图集矩形 UV）、**ParticleCustomDataLib.hlsl**、**UnityLib.hlsl** + **UnityCGCompatible.hlsl**（CG → HLSL 兼容层）、**Project/ProjectMacros.hlsl**。
- **FlowMapLib.hlsl**、**WaveLib.hlsl**（Gerstner 波浪）、**CurvedLib.hlsl**（摄像机弯曲位置）、**BillboardLib.hlsl**、**MatCapLib.hlsl**、**ParallaxLib.hlsl** + **ParallaxMapping.hlsl**（视差遮挡映射（POM））、**AOLib.hlsl**。
- **NatureLib.hlsl** —— 自然环境着色辅助函数：风（`AnimateVertex`/`WindAnimationVertex`）、雪（`MixSnow`、`CalcNoiseSnowColor`）、雨/涟漪、云阴影（`CalcCloudShadow`）。
- **BoxVolumeLib.hlsl** —— 盒体体积散射：3D 噪声贴图版本（`BoxVolumeScattering_3DTex`，3 次采样，`_BOX_VOLUME_ON`）或解析式 GradientNoise 版本（`BoxVolumeScattering_Analytical`，`_BOX_VOLUME_ANALYTICAL`），Beer-Lambert 透射率。
- **Skinned/SkinnedLib.hlsl** + **Skinned/AnimTextureLib.hlsl** —— GPU 蒙皮与动画贴图采样（`SETUP_ANIM_INFO`）。

### URPLib/ —— URP（通用渲染管线）专用
- **URP_MainLightShadows.hlsl** —— 主光源阴影：级联索引、`TransformWorldToShadowCoord`、`ApplyShadowBias`、软阴影；**URP_AdditionalLightShadows.hlsl** —— 附加光源阴影贴图。
- **URP_Lighting.hlsl** —— URP `Light` 结构体、`GetMainLight`/`GetAdditionalLight`、距离/角度衰减；**Lighting.hlsl** —— `CalcLight`（MinimalistCookTorrance）、附加光源循环、面向方向光/聚光灯/点光的自定义 `GetLight`；**LightingAtten.hlsl** —— 距离/角度衰减数学。
- **URP_GI.hlsl**（反射探针权重 + 全局光照（GI））、**URP_Input.hlsl**（光照输入/常量）、**URP_Fog.hlsl**（URP 雾效 + 简单雾效）、**URP_MotionVectors.hlsl**、**URP_DebugDisplay.hlsl**。
- **MetaPass.hlsl** / **PBR1_MetaPass.hlsl** —— 光照贴图/meta pass；**ShadowCasterPass.hlsl** —— 阴影投射 pass（可覆盖 `_MainTex`/`_Cutoff`，支持环境风效果）。
- **Fullscreen.hlsl** —— 已过时，请改用 **BlitLib.hlsl**。

### UITK/ —— UI Toolkit（UIE）着色器支持
- **UnityUIE.cginc** —— UIE 兼容层（UIE 的 appdata/v2f、渲染类型、贴图槽、gamma↔linear 辅助函数）。
- **UITKDeclares.hlsl** —— UIE 声明/关键字；**UITKFunctions.hlsl** —— 默认的 `uie_custom_vert`/`uie_custom_frag`，调用 `SurfaceDescriptionFunction` + 可覆盖的 `UpdateSurfaceFunc` 宏；**UIShim.hlsl** —— 修复 HLSLSupport.cginc ↔ SRP 包含冲突；**DebugMipmapStreamingMacros.hlsl**。
- **UITK_Default.shader** 与 **UITK_RadialFade.shader**（`ShaderGraphs/UITK_RadialFade`）—— UITK 示例着色器；RadialFade 增加了径向透明淡出，可选渐变贴图（`_RAMP_MAP_ON`）。

### Resources/Shaders —— 工具 pass（由 CommandBuffer / `cmd.BlitTriangle` 驱动）
- **CopyColor.shader**、**CopyDepth.shader**、**CopyColorAndDepth.shader**（'Hidden/Utils/*'）、**CombineTextures.shader**（通道重组）、**CommonBlur.shader**。
- 计算着色器：**ColorConvert.compute**（色彩空间转换 + GT6 色调映射）、**TextureTools.compute**（清空/拷贝贴图）、**CS_RectUpdate.compute**。

### Test/
- 测试着色器：**TestBlur**、**testDither**、**testGlitch**、**TestCoordinate**、**TestMathLib**、**TestNoiseLib**（+ 材质球）。

## 目录结构（Folder structure）

```
PowerShaderLib/
├─ Lib/                  # 与管线无关的 hlsl（Common/、Kernel/、Project/、Skinned/）
├─ URPLib/               # URP 专用的光照 / 阴影 / 雾效 / pass
├─ UITK/                 # UI Toolkit 着色器辅助文件 + 示例着色器
├─ Resources/Shaders/    # blit / 拷贝 / 计算工具 pass
├─ Test/                 # 测试着色器与材质球
├─ package.json          # com.fp.powerutilities v1.0.1（PowerUtilities）
└─ LICENSE               # MIT
```

## 使用说明（Usage）

- 在您的着色器中 `#include` 这些 `.hlsl` 文件；大部分文件依赖 URP（`com.unity.render-pipelines.universal` / `.core`），Unity 2021.3 及以上版本。
- 工具 pass（`CopyColor`、`CopyDepth`、`CopyColorAndDepth`、`CombineTextures`）设计为通过 CommandBuffer（`cmd.BlitTriangle`，参见 PowerUtilities）进行 blit。
- UITK 着色器：先 `#include "UITKDeclares.hlsl"` + `UITKFunctions.hlsl`，再 `#define UpdateSurfaceFunc UpdateSurface` 来自定义表面。
- `ShadowCasterPass.hlsl`：在包含之前先 `#define USE_SAMPLER2D`，即可使用基于 sampler2D 的阴影投射 pass。

## 参考仓库 / 依赖（Reference Gits）

英文版未列出参考仓库（Reference Gits）。本包依赖 URP 相关包（`com.unity.render-pipelines.universal` / `.core`），详见「使用说明」。

## 备注 / 更新记录（Notes / Changelog）

- `package.json` 将本包注册为 `com.fp.powerutilities` / "PowerUtilities"（"PowerXXX core package"）。
- MIT 许可证，Copyright (c) 2022 ken。
