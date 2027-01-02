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
			MipMapLodBias = -0.8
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
			Out.vPosition = mul(WorldViewProjectionMatrix, float4(v.vPosition.xyz, 1));
			Out.vTexCoord = v.vTexCoord + Offset;
			return Out;
		}
	]]
}

PixelShader =
{
	Code
	[[
		// Normalize frame UV safely regardless of whether the engine shifts Offset to frame 0 or frame 1 (e.g. on LMB hold)
		float2 GetLocalFrameUV(float2 tc)
		{
			float lx = (tc.x >= 0.5) ? ((tc.x - 0.5) * 2.0) : (tc.x * 2.0);
			return float2(saturate(lx), saturate(tc.y));
		}
	]]

	MainCode PixelShaderUp
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float2 uv = GetLocalFrameUV(v.vTexCoord);
			float4 idleCol = tex2D(MapTexture, float2(uv.x * 0.5, uv.y));

			// Smooth retract when leaving hover (if engine resets AnimationTime on Over -> Up)
			float hasAnim = step(0.001, AnimationTime);
			float t = saturate((Time - AnimationTime) * 4.8);
			float invT = 1.0 - t;
			float ease = invT * invT * invT * hasAnim;

			if (ease <= 0.001)
			{
				idleCol *= Color;
				return idleCol;
			}

			float4 hoverCol = tex2D(MapTexture, float2(0.5 + uv.x * 0.5, uv.y));

			float2 fromCenter = uv - float2(0.5, 0.5);
			float2 popUV = uv + fromCenter * (1.0 - ease) * 0.38;
			float inBounds = step(0.0, popUV.x) * step(popUV.x, 1.0) * step(0.0, popUV.y) * step(popUV.y, 1.0);
			float2 popSampleUV = float2(0.5 + clamp(popUV.x, 0.002, 0.998) * 0.5, saturate(popUV.y));
			float4 popCol = tex2D(MapTexture, popSampleUV);
			popCol.a *= inBounds * ease;

			float plaqueA = idleCol.a;
			float3 plaqueRgb = lerp(idleCol.rgb, hoverCol.rgb, ease);

			float3 premulRgb = plaqueRgb * plaqueA + popCol.rgb * popCol.a * (1.0 - plaqueA);
			float premulA = plaqueA + popCol.a * (1.0 - plaqueA);

			float4 OutColor;
			OutColor.rgb = (premulA > 0.0001) ? (premulRgb / max(premulA, 0.0001)) : float3(0.0, 0.0, 0.0);
			OutColor.a = max(plaqueA, popCol.a);

			OutColor *= Color;
			return OutColor;
		}
	]]

	MainCode PixelShaderOver
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float2 uv = GetLocalFrameUV(v.vTexCoord);

			float t = saturate((Time - AnimationTime) * 4.2);
			float invT = 1.0 - t;
			float ease = 1.0 - invT * invT * invT;

			// Base plate (frame 0: idle) and hovered plate (frame 1: hover)
			float4 idleCol = tex2D(MapTexture, float2(uv.x * 0.5, uv.y));
			float4 hoverCol = tex2D(MapTexture, float2(0.5 + uv.x * 0.5, uv.y));

			// Pop-out slide animation for props behind/around the plaque
			float2 fromCenter = uv - float2(0.5, 0.5);
			float2 popUV = uv + fromCenter * (1.0 - ease) * 0.38;
			float inBounds = step(0.0, popUV.x) * step(popUV.x, 1.0) * step(0.0, popUV.y) * step(popUV.y, 1.0);
			float2 popSampleUV = float2(0.5 + clamp(popUV.x, 0.002, 0.998) * 0.5, saturate(popUV.y));
			float4 popCol = tex2D(MapTexture, popSampleUV);
			popCol.a *= inBounds * ease;

			// Plaque exists strictly within frame 0 alpha; do not leak unshifted hoverCol.a outside the plaque
			float plaqueA = idleCol.a;
			float plateMask = smoothstep(0.18, 0.78, plaqueA);
			float3 plaqueRgb = lerp(idleCol.rgb, hoverCol.rgb, ease);

			// Warm sweeping brass highlight across plaque on hover
			float sheenPos = uv.x * 1.25 + uv.y * 0.25 - t * 1.65 + 0.18;
			float sheen = exp(-sheenPos * sheenPos * 20.0) * 0.20 * (1.0 - t * 0.45) * plateMask;
			plaqueRgb += float3(1.0, 0.88, 0.62) * sheen;

			// Composite plaque over sliding pop-out props without black bleed on empty/AA regions
			float3 premulRgb = plaqueRgb * plaqueA + popCol.rgb * popCol.a * (1.0 - plaqueA);
			float premulA = plaqueA + popCol.a * (1.0 - plaqueA);

			float4 OutColor;
			OutColor.rgb = (premulA > 0.0001) ? (premulRgb / max(premulA, 0.0001)) : float3(0.0, 0.0, 0.0);
			OutColor.a = max(plaqueA, popCol.a);

			OutColor *= Color;
			return OutColor;
		}
	]]

	MainCode PixelShaderDown
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float2 uv = GetLocalFrameUV(v.vTexCoord);
			float4 OutColor = tex2D(MapTexture, float2(0.5 + uv.x * 0.5, uv.y));
			OutColor.rgb *= 0.82;
			OutColor *= Color;
			return OutColor;
		}
	]]

	MainCode PixelShaderDisable
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float2 uv = GetLocalFrameUV(v.vTexCoord);
			float4 OutColor = tex2D(MapTexture, float2(uv.x * 0.5, uv.y));
			float Grey = dot(OutColor.rgb, float3(0.212671, 0.715160, 0.072169));
			OutColor.rgb = float3(Grey, Grey, Grey) * 0.75;
			OutColor *= Color;
			return OutColor;
		}
	]]
}

BlendState BlendState
{
	BlendEnable = yes
	SourceBlend = "src_alpha"
	DestBlend = "inv_src_alpha"
}

Effect Up
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShaderUp"
}

Effect Down
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShaderDown"
}

Effect Disable
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShaderDisable"
}

Effect Over
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShaderOver"
}
