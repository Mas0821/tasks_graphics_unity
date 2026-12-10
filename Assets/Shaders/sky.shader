Shader "Custom/sky"
{
    Properties
    {
        _SkyColor ("Sky Color", Color) = (0.2, 0.5, 1.0, 1)
        _CloudColor ("Cloud Color", Color) = (1, 1, 1, 1)
        _PixelSize ("Pixel Size (Grid Density)", Range(100, 500)) = 300
        _CloudSpeed ("Cloud Speed", Float) = 0.05
        _CloudThreshold ("Cloud Coverage", Range(0, 1)) = 0.45
        _CloudScale ("Cloud Scale", Float) = 4.0
    }

    SubShader
    {
        Tags 
        { 
            "RenderType" = "Background" 
            "RenderPipeline" = "UniversalPipeline" 
            "Queue" = "Background"
        }
        
        // 1. 只渲染内壁，剔除外部
        Cull Front  // Off ?    // 关闭背面剔除，让摄像机在球体内部也能看到面
        // 2. 开启深度写入，防止透明
        ZWrite On 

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
                float4 _SkyColor;
                float4 _CloudColor;
                float _PixelSize;
                float _CloudSpeed;
                float _CloudThreshold;
                float _CloudScale;
            CBUFFER_END

            // 简单的 2D 伪随机噪声函数（用于生成云朵形状）
            float hash(float2 p)
            {
                return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453123);
            }

            // 像素级别的 Value Noise（确保云朵也是像素块）
            float noise(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float a = hash(i);
                float b = hash(i + float2(1.0, 0.0));
                float c = hash(i + float2(0.0, 1.0));
                float d = hash(i + float2(1.0, 1.0));
                float2 u = f * f * (3.0 - 2.0 * f); // 平滑插值
                return lerp(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
            }

            Varyings vert(Attributes input)
            {
                Varyings output;
                // 顶点变换
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                output.positionCS = posInputs.positionCS;
                output.positionWS = posInputs.positionWS;
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // 1. 获取视线方向（从摄像机指向球面上的点）
                // 在天空球中，世界坐标位置减去摄像机位置，就是视线方向
                float3 viewDir = normalize(input.positionWS - _WorldSpaceCameraPos);

                // 2. 映射为球面 UV（经纬度映射）
                // 保证无论相机怎么转，云的分布是世界固定的，不会闪烁
                float u = atan2(viewDir.z, viewDir.x) / (2.0 * PI) + 0.5;
                float v = asin(clamp(viewDir.y, -1.0, 1.0)) / PI + 0.5;

                // 3. 核心：像素化（量化球面 UV）
                // 将连续的 UV 空间强行切分为 _PixelSize 大小的网格块
                float2 pixelUV = floor(float2(u, v) * _PixelSize) / _PixelSize;

                // 4. 添加时间流动（让云飘动）
                // 注意：我们在像素化之后的坐标上加时间，云朵就会一格一格地平移
                // 用 frac 让时间在 0~1 之间循环，防止坐标无限变大导致画面拉伸和精度崩溃
                float timeOffset = frac(_Time.y * _CloudSpeed);
                pixelUV.x += timeOffset;

                // 5. 生成云朵噪声（加入缩放控制云层密度）
                // 在 Y 轴加一点偏移，防止极点处全都是云
                float cloudNoise = noise((pixelUV + float2(0, 0.3)) * _CloudScale);
                
                // 叠加几层噪声，让云更厚实
                cloudNoise += noise(pixelUV * _CloudScale * 2.0) * 0.5;
                cloudNoise /= 1.5;

                // 6. 阈值切割（硬边缘像素风）
                // 如果噪声大于阈值，就是云，否则就是天空
                float cloudMask = step(_CloudThreshold, cloudNoise);

                // 7. 混合颜色
                half3 finalColor = lerp(_SkyColor.rgb, _CloudColor.rgb, cloudMask);

                // 极点拉伸补偿（在头顶和脚底，由于球面映射，像素会挤在一起）
                // 这属于进阶处理，这里简单用 v 值做个渐变变暗，增加立体感
                finalColor *= lerp(0.8, 1.0, v);

                return half4(finalColor, 1.0);
            }
            ENDHLSL
        }
    }
}
