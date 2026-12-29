#if !defined(WAVE_LIB_HLSL)
#define WAVE_LIB_HLSL
/**
    waveInfo 
        xy: wave direction,
        z : wave steepness,
        w : wave length
    
*/
float3 GerstnerWave(inout float3 tangent,inout float3 binormal,float4 waveInfo,float3 worldPos,float waveScrollSpeed=1){
    float steepness = clamp(waveInfo.z, 0.0, 0.85);
    float waveLength = max(0.01, waveInfo.w);
    float k = 2.0 * PI / waveLength;
    float c = sqrt(9.8 / k);
    float dirLen = length(waveInfo.xy);
    float2 d = dirLen > 1e-5 ? (waveInfo.xy / dirLen) : float2(1.0, 0.0);
    float f = k * dot(d, worldPos.xz) - c * _Time.y * waveScrollSpeed;
    float a = steepness / k;

    float cosF, sinF;
    sincos(f, sinF/**/, cosF/**/);

    tangent += float3(
        -d.x * d.x * steepness * sinF,
        d.x * steepness * cosF,
        -d.x * d.y * steepness * sinF
    );
    binormal += float3(
        -d.x * d.y * steepness * sinF,
        d.y * steepness * cosF,
        -d.y * d.y * steepness * sinF
    );

    return float3(
        d.x * a * cosF,
        a * sinF,
        d.y * a * cosF
    );
}

/**
    Rotate 2D vector by angle (in radians)
*/
float2 WaveRotate2D(float2 v, float angleRad){
    float s, c;
    sincos(angleRad, s, c);
    return float2(c * v.x - s * v.y, s * v.x + c * v.y);
}

/**
    Enhanced 4-wave non-harmonic Gerstner ocean swell.
    Breaks single-wave repetition using prime-angle rotations and irrational wavelength ratios,
    while keeping total steepness <= 0.85 to avoid wave self-intersection loops.
    Returns world-space displacement and outputs analytical world tangent/binormal.
*/
float3 GerstnerWaveMulti4(
    inout float3 tangent,
    inout float3 binormal,
    float4 primaryWaveInfo,
    float4 secondaryWaveInfo,
    float3 worldPos,
    float waveScrollSpeed = 1.0,
    float spread = 0.65
){
    float totalSteep = clamp(primaryWaveInfo.z, 0.0, 0.85);
    float baseLen = max(0.05, primaryWaveInfo.w);
    float2 baseDir = length(primaryWaveInfo.xy) > 1e-5 ? normalize(primaryWaveInfo.xy) : float2(1.0, 0.0);

    // Distribute steepness budget across 4 non-commensurate waves so sum <= totalSteep
    float w0 = lerp(1.0, 0.42, saturate(spread));
    float w1 = 0.28 * saturate(spread);
    float w2 = 0.18 * saturate(spread);
    float w3 = 0.12 * saturate(spread);

    float4 wave0 = float4(baseDir, totalSteep * w0, baseLen);

    // Optional explicit 2nd wave override when secondaryWaveInfo.w > 0.01
    bool hasCustomWave2 = (secondaryWaveInfo.w > 0.01 && secondaryWaveInfo.z > 0.0001);
    float4 wave1 = hasCustomWave2
        ? float4(secondaryWaveInfo.xy, min(secondaryWaveInfo.z, 0.35), secondaryWaveInfo.w)
        : float4(WaveRotate2D(baseDir, 0.506145), totalSteep * w1, baseLen * 0.618034); // +29 deg, golden ratio

    float4 wave2 = float4(WaveRotate2D(baseDir, -0.715585), totalSteep * w2, baseLen * 0.3712); // -41 deg
    float4 wave3 = float4(WaveRotate2D(baseDir, 1.274090), totalSteep * w3, baseLen * 0.2291); // +73 deg

    float3 disp = 0;
    disp += GerstnerWave(tangent/**/, binormal/**/, wave0, worldPos, waveScrollSpeed);
    if (spread > 0.001 || hasCustomWave2)
    {
        disp += GerstnerWave(tangent/**/, binormal/**/, wave1, worldPos, waveScrollSpeed * 1.07);
        disp += GerstnerWave(tangent/**/, binormal/**/, wave2, worldPos, waveScrollSpeed * 1.19);
        disp += GerstnerWave(tangent/**/, binormal/**/, wave3, worldPos, waveScrollSpeed * 1.31);
    }
    return disp;
}

