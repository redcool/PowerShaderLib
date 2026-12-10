#if !defined(SKY_LIB_HLSL)
#define SKY_LIB_HLSL



float3 CalcCloud(float3 localPos, sampler3D noiseTex,
    float3 cloudDir, float scale, float speed, float2 distribution, float cloudIntensity,
    float cloudDisappearHeight, half3 cloudMaxColor, half3 cloudMinColor, half exposure,
    float2 scaleRay = float2(0.032,0.06)
    ){
    localPos /= (max(localPos.y,scaleRay.x) + scaleRay.y); // make clouds more dense when closer to horizon
    float4 noise = tex3D(noiseTex,localPos * scale + cloudDir * _Time.x * speed);
    float upAtten = max(0.05,dot(_WorldSpaceLightPos0.xyz,half3(0,1,0)));
    float noiseAtten = (dot(1-noise.xyz,half3(0,0.5,1))) ;
    // noiseAtten = (noiseAtten*noiseAtten);

    float cloud = smoothstep(distribution.x,distribution.y,1 - noise.x) * cloudIntensity;
    cloud *= smoothstep(0.,0.3,localPos.y - cloudDisappearHeight);
    cloud *= noiseAtten  * upAtten;
    cloud *= exposure;
    cloud = saturate(cloud);
    return lerp(cloudMinColor,cloudMaxColor, cloud) * cloud;
}

float3 CalcCloud2(float3 localPos, sampler3D noiseTex,
    float3 cloudDir, float scale, float speed, float2 distribution, float cloudIntensity,
    float cloudDisappearHeight, half3 cloudMaxColor, half3 cloudMinColor, half exposure){
    float2 scaleRay = float2(0.032,0.06);
    float3 c = CalcCloud(localPos, noiseTex, cloudDir, scale*2, speed, distribution, cloudIntensity, cloudDisappearHeight, cloudMaxColor, cloudMinColor, exposure,(float2)0);
    float3 c2  = CalcCloud(localPos, noiseTex, cloudDir, scale, speed, distribution, cloudIntensity, cloudDisappearHeight, cloudMaxColor, cloudMinColor, exposure,scaleRay);
    return lerp(c, c2, 0.5);
}

#endif