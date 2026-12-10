Shader "Custom/stone"
{
    Properties
    {
        _BaseColor ("Base Color", Color) = (0.4, 0.4, 0.4, 1)   // 石板灰
        _SlateSize ("Slate Size", Float) = 2.0                  // 每单位石板大小
        _BumpStrength ("Bump Strength", Float) = 0.15           // 法线起伏强度
        _Smoothness ("Smoothness", Range(0, 1)) = 0.8           // 光滑度（控制高光）
        _SpecPower ("Specular Power", Float) = 32.0             // 高光锐利度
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
                float4 _BaseColor;
                float4 _GroutColor;
                float _SlateSize;
                float _BumpStrength;
                float _Smoothness;
                float _SpecPower;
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
            };

            // 基础 2D 噪声函数
            float hash21(float2 p) {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }
            
            // 简单平滑噪声
            float noise(float2 p) {
                float2 i = floor(p);
                float2 f = frac(p);
                f = f * f * (3.0 - 2.0 * f);
                float a = hash21(i);
                float b = hash21(i + float2(1.0, 0.0));
                float c = hash21(i + float2(0.0, 1.0));
                float d = hash21(i + float2(1.0, 1.0));
                return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
            }

            Varyings vert(Attributes input)
            {
                Varyings output;
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS);
                
                output.positionCS = posInputs.positionCS;
                output.positionWS = posInputs.positionWS;
                output.normalWS = normInputs.normalWS;
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // ==========================================
                // 1. 石板缝隙计算 (通过噪声生成网格)
                // ==========================================
                // 将世界坐标缩放，划分成一块一块的
                // float2 uv = input.positionWS.xz * _SlateSize; 
                
                // 用 frac 生成 0~1 的网格线
                // float2 grid = abs(frac(uv - 0.5) - 0.5); 
                
                // 取 x 和 y 方向上的最小值作为距离缝隙的线
                // float minDistToEdge = min(grid.x, grid.y); 
                
                // 制作黑色缝隙遮罩 (距离边缘越近越黑)
                // float groutMask = smoothstep(0.0, 0.05, minDistToEdge); 
                
                // 石板颜色
                float3 albedo = lerp(_GroutColor.rgb, _BaseColor.rgb, 1.0/*groutMask*/);

                // 石板表面增加一点自然的斑驳噪点
                float stoneNoise = noise(input.positionWS.xz * _SlateSize * 5.0);
                albedo *= (0.8 + stoneNoise * 0.4); 

                // ==========================================
                // 2. 扭曲法线 (Normal Perturbation)
                // ==========================================
                // 为了模拟石头表面的坑洼，我们对噪点图求导（计算梯度），然后用来扰动基础法线
                float eps = 0.05;
                float height = noise(input.positionWS.xz * _SlateSize * 10.0); // 获取当前点高度
                float hx = noise((input.positionWS.xz + float2(eps, 0.0)) * _SlateSize * 10.0); // X方向偏移后的高度
                float hz = noise((input.positionWS.xz + float2(0.0, eps)) * _SlateSize * 10.0); // Z方向偏移后的高度

                // 计算切线空间上的扰动法线 (原理：曲面的偏导数)
                float3 bump = float3(height - hx, 0, height - hz) * _BumpStrength;
                // 将扰动应用到原本的世界法线上（因为地面是平的，直接加在 Y 轴上）
                float3 perturbedNormal = normalize(input.normalWS + float3(bump.x, bump.y, bump.z));

                // ==========================================
                // 3. 光照计算 (Blinn-Phong)
                // ==========================================
                Light mainLight = GetMainLight();
                float3 lightDir = mainLight.direction;
                float3 viewDir = normalize(GetCameraPositionWS() - input.positionWS);
                
                // 此时使用的法线是我们刚刚“扭曲”过的
                float diffuse = saturate(dot(perturbedNormal, lightDir));
                
                float3 halfVec = normalize(lightDir + viewDir);
                // 高光
                float specular = pow(saturate(dot(perturbedNormal, halfVec)), _SpecPower) * _Smoothness;
                // 环境光
                float3 ambient = 0.2 * albedo;

                // 最终颜色 = 基础色*漫反射 + 环境光 + 高光(偏白)
                float3 finalColor = albedo * diffuse + ambient + float3(1,1,1) * specular;

                return half4(finalColor, 1.0);
            }
            ENDHLSL
        }
    }
}