/**
    ==========================================================================
    Blender-Baked Ocean Sequence Helpers (8x8 = 64 frames, 1024^2 or 2048^2)
    Channel packing (Linear RGBA):
        R, G : Tangent-space Normal XY ([0,1] -> [-1,1])
        B    : Height displacement ([0,1], 0.5 = calm sea level)
        A    : Crest Foam mask ([0,1])
    ==========================================================================
*/
float2 CalcBakedFlipbookUV(float2 tiledUV, float frameIndex, float2 gridSize, float2 atlasTexelSize, float flipY){
    float2 safeGrid = max(gridSize, float2(1.0, 1.0));
    float col = fmod(frameIndex, safeGrid.x);
    float row = floor(frameIndex / safeGrid.x);
    float mappedRow = flipY > 0.5 ? (safeGrid.y - 1.0 - row) : row;

    float2 cellSize = 1.0 / safeGrid;
    float2 localUV = frac(tiledUV);
    float2 inset = atlasTexelSize * 0.5;
    float2 innerSpan = max(cellSize - atlasTexelSize, cellSize * 0.5);
    return float2(col, mappedRow) * cellSize + inset + localUV * innerSpan;
}

float4 SampleBakedWaveAtlasVertex(
    TEXTURE2D_PARAM(atlasTex, atlasSampler),
    float2 tiledUV,
    float animPhase,
    float2 gridSize,
    float2 atlasTexelSize,
    float flipY,
    float lod = 0.0
){
    float totalFrames = max(1.0, gridSize.x * gridSize.y);
    float wrapped = frac(animPhase) * totalFrames;
    float f0 = floor(wrapped);
    float f1 = fmod(f0 + 1.0, totalFrames);
    float t = frac(wrapped);

    float2 uv0 = CalcBakedFlipbookUV(tiledUV, f0, gridSize, atlasTexelSize, flipY);
    float2 uv1 = CalcBakedFlipbookUV(tiledUV, f1, gridSize, atlasTexelSize, flipY);

    float4 s0 = SAMPLE_TEXTURE2D_LOD(atlasTex, atlasSampler, uv0, lod);
    float4 s1 = SAMPLE_TEXTURE2D_LOD(atlasTex, atlasSampler, uv1, lod);
    return lerp(s0, s1, t);
}

float4 SampleBakedWaveAtlasFrag(
    TEXTURE2D_PARAM(atlasTex, atlasSampler),
    float2 tiledUV,
    float animPhase,
    float2 gridSize,
    float2 atlasTexelSize,
    float flipY
){
    float totalFrames = max(1.0, gridSize.x * gridSize.y);
    float wrapped = frac(animPhase) * totalFrames;
    float f0 = floor(wrapped);
    float f1 = fmod(f0 + 1.0, totalFrames);
    float t = frac(wrapped);

    float2 cellSize = 1.0 / max(gridSize, float2(1.0, 1.0));
    // Derivatives computed BEFORE frac() to avoid mipmap seam lines at tile boundaries
    float2 dx = ddx(tiledUV) * cellSize;
    float2 dy = ddy(tiledUV) * cellSize;

    float2 uv0 = CalcBakedFlipbookUV(tiledUV, f0, gridSize, atlasTexelSize, flipY);
    float2 uv1 = CalcBakedFlipbookUV(tiledUV, f1, gridSize, atlasTexelSize, flipY);

    float4 s0 = SAMPLE_TEXTURE2D_GRAD(atlasTex, atlasSampler, uv0, dx, dy);
    float4 s1 = SAMPLE_TEXTURE2D_GRAD(atlasTex, atlasSampler, uv1, dx, dy);
    return lerp(s0, s1, t);
}

