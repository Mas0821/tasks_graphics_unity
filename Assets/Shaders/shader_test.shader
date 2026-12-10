Shader "Custom/shader_test"
{
    Properties
    {
        [MainColor] _BaseColor("Base Color", Color) = (1, 1, 1, 1)
        [MainTexture] _BaseMap("Base Map", 2D) = "white" {}
        [CusMainColor]_MainColor ("Effect Color", Color) = (1, 0.5, 0, 1)
        [CusSpeed]_Speed ("Animation Speed", Float) = 1.0
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" }

        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            
            // 引入 URP 核心库（包含各种矩阵和工具函数）
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            // 2. 声明属性（必须和 Properties 里的名字一模一样）
            // 注意：HLSL 里 float 用 half 更省性能，但这里为了兼容你的课设习惯用 float
            CBUFFER_START(UnityPerMaterial)
                float4 _MainColor;
                float _Speed;
            CBUFFER_END

            // 顶点输入结构体
            struct Attributes
            {
                float4 positionOS : POSITION; // 模型空间位置
                float3 normalOS   : NORMAL;   // 模型空间法线
            };

            // 顶点到片元的传递结构体
            struct Varyings
            {
                float4 positionCS : SV_POSITION; // 裁剪空间位置
                float3 normalWS   : TEXCOORD0;   // 世界空间法线
                float3 positionWS : TEXCOORD1;   // 世界空间位置
            };

            // 顶点着色器
            Varyings vert(Attributes input)
            {
                Varyings output;
                // URP 提供的便捷函数：一键处理坐标和法线转换
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS);

                output.positionCS = posInputs.positionCS;
                output.positionWS = posInputs.positionWS;
                output.normalWS = normInputs.normalWS;
                return output;
            }

            // 片元着色器（特效写在这里）
            half4 frag(Varyings input) : SV_Target
            {
                // 这里的数学逻辑，尽情发挥你图形学课上学的东西
                // 比如用 _Time.y 做一个随时间变化的呼吸灯效果
                float pulse = (sin(_Time.y * _Speed) * 0.5 + 0.5);
                
                // 输出颜色
                return _MainColor * pulse;
            }
            ENDHLSL
        }
    }
}