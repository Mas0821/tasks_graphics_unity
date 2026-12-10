Shader "Custom/grassPix"
{
    Properties
    {
        _BaseColor ("Base Color (Ground)", Color) = (0.1, 0.3, 0.1, 1)
        _GrassColor ("Grass Color", Color) = (0.2, 0.6, 0.2, 1)
        _HighlightColor ("Highlight Color", Color) = (0.8, 1.0, 0.6, 1)
        _ShadowColor ("Shadow Color", Color) = (0.05, 0.2, 0.05, 1)
        
        _PixelSize ("Pixel Size (World Unit)", Float) = 0.1  // 越小越精细
        _Density ("Grass Density", Range(0, 1)) = 0.6
        
        _WindSpeed ("Wind Speed", Float) = 2.0
        _WindFrequency ("Wind Frequency", Float) = 0.5
        _WindStrength ("Wind Strength", Float) = 0.2
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        Cull Off

        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
            };

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;
                float4 _GrassColor;
                float4 _HighlightColor;
                float4 _ShadowColor;
                float _PixelSize;
                float _Density;
                float _WindSpeed;
                float _WindFrequency;
                float _WindStrength;
            CBUFFER_END

            // 伪随机 Hash
            float hash(float2 p)
            {
                return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453123);
            }

            Varyings vert(Attributes input)
            {
                Varyings output;
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                output.positionCS = posInputs.positionCS;
                output.positionWS = posInputs.positionWS;
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // 1. 核心：使用世界坐标的 XZ 平面
                // 将世界坐标根据 _PixelSize 进行网格量化（产生像素块）
                float2 worldGrid = floor(input.positionWS.xz / _PixelSize);
                
                // 2. 计算风
                // 风是随着时间流动的宏观波浪 (叠加两层噪声模拟)
                float windPhase1 = _Time.y * _WindSpeed + worldGrid.x * _WindFrequency;
                float windPhase2 = _Time.y * _WindSpeed * 0.7 + worldGrid.y * _WindFrequency * 1.3;
                float windWave = (sin(windPhase1) + cos(windPhase2)) * 0.5;
                
                // 3. 反向寻根（计算当前像素是不是草）
                // 根据风的偏移，算出它对应的“根”在哪里
                float2 rootPos = worldGrid - windWave * _WindStrength;
                
                // 4. 判断根部有没有草
                float rootHash = hash(rootPos);
                
                // 基础底色（如果没草，露出泥土色或暗绿色）
                half3 color = _BaseColor.rgb;
                float brightness = 0.8 + windWave * 0.2; // 让整体亮度随风起伏

                if (rootHash < _Density)
                {
                    // 有草！
                    // 使用深度（或者距离相机的距离）来制造一簇簇的细节
                    float noiseVal = hash(rootPos * 3.5 + windWave);
                    
                    if (noiseVal > 0.8)
                    {
                        // 草尖的反光 (对应图2中星星点点的亮白色)
                        color = _HighlightColor.rgb;
                    }
                    else if (noiseVal > 0.4)
                    {
                        // 主草体 (随风变亮变暗)
                        color = _GrassColor.rgb * brightness;
                    }
                    else
                    {
                        // 草的阴影处
                        color = _ShadowColor.rgb;
                    }
                }
                else
                {
                    // 没有草，只有泥土
                    // 加入轻微的噪声变化，避免死板
                    float dirtNoise = hash(worldGrid) * 0.1;
                    color = _BaseColor.rgb + dirtNoise;
                }

                // 5. 模拟大范围的云层阴影（图2中深绿色的斜条纹）
                // float shadowPattern = sin(input.positionWS.x * 0.2 + input.positionWS.z * 0.1 + _Time.y * 0.5);
                // if (shadowPattern > 0.5)
                // {
                //     color *= 0.7; // 降低亮度
                // }

                return half4(color, 1.0);
            }
            ENDHLSL
        }
    }
}