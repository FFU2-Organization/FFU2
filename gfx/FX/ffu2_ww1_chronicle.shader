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
		// Single-scene animated background: 192 unique 512x288 (16:9) frames @ 48 FPS + real-time lerp
		// Packed across 8 cols x 12 rows (96 tiles) x 2 DXT5 channels (G, A) in 4096x3456 DDS (13.50 MB)
		static const float CHAP_FRAMES  = 192.0; // Full 4.0s @ 48 FPS, clean hard-cut loop
		static const float PLAYBACK_FPS = 48.0;
		static const float GRID_COLS    = 8.0;
		static const float GRID_ROWS    = 12.0;
		static const float ATLAS_W      = 4096.0;
		static const float ATLAS_H      = 3456.0;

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

		float HashGrain(float2 p, float tStep)
		{
			float h = dot(p, float2(127.1, 311.7)) + tStep * 74.7;
			return frac(sin(h) * 43758.5453);
		}
	]]

	MainCode PixelShaderChronicle
	[[
		float4 main(VS_OUTPUT input) : PDX_COLOR
		{
			float t = max(Time, 0.0);
			float2 rawUV = input.vTexCoord;

			// Map visible 16:9 viewport (v in [0.125..0.875] of 1920x1440) 1:1 onto 512x288 (16:9) frame
			float v169 = (rawUV.y - 0.125) / 0.75;
			float inFrame = step(0.0, v169) * step(v169, 1.0);
			float2 vidUV = float2(rawUV.x, saturate(v169));

			// Clean hard-cut loop across all 192 frames (4.0s @ 48 FPS)
			float curFrame = safe_mod(t * PLAYBACK_FPS, CHAP_FRAMES);
			float luma = SampleInterpFrame(vidUV, curFrame);

			// Film pipeline radial vignette: vig = clip(1.0 - 0.24 * r2^1.15, 0.50, 1.0)
			float2 vn = vidUV * 2.0 - 1.0;
			float r2  = dot(vn, vn);
			float vig = clamp(1.0 - 0.24 * pow(max(r2, 0.0001), 1.15), 0.50, 1.0);
			float L   = saturate(luma * vig);

			// Luminance-weighted organic 60Hz film grain: w = 4 * L * (1 - L)
			float wGrain   = 4.0 * L * (1.0 - L);
			float grainAmp = (2.6 / 255.0) * (0.25 + 0.75 * wGrain) * 2.4;
			float tStep    = floor(t * 60.0);
			float2 gCell   = floor(rawUV * float2(1280.0, 960.0));
			float g0 = HashGrain(gCell, tStep) - 0.5;
			float g1 = HashGrain(gCell + float2(1.0, 0.0), tStep) - 0.5;
			float g2 = HashGrain(gCell + float2(0.0, 1.0), tStep) - 0.5;
			float rawGrain = (g0 * 0.5 + g1 * 0.25 + g2 * 0.25) * 2.0;
			float lumaGrained = saturate(L + rawGrain * grainAmp);

			// Warm monochrome archival WW1 newsreel palette
			float3 col = float3(
				lumaGrained * 1.04,
				lumaGrained * 0.98,
				lumaGrained * 0.87
			);

			// Soft cinema bars if displayed on a 4:3 monitor outside 16:9 area
			col *= lerp(0.06, 1.0, inFrame);

			return float4(saturate(col), 1.0) * Color;
		}
	]]
}

BlendState BlendState
{
	BlendEnable = yes
	SourceBlend = "src_alpha"
	DestBlend   = "inv_src_alpha"
}

Effect Up      { VertexShader = "VertexShader" PixelShader = "PixelShaderChronicle" }
Effect Down    { VertexShader = "VertexShader" PixelShader = "PixelShaderChronicle" }
Effect Disable { VertexShader = "VertexShader" PixelShader = "PixelShaderChronicle" }
Effect Over    { VertexShader = "VertexShader" PixelShader = "PixelShaderChronicle" }
