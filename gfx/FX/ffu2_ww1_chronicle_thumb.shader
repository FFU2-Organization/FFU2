Includes = {
	"buttonstate.fxh"
}

PixelShader =
{
	Samplers =
	{
		MapTexture =
		{
			Index = 0
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "None"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
	}
}

VertexStruct VS_OUTPUT
{
	float4 vPosition : PDX_POSITION;
	float2 vTexCoord : TEXCOORD0;
};

VertexShader =
{
	MainCode VertexShader
	[[
		VS_OUTPUT main(const VS_INPUT v)
		{
			VS_OUTPUT Out;
			Out.vPosition = mul(WorldViewProjectionMatrix, float4(v.vPosition.xyz, 1.0));
			Out.vTexCoord = v.vTexCoord;
			return Out;
		}
	]]
}

PixelShader =
{
	Code
	[[
		// Animated background selector thumbnail: 192 unique 192x108 (16:9) frames @ 48 FPS + real-time lerp
		// Packed across 8 cols x 12 rows (96 tiles) x 2 DXT5 channels (G, A) in 1536x1296 DDS (1.90 MB)
		static const float CHAP_FRAMES  = 192.0;
		static const float PLAYBACK_FPS = 48.0;
		static const float GRID_COLS    = 8.0;
		static const float GRID_ROWS    = 12.0;
		static const float ATLAS_W      = 1536.0;
		static const float ATLAS_H      = 1296.0;

		float safe_mod(float x, float y)
		{
			return x - y * floor(x / y);
		}

		float SampleFrame(float2 uv, float frameIdx)
		{
			frameIdx = clamp(frameIdx, 0.0, CHAP_FRAMES - 1.0);
			float tileIdx = floor(frameIdx * 0.5);
			float chIdx   = safe_mod(frameIdx, 2.0);
			float colIdx  = safe_mod(tileIdx, GRID_COLS);
			float rowIdx  = floor(tileIdx / GRID_COLS);

			float2 cellSize  = float2(1.0 / GRID_COLS, 1.0 / GRID_ROWS);
			float2 halfTexel = float2(0.5 / ATLAS_W, 0.5 / ATLAS_H);

			float2 cellMin = float2(colIdx, rowIdx) * cellSize + halfTexel;
			float2 cellMax = float2(colIdx + 1.0, rowIdx + 1.0) * cellSize - halfTexel;
			float2 atlasUV = clamp(float2(colIdx, rowIdx) * cellSize + uv * cellSize, cellMin, cellMax);

			float4 s = tex2D(MapTexture, atlasUV);
			return (chIdx < 0.5) ? s.g : s.a;
		}

		float SampleInterpFrame(float2 uv, float fFloat)
		{
			float fClamped = clamp(fFloat, 0.0, CHAP_FRAMES - 1.0);
			float f0 = floor(fClamped);
			float f1 = min(f0 + 1.0, CHAP_FRAMES - 1.0);
			float fFrac = frac(fClamped);
			return lerp(SampleFrame(uv, f0), SampleFrame(uv, f1), fFrac);
		}

		float3 RenderThumbColor(float2 rawUV, float t)
		{
			// Aspect-correct center cover-crop of 16:9 frame into 4:3 (192x144) preview button
			float2 vidUV = float2(0.125 + rawUV.x * 0.75, rawUV.y);

			float curFrame = safe_mod(t * PLAYBACK_FPS, CHAP_FRAMES);
			float luma = SampleInterpFrame(vidUV, curFrame);

			float2 vn = rawUV * 2.0 - 1.0;
			float r2  = dot(vn, vn);
			float vig = clamp(1.0 - 0.24 * pow(max(r2, 0.0001), 1.15), 0.50, 1.0);
			float L   = saturate(luma * vig);

			return saturate(float3(L * 1.04, L * 0.98, L * 0.87));
		}
	]]

	MainCode PixelShaderThumbUp
	[[
		float4 main(VS_OUTPUT input) : PDX_COLOR
		{
			float3 col = RenderThumbColor(input.vTexCoord, max(Time, 0.0));
			return float4(col, 1.0) * Color;
		}
	]]

	MainCode PixelShaderThumbOver
	[[
		float4 main(VS_OUTPUT input) : PDX_COLOR
		{
			float3 col = RenderThumbColor(input.vTexCoord, max(Time, 0.0));
			col = saturate(col * 1.12 + 0.03);
			return float4(col, 1.0) * Color;
		}
	]]

	MainCode PixelShaderThumbDown
	[[
		float4 main(VS_OUTPUT input) : PDX_COLOR
		{
			float3 col = RenderThumbColor(input.vTexCoord, max(Time, 0.0));
			col = saturate(col * 0.88);
			return float4(col, 1.0) * Color;
		}
	]]
}

BlendState BlendState
{
	BlendEnable = yes
	SourceBlend = "src_alpha"
	DestBlend   = "inv_src_alpha"
}

Effect Up      { VertexShader = "VertexShader" PixelShader = "PixelShaderThumbUp" }
Effect Down    { VertexShader = "VertexShader" PixelShader = "PixelShaderThumbDown" }
Effect Disable { VertexShader = "VertexShader" PixelShader = "PixelShaderThumbUp" }
Effect Over    { VertexShader = "VertexShader" PixelShader = "PixelShaderThumbOver" }
