#include <transform>
#include <normal>
#include <view>

// Матрицы камеры
float4x4 matView : VIEW;
float4x4 matProj : PROJECTION;

// Параметры размытия
float2 fBlurStep = float2(0.004167, 0.007407);
float fBlurAmount = 2.0;

// Размер пикселя карты глубины (240x135)
float2 fDepthPixel = float2(0.004167, 0.007407);
float fNeighborRadius = 1.0;

// Текстуры
texture entSkin1;
texture mtlSkin1;
texture mtlSkin2;

// Базовая текстура поверхности
sampler sSurface = sampler_state
{
    Texture = <entSkin1>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

// Цвет сцены
sampler sScene = sampler_state
{
    Texture = <mtlSkin1>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

// Карта глубины
sampler sDepth = sampler_state
{
    Texture = <mtlSkin2>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

// Параметры отражения
float fDepthRange = 5000.0;
float fRayStep = 40.0;
float fMaxDistance = 800.0;
float fThickness = 30.0;
float fReflection = 0.3;
float fEdgeSoftness = 80.0;

// Single-pass edge coverage. Set both to zero to restore the previous output.
float fEdgeAA = 1;          // 0..1: soften low-coverage hit boundaries
float fScreenFadePixels = 16.0; // soft transition at the source image border
float4 vecViewPort;           // engine-provided dimensions and reciprocal size

struct VS_OUT
{
    float4 Pos : POSITION;
    float2 Tex : TEXCOORD0;
    float3 ViewPos : TEXCOORD1;
    float3 ViewNormal : TEXCOORD2;
};

VS_OUT vs_main(
    float4 inPos : POSITION,
    float3 inNormal : NORMAL,
    float4 inTex : TEXCOORD0
)
{
    VS_OUT Out;

    Out.Pos = DoTransform(inPos);
    Out.Tex = inTex.xy;

    Out.ViewPos = DoView(inPos).xyz;

    float3 N = DoNormal(inNormal);
    Out.ViewNormal = mul(float4(N, 0.0), matView).xyz;

    return Out;
}

// Распаковка RGB24
float DecodeDepth(float3 encoded)
{
    return dot(
        encoded,
        float3(1.0, 1.0/255.0, 1.0/65025.0)
    );
}

// Получение глубины
float SampleDepth(float2 uv)
{
    // Explicit LOD: implicit derivatives would force SM3 loop unrolling.
    return DecodeDepth(tex2Dlod(sDepth, float4(uv, 0.0, 0.0)).rgb)
        * fDepthRange;
}

// Размытие цвета отражения
float4 BlurReflection(float2 uv)
{
    float2 offset = fBlurStep * fBlurAmount;

    float4 color = tex2Dlod(sScene, float4(uv, 0.0, 0.0)) * 0.4;

    color += tex2Dlod(sScene, float4(uv + float2( offset.x, 0), 0.0, 0.0)) * 0.15;
    color += tex2Dlod(sScene, float4(uv + float2(-offset.x, 0), 0.0, 0.0)) * 0.15;
    color += tex2Dlod(sScene, float4(uv + float2(0,  offset.y), 0.0, 0.0)) * 0.15;
    color += tex2Dlod(sScene, float4(uv + float2(0, -offset.y), 0.0, 0.0)) * 0.15;

    return color;
}

// Test a depth texel without adding nested control flow to the ray loop.
void ConsiderDepth(float2 uv, float rayDepth,
    inout float2 bestUV, inout float bestDifference,
    inout float coverage, float invSoftness)
{
    float depth = SampleDepth(uv);
    float difference = abs(rayDepth - depth);
    bool valid = (uv.x >= 0.0 && uv.x <= 1.0 &&
        uv.y >= 0.0 && uv.y <= 1.0 && depth >= 1.0);
    bool better = valid && difference < bestDifference;

    // Reuse this depth fetch for the coverage mask as well as hit selection.
    // A neighbor on the background side of a silhouette contributes zero.
    float support = saturate((fThickness + fEdgeSoftness - difference) * invSoftness);
    coverage += valid ? support * 0.15 : 0.0;

    bestUV = better ? uv : bestUV;
    bestDifference = better ? difference : bestDifference;
}

float4 ps_main(VS_OUT In) : COLOR
{
    float4 surface = tex2D(sSurface, In.Tex);
    float3 N = normalize(In.ViewNormal);
    float3 I = normalize(In.ViewPos);
    if (dot(I, N) > 0.0)
        N = -N;

    float3 R = normalize(reflect(I, N));
    float3 RayPos = In.ViewPos + N * 1.0;

    // Project the start and direction once; projection is a linear transform.
    float4 projPos = mul(float4(RayPos, 1.0), matProj);
    float4 projDirection = mul(float4(R, 0.0), matProj);

    float PrevDifference = 0.0;
    float PrevRayDepth = 0.0;
    float2 PrevUV = float2(0.0, 0.0);
    float PrevValid = 0.0;

    if (projPos.w > 0.0)
    {
        float2 startNdc = projPos.xy / projPos.w;
        float2 startUV = float2(0.5 * (1.0 + startNdc.x),
                               0.5 * (1.0 - startNdc.y));
        if (startUV.x >= 0.0 && startUV.x <= 1.0 &&
            startUV.y >= 0.0 && startUV.y <= 1.0)
        {
            float startSceneDepth = SampleDepth(startUV);
            if (startSceneDepth >= 1.0)
            {
                PrevDifference = projPos.w - startSceneDepth;
                PrevRayDepth = projPos.w;
                PrevUV = startUV;
                PrevValid = 1.0;
            }
        }
    }

    float2 reflectionUV = float2(0.0, 0.0);
    float reflectionWeight = 0.0;
    float2 neighborOffset = fDepthPixel * fNeighborRadius;
    float invSoftness = 1.0 / max(fEdgeSoftness, 0.0001);

    // Explicit LOD permits a real loop. A single break also avoids a crash
    // in the legacy D3DCompiler_42 optimizer with multiple loop exits.
    [loop]
    for (int i = 0; i < 20; i++)
    {
        float stepSize = (i < 4) ? 10.0 : fRayStep;
        projPos += projDirection * stepSize;

        bool stopRay = (projPos.w <= 0.0);
        if (!stopRay)
        {
            float2 ndc = projPos.xy / projPos.w;
            float2 uv = float2(0.5 * (1.0 + ndc.x),
                              0.5 * (1.0 - ndc.y));
            stopRay = (uv.x < 0.0 || uv.x > 1.0 ||
                       uv.y < 0.0 || uv.y > 1.0);
            if (!stopRay)
            {
                float sceneDepth = SampleDepth(uv);
                if (sceneDepth < 1.0)
                {
                    PrevValid = 0.0;
                }
                else
                {
                    float rayDepth = projPos.w;
                    float difference = rayDepth - sceneDepth;
                    if (PrevValid > 0.5 && PrevDifference < 0.0 &&
                        difference >= 0.0)
                    {
                        float t = saturate(-PrevDifference /
                            (difference - PrevDifference));
                        float2 hitUV = lerp(PrevUV, uv, t);
                        float hitRayDepth = lerp(PrevRayDepth, rayDepth, t);

                        float2 bestUV = hitUV;
                        float centerDepth = SampleDepth(hitUV);
                        float bestDifference = (centerDepth >= 1.0) ?
                            abs(hitRayDepth - centerDepth) : 100000.0;
                        float coverage = (centerDepth >= 1.0) ?
                            saturate((fThickness + fEdgeSoftness - bestDifference)
                                * invSoftness) * 0.4 : 0.0;
                        ConsiderDepth(hitUV + float2(neighborOffset.x, 0.0),
                            hitRayDepth, bestUV, bestDifference, coverage, invSoftness);
                        ConsiderDepth(hitUV - float2(neighborOffset.x, 0.0),
                            hitRayDepth, bestUV, bestDifference, coverage, invSoftness);
                        ConsiderDepth(hitUV + float2(0.0, neighborOffset.y),
                            hitRayDepth, bestUV, bestDifference, coverage, invSoftness);
                        ConsiderDepth(hitUV - float2(0.0, neighborOffset.y),
                            hitRayDepth, bestUV, bestDifference, coverage, invSoftness);

                        if (bestDifference < fThickness + fEdgeSoftness)
                        {
                            float edgeFade = 1.0 - smoothstep(fThickness,
                                fThickness + fEdgeSoftness, bestDifference);
                            float neighborFade = 1.0 - saturate(
                                length((bestUV - hitUV) / fDepthPixel) * 0.15);
                            reflectionUV = bestUV;
                            float coverageFade = lerp(1.0, coverage, saturate(fEdgeAA));
                            reflectionWeight = fReflection * edgeFade * neighborFade * coverageFade;
                            stopRay = true;
                        }
                    }

                    PrevDifference = difference;
                    PrevRayDepth = rayDepth;
                    PrevUV = uv;
                    PrevValid = 1.0;

                    // Keep the original distance limit and invalid-depth behavior.
                    stopRay = stopRay || (i * fRayStep >= fMaxDistance);
                }
            }
        }

        if (stopRay)
            break;
    }

    // Soften the actual screen-space cutoff rather than blurring color alone.
    // All pixels reach this code, including misses; gradients remain outside
    // the dynamic ray loop and do not force the SM3 compiler to unroll it.
    if (fScreenFadePixels > 0.0)
    {
        float2 edgePixels = min(reflectionUV, 1.0 - reflectionUV)
            / max(vecViewPort.zw, float2(0.000001, 0.000001));
        float fade = saturate(min(edgePixels.x, edgePixels.y)
            / max(fScreenFadePixels, 0.0001));
        reflectionWeight *= fade * fade * (3.0 - 2.0 * fade);
    }

    // A small inward coverage filter reduces the remaining one-pixel jumps.
    // Using derivatives only for edge magnitude is portable across SM3 GPUs;
    // reconstructing neighboring colors from derivatives is not reliable.
    float edgeChange = abs(ddx(reflectionWeight)) + abs(ddy(reflectionWeight));
    float edge = saturate(edgeChange / max(abs(fReflection), 0.0001));
    reflectionWeight *= 1.0 - 0.25 * saturate(fEdgeAA) * edge;

    // Original five-tap color blur: no extra scene or depth texture fetches.
    if (reflectionWeight == 0.0)
        return surface;
    return lerp(surface, BlurReflection(reflectionUV), reflectionWeight);
}

technique ssr_reflection
{
    pass one
    {
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}

technique fallback { pass one {} }