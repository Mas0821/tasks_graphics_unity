Shader "Custom/grass"
{
    Properties
    {
        [MainColor] _BaseColor("Base Color", Color) = (1, 1, 1, 1)
        [MainTexture] _BaseMap("Base Map", 2D) = "white" {}
        _DeepColor ("Deep Green", Color) = (0.05, 0.2, 0.05, 1)   // 底部深绿
        _TipColor ("Tip Green", Color) = (0.4, 0.8, 0.2, 1)      // 顶部浅绿
        _NoiseScale ("Noise Scale", Float) = 15.0                // 草地斑驳感
        _WindSpeed ("Wind Speed", Float) = 2.0                   // 风速
        _WindStrength ("Wind Strength", Float) = 0.1             // 摇摆幅度
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" }

        Pass
        {
            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _DeepColor;
                float4 _TipColor;
                float _NoiseScale;
                float _WindSpeed;
                float _WindStrength;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 normalWS   : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                float3 positionOS : TEXCOORD2; // 传递模型局部坐标（用于计算草叶的上下渐变）
            };

            // --- 核心数学工具：简单的伪随机噪声函数 ---
            float hash21(float2 p) {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            Varyings vert(Attributes input)
            {
                Varyings output;
                
                // 1. 获取基础位置
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS);
                
                // 2. 实现风吹摇曳效果（顶点动画）
                // 用世界坐标的 X 和 Z 加上时间，做正弦波偏移
                float windPhase = _Time.y * _WindSpeed + posInputs.positionWS.x * 0.5 + posInputs.positionWS.z * 0.5;
                float windOffset = sin(windPhase) * _WindStrength;
                
                // 只让物体的上半部分（假设局部坐标 Y > 0 是顶部）摇摆，根部保持不动
                float heightMask = max(0, input.positionOS.y); 
                
                // 将偏移应用到世界坐标的 X 和 Z 轴上
                output.positionWS = posInputs.positionWS + float3(windOffset, 0, windOffset * 0.5) * heightMask;
                output.positionCS = TransformWorldToHClip(output.positionWS); // 转换到裁剪空间
                
                output.normalWS = normInputs.normalWS;
                output.positionOS = input.positionOS.xyz;
                
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // 1. 生成空间噪声（制造草地颜色的斑驳感）
                // 根据世界坐标XY生成0~1的随机数
                float noise = hash21(input.positionWS.xz * _NoiseScale);
                
                // 2. 根据模型局部坐标高度，生成上下渐变
                // 假设模型 Y 在 0~1 之间。如果你用的是 Cube，Y 可能是 -0.5~0.5
                float heightFactor = saturate(input.positionOS.y + 0.5); // 将范围映射到 0~1
                
                // 3. 颜色混合：根深蒂固（深绿），顶端（浅绿），混合噪声
                float3 grassColor = lerp(_DeepColor.rgb, _TipColor.rgb, heightFactor);
                grassColor = lerp(grassColor, grassColor * (0.5 + noise), 0.5); // 用噪声打乱颜色

                // 4. 简单的光照计算 (Lambert 漫反射)
                // 获取主光源
                Light mainLight = GetMainLight();
                float NdotL = saturate(dot(input.normalWS, mainLight.direction));
                
                // 环境光 + 漫反射
                float3 lighting = mainLight.color * NdotL + 0.2; 

                // 5. 边缘发光（Rim Light）：模拟草地边缘被光透射的效果
                float3 viewDir = normalize(GetCameraPositionWS() - input.positionWS);
                float rim = pow(1.0 - saturate(dot(input.normalWS, viewDir)), 3.0);
                
                float3 finalColor = grassColor * lighting + grassColor * rim * 0.5;

                return half4(finalColor, 1.0);
            }
            ENDHLSL
        }
    }
}
