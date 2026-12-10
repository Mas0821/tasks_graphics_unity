Shader "Custom/grass_pix_cube"
{
    Properties
    {
        _Density ("Grass Density", Range(0, 1)) = 0.85

        _CellSize ("Root Cell Size", Range(0.005, 0.1)) = 0.02
        _BladeHeight ("Blade Height", Range(0.05, 0.5)) = 0.42
        _BladeWidth ("Blade Width", Range(0.001, 0.03)) = 0.006
        _BladeThickness ("Blade Thickness", Range(0.001, 0.02)) = 0.004

        _WindStrength ("Wind Strength", Range(0, 0.1)) = 0.015
        _WindSpeed ("Wind Speed", Range(0, 5)) = 1.0

        _RayStep ("Ray Step", Range(0.001, 0.01)) = 0.0025

        _GrassColor ("Grass Color", Color) = (0.12, 0.42, 0.10, 1)
        _TipColor ("Tip Color", Color) = (0.45, 0.75, 0.18, 1)
    }

    SubShader
    {
        Tags
        {
            "RenderPipeline" = "UniversalPipeline"
            "RenderType" = "Opaque"
            "Queue" = "Geometry"
        }

        Pass
        {
            Name "GrassRaymarch"

            Tags { "LightMode" = "UniversalForward" }

            Cull Back
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM

            #pragma vertex Vert
            #pragma fragment Frag
            #pragma target 4.5

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float _Density;
                float _CellSize;
                float _BladeHeight;
                float _BladeWidth;
                float _BladeThickness;

                float _WindStrength;
                float _WindSpeed;

                float _RayStep;

                float4 _GrassColor;
                float4 _TipColor;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionOS : TEXCOORD0;
            };

            // Vertex shader
            Varyings Vert(Attributes input)
            {
                Varyings output;

                output.positionCS = TransformObjectToHClip(
                    input.positionOS.xyz
                );

                output.positionOS = input.positionOS.xyz;

                return output;
            }

            // Deterministic integer hash
            uint HashUint(uint x)
            {
                x ^= x >> 16;
                x *= 0x7feb352du;
                x ^= x >> 15;
                x *= 0x846ca68bu;
                x ^= x >> 16;

                return x;
            }

            uint Hash2(int2 p)
            {
                uint x = asuint(p.x);
                uint y = asuint(p.y);

                return HashUint(
                    x ^ HashUint(y + 0x9e3779b9u)
                );
            }

            float Hash01(int2 p)
            {
                return (Hash2(p) & 0x00FFFFFFu) / 16777215.0;
            }

            float2 Hash02(int2 p)
            {
                float a = Hash01(p);
                float b = Hash01(p + int2(173, 91));

                return float2(a, b);
            }


            // --------------------------------------------------
            // Ray / box intersection
            // Cube local bounds: [-0.5, 0.5]
            // --------------------------------------------------

            bool IntersectBox(
                float3 ro,
                float3 rd,
                out float tEnter,
                out float tExit
            )
            {
                float3 boxMin = float3(-0.5, -0.5, -0.5);
                float3 boxMax = float3( 0.5,  0.5,  0.5);

                float3 invDir = 1.0 / rd;

                float3 t0 = (boxMin - ro) * invDir;
                float3 t1 = (boxMax - ro) * invDir;

                float3 tMin = min(t0, t1);
                float3 tMax = max(t0, t1);

                tEnter = max(
                    max(tMin.x, tMin.y),
                    tMin.z
                );

                tExit = min(
                    min(tMax.x, tMax.y),
                    tMax.z
                );

                return tExit >= max(tEnter, 0.0);
            }

            // Procedural grass evaluation:
            //
            // Grass roots are distributed on XZ.
            // Blades grow along +Y.
            // Each blade is a thin 2D plane in XY.
            bool EvaluateGrass(float3 p, out float bladeHeight, out float bladeT)
            {
                bladeHeight = 0;
                bladeT = 0;

                // Ground position inside the volume.
                float groundY = -0.48;

                if (p.y < groundY)
                    return false;

                // Find the root cell.
                int2 cell = int2(
                    floor((p.x + 0.5) / _CellSize),
                    floor((p.z + 0.5) / _CellSize)
                );

                // Density test.
                float randomValue = Hash01(cell);

                if (randomValue > _Density)
                    return false;

                // Small deterministic root displacement.
                float2 jitter = Hash02(cell) - 0.5;

                float2 rootXZ = (float2(cell) + 0.5 + jitter * 0.5) * _CellSize - 0.5;

                // Root position.
                float rootX = rootXZ.x;
                float rootZ = rootXZ.y;

                // Blade height variation.
                float heightVariation = lerp(0.75, 1.0, Hash01(cell + int2(31, 57)));

                bladeHeight = _BladeHeight * heightVariation;

                float localY = p.y - groundY;

                if (localY < 0 || localY > bladeHeight)
                    return false;

                bladeT = localY / bladeHeight;

                // Wind bends the blade.
                float wind =
                    sin(
                        _Time.y * _WindSpeed
                        + rootX * 8.0
                        + rootZ * 5.0
                    );

                float bend = wind * _WindStrength * bladeT * bladeT;

                float bladeCenterX = rootX + bend;

                // Blade becomes narrower near its tip.
                float width = _BladeWidth * (1.0 - bladeT) + _BladeWidth * 0.12;

                // 2D blade shape in the XY plane.
                bool insideX = abs(p.x - bladeCenterX) < width;

                // Thin thickness along Z.
                bool insideZ = abs(p.z - rootZ) < _BladeThickness * 0.5;

                return insideX && insideZ;
            }

            // Fragment shader
            struct FragOutput
            {
                half4 color : SV_Target;
                float depth : SV_Depth;
            };

            FragOutput Frag(Varyings input)
            {
                FragOutput output;

                // Camera position in object-local coordinates.
                float3 rayOrigin = TransformWorldToObject(_WorldSpaceCameraPos);

                // The rasterized cube surface gives us a point
                // along this camera ray.
                float3 rayDirection = normalize(input.positionOS - rayOrigin);

                float tEnter;
                float tExit;

                if (!IntersectBox(rayOrigin, rayDirection, tEnter, tExit))
                {
                    discard;
                }

                float t = max(tEnter, 0.0);

                bool hit = false;

                float3 hitPosition = 0;
                float hitBladeT = 0;

                // March through the volume.
                [loop]
                for (int i = 0; i < 512; i++)
                {
                    if (t > tExit)
                        break;

                    float3 p = rayOrigin + rayDirection * t;

                    float bladeHeight;
                    float bladeT;

                    if (EvaluateGrass(p, bladeHeight, bladeT))
                    {
                        hit = true;
                        hitPosition = p;
                        hitBladeT = bladeT;
                        break;
                    }

                    t += max(_RayStep, 0.0005);
                }

                if (!hit)
                    discard;

                // Simple height-based color.
                float colorT = saturate(hitBladeT);

                float3 grassColor = lerp(
                    _GrassColor.rgb,
                    _TipColor.rgb,
                    smoothstep(0.35, 1.0, colorT)
                );

                // Slight deterministic variation.
                int2 colorCell = int2(
                    floor((hitPosition.xz + 0.5) / _CellSize)
                );

                float variation = Hash01(
                    colorCell + int2(71, 113)
                );

                grassColor *= lerp(0.82, 1.12, variation);

                // Write the actual grass hit depth.
                float3 hitWorld = TransformObjectToWorld(hitPosition);
                float4 hitClip = TransformWorldToHClip(hitWorld);

                output.depth = hitClip.z / hitClip.w;
                output.color = half4(grassColor, 1);

                return output;
            }

            ENDHLSL
        }
    }
}
