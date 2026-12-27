texture gTexture;

sampler TextureSampler = sampler_state
{
    Texture = <gTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 PerspectiveMapPS(float2 uv : TEXCOORD0) : COLOR0
{
    float halfWidth = lerp(0.34, 0.50, saturate(uv.y));
    float centeredX = uv.x - 0.5;

    if (abs(centeredX) > halfWidth)
        return float4(0.0, 0.0, 0.0, 0.0);

    float2 sourceUV;
    sourceUV.x = 0.5 + centeredX / (halfWidth * 2.0);
    sourceUV.y = uv.y;

    float4 color = tex2D(TextureSampler, sourceUV);
    color.rgb *= 0.92;
    return color;
}

technique PerspectiveMap
{
    pass P0
    {
        PixelShader = compile ps_2_0 PerspectiveMapPS();
    }
}
