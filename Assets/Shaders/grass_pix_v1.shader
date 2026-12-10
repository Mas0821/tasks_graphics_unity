Shader "Custom/grass_pix_v1"
{
    Properties
    {
        [Header(Ground)]
        _BaseColor ("Ground Color", Color) = (0.08, 0.16, 0.07, 1)
        _GrassColor ("Grass Color", Color) = (0.20, 0.48, 0.14, 1)
        _TipColor ("Grass Tip Color", Color) = (0.55, 0.75, 0.25, 1)

        [Header(Grid)]
        _PixelSize ("Pixel Size", Float) = 0.04
        _CellSize ("Root Cell Size", Float) = 0.30

        [Header(Grass)]
        _Density ("Grass Density", Range(0, 1)) = 0.75
        _BladeLength ("Blade Length", Float) = 0.65
        _BladeWidth ("Blade Width", Float) = 0.10

        [Header(Randomness)]
        _RootJitter ("Root Position Randomness", Range(0, 0.5)) = 0.25
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
        }

        Cull Off
        ZWrite On
        ZTest LEqual

        Pass
        {
            HLSLPROGRAM

            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            // ------------------------------------------------
            // Vertex input / output
            // ------------------------------------------------

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
            };

            // ------------------------------------------------
            // Material properties
            // ------------------------------------------------

            CBUFFER_START(UnityPerMaterial)

                float4 _BaseColor;
                float4 _GrassColor;
                float4 _TipColor;

                float _PixelSize;
                float _CellSize;

                float _Density;
                float _BladeLength;
                float _BladeWidth;

                float _RootJitter;

            CBUFFER_END

            // ------------------------------------------------
            // 1. Deterministic integer hash
            // ------------------------------------------------

            uint HashUint(uint x)
            {
                x ^= x >> 16;
                x *= 0x7feb352du;
                x ^= x >> 15;
                x *= 0x846ca68bu;
                x ^= x >> 16;

                return x;
            }

            uint Hash2D(int2 p)
            {
                uint x = asuint(p.x);
                uint y = asuint(p.y);

                return HashUint(
                    x * 0x9e3779b9u ^
                    y * 0x85ebca6bu
                );
            }

            float Hash01(int2 p)
            {
                return (float)Hash2D(p) / 4294967295.0;
            }

            // Independent random values for each root cell.

            float2 RootRandom(int2 cell)
            {
                float r1 = Hash01(cell);

                float r2 = Hash01(
                    cell + int2(193, 7919)
                );

                return float2(r1, r2);
            }

            // ------------------------------------------------
            // 2. Check whether a grid cell contains a root
            // ------------------------------------------------

            bool HasRoot(int2 cell)
            {
                return Hash01(cell) < _Density;
            }

            // ------------------------------------------------
            // 3. Calculate the actual root position
            // ------------------------------------------------

            float2 GetRootPosition(int2 cell)
            {
                float2 randomValue = RootRandom(cell);

                float2 jitter = (randomValue - 0.5)
                    * 2.0 * _RootJitter;

                return (float2(cell) + 0.5 + jitter)
                    * _CellSize;
            }

            // ------------------------------------------------
            // 4. Reverse Root Search
            // ------------------------------------------------

            struct GrassResult
            {
                bool hit;
                float height01;
                float distanceToRoot;
                int2 rootCell;
            };

            GrassResult FindGrass(float2 p)
            {
                GrassResult result;

                result.hit = false;
                result.height01 = 0.0;
                result.distanceToRoot = 0.0;
                result.rootCell = int2(0, 0);

                // Current grid cell.

                int2 currentCell = (int2)floor(
                    p / _CellSize
                );

                // Maximum number of rows to search.
                // The additional rows account for root jitter.

                int maxRows = min(
                    (int)ceil(_BladeLength / _CellSize) + 2,
                    16
                );

                // Search from the nearest root row backwards.
                // Z is the growth direction in this experiment.

                for (int dz = 0; dz <= maxRows; dz++)
                {
                    // Check neighboring columns.

                    for (int dx = -1; dx <= 1; dx++)
                    {
                        int2 candidateCell =
                            currentCell + int2(dx, -dz);

                        // Is there a root here?

                        if (!HasRoot(candidateCell))
                            continue;

                        // Get its fixed world position.

                        float2 root = GetRootPosition(
                            candidateCell
                        );

                        // Position relative to this root.

                        float2 delta = p - root;

                        // A blade only grows in +Z.

                        if (delta.y < 0.0)
                            continue;

                        // Check blade length.

                        if (delta.y > _BladeLength)
                            continue;

                        float t = saturate(
                            delta.y / max(_BladeLength, 0.001)
                        );

                        // Blade tapers towards its tip.

                        float width = _BladeWidth * lerp(
                            0.50,
                            0.08,
                            t
                        );

                        // Is this pixel inside the blade?

                        if (abs(delta.x) > width)
                            continue;

                        // First valid root wins.
                        // All pixels use the same deterministic rule.

                        result.hit = true;
                        result.height01 = t;
                        result.distanceToRoot = delta.y;
                        result.rootCell = candidateCell;

                        return result;
                    }
                }

                return result;
            }

            // ------------------------------------------------
            // Vertex shader
            // ------------------------------------------------

            Varyings vert(Attributes input)
            {
                Varyings output;

                VertexPositionInputs pos =
                    GetVertexPositionInputs(
                        input.positionOS.xyz
                    );

                output.positionCS = pos.positionCS;
                output.positionWS = pos.positionWS;

                return output;
            }

            // ------------------------------------------------
            // Fragment shader
            // ------------------------------------------------

            half4 frag(Varyings input) : SV_Target
            {
                // World-space XZ coordinates.

                float2 worldPos = input.positionWS.xz;

                // Quantize coordinates into pixel cells.
                // Every fragment in the same pixel cell
                // uses the same position.

                float pixelSize = max(_PixelSize, 0.001);

                float2 pixelPos =
                    (floor(worldPos / pixelSize) + 0.5)
                    * pixelSize;

                // Default: ground.

                half3 color = _BaseColor.rgb;

                // Find the grass blade belonging to this pixel.

                GrassResult grass = FindGrass(pixelPos);

                if (grass.hit)
                {
                    float t = grass.height01;

                    // Root -> body -> tip color gradient.

                    color = lerp(
                        _GrassColor.rgb,
                        _TipColor.rgb,
                        smoothstep(0.65, 1.0, t)
                    );
                }
                else
                {
                    // Slight deterministic ground variation.

                    int2 pixelCell = (int2)floor(
                        pixelPos / pixelSize
                    );

                    float noise = Hash01(pixelCell);

                    color *= lerp(
                        0.90,
                        1.08,
                        noise
                    );
                }

                return half4(color, 1.0);
            }

            ENDHLSL
        }
    }

    FallBack Off
}