float4 SampleBakedWaveArrayVertex(
    TEXTURE2D_ARRAY_PARAM(waveArray, waveArraySampler),
    float2 tiledUV,
    float animPhase,
    float frameCount,
    float lod = 0.0
){
    float totalFrames = max(1.0, frameCount);
    float wrapped = frac(animPhase) * totalFrames;
    float f0 = floor(wrapped);
    float f1 = fmod(f0 + 1.0, totalFrames);
    float t = frac(wrapped);

    float4 s0 = SAMPLE_TEXTURE2D_ARRAY_LOD(waveArray, waveArraySampler, tiledUV, f0, lod);
    float4 s1 = SAMPLE_TEXTURE2D_ARRAY_LOD(waveArray, waveArraySampler, tiledUV, f1, lod);
    return lerp(s0, s1, t);
}

float4 SampleBakedWaveArrayFrag(
    TEXTURE2D_ARRAY_PARAM(waveArray, waveArraySampler),
    float2 tiledUV,
    float animPhase,
    float frameCount
){
    float totalFrames = max(1.0, frameCount);
    float wrapped = frac(animPhase) * totalFrames;
    float f0 = floor(wrapped);
    float f1 = fmod(f0 + 1.0, totalFrames);
    float t = frac(wrapped);

    float4 s0 = SAMPLE_TEXTURE2D_ARRAY(waveArray, waveArraySampler, tiledUV, f0);
    float4 s1 = SAMPLE_TEXTURE2D_ARRAY(waveArray, waveArraySampler, tiledUV, f1);
    return lerp(s0, s1, t);
}

/**
    Decode packed RG normal XY + B height + A foam with dual non-integer rotated scale anti-repetition.
    Scale B is rotated by 37 deg (cos=0.7986355, sin=0.6018150) and counter-rotated back after sampling.
*/
void DecodeDualBakedWaveSample(
    float4 sampleA,
    float4 sampleB,
    float dualBlendWeight,
    float normalScale,
    out float3 tangentNormal,
    out float signedHeight,
    out float foamMask
){
    float2 nA = (sampleA.rg * 2.0 - 1.0) * normalScale;
    float2 nBLocal = (sampleB.rg * 2.0 - 1.0) * normalScale;
    // Counter-rotate sample B normal XY by -37 deg back into A's tangent frame
    const float cos37 = 0.79863551;
    const float sin37 = 0.60181502;
    float2 nB = float2(cos37 * nBLocal.x + sin37 * nBLocal.y, -sin37 * nBLocal.x + cos37 * nBLocal.y);

    float wB = saturate(dualBlendWeight);
    float wA = 1.0 - wB * 0.35;
    float2 mergedXY = nA * wA + nB * wB;
    float nz = sqrt(saturate(1.0 - dot(mergedXY, mergedXY)));
    tangentNormal = normalize(float3(mergedXY, max(0.05, nz)));

    float hA = (sampleA.b - 0.5) * 2.0;
    float hB = (sampleB.b - 0.5) * 2.0;
    signedHeight = hA * wA + hB * wB;

    foamMask = saturate(max(sampleA.a, sampleB.a * (0.85 * saturate(wB * 1.4))));
}

float2 CalcDualRotatedUV(float2 worldXZ, float scaleB, float2 offsetB){
    const float cos37 = 0.79863551;
    const float sin37 = 0.60181502;
    float2 rotXZ = float2(cos37 * worldXZ.x - sin37 * worldXZ.y, sin37 * worldXZ.x + cos37 * worldXZ.y);
    return rotXZ * scaleB + offsetB;
}

#endif //WAVE_LIB_HLSL