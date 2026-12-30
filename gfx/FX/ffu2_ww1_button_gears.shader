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
		// Procedural animated brass gear mask (smooth SDF-like gear silhouette)
		float GearShape(float2 p, float outerR, float innerR, float teeth, float angle)
		{
			float r = length(p);
			float a = atan2(p.y, p.x) + angle;
			float tooth = smoothstep(-0.2, 0.25, cos(a * teeth)) * (outerR * 0.20);
			float outer = 1.0 - smoothstep(outerR + tooth - 0.008, outerR + tooth + 0.008, r);
			float hole = smoothstep(innerR - 0.008, innerR + 0.008, r);
			// Spokes inside ring
			float spokeRing = smoothstep(innerR * 1.45, innerR * 1.55, r) * (1.0 - smoothstep(outerR * 0.72, outerR * 0.78, r));
			float spokes = smoothstep(0.35, 0.55, abs(sin(a * 3.0)));
			float cutout = spokeRing * spokes * 0.65;
			return saturate(outer * hole * (1.0 - cutout));
		}
	]]

	MainCode PixelShaderUp
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float4 OutColor = tex2D(MapTexture, v.vTexCoord);
			OutColor *= Color;
			return OutColor;
		}
	]]

	MainCode PixelShaderOver
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float2 uv = float2(v.vTexCoord.x * 2.0, v.vTexCoord.y);

			float t = saturate((Time - AnimationTime) * 3.8);
			float invT = 1.0 - t;
			float ease = 1.0 - invT * invT * invT;

			float4 idleCol = tex2D(MapTexture, float2(uv.x * 0.5, uv.y));
			float4 hoverCol = tex2D(MapTexture, float2(0.5 + uv.x * 0.5, uv.y));

			// Aspect-corrected coordinates (240 x 62 -> aspect ~ 3.871)
			float2 asp = float2(3.871, 1.0);
			float2 p = (uv - float2(0.5, 0.5)) * asp;

			// Animated rotating gears sliding out from behind the left/right/top edges!
			float slide = (1.0 - ease) * 0.36;
			float spin = Time * 1.25;

			float gLeft  = GearShape(p - float2(-1.62 + slide,  0.04), 0.30, 0.08, 10.0,  spin);
			float gRight = GearShape(p - float2( 1.62 - slide, -0.02), 0.30, 0.08, 10.0, -spin);
			float gTopL  = GearShape(p - float2(-0.95, -0.34 + slide * 0.6), 0.22, 0.06, 8.0, -spin * 1.3);
			float gTopR  = GearShape(p - float2( 0.95, -0.34 + slide * 0.6), 0.22, 0.06, 8.0,  spin * 1.3);

			float outerGears = saturate(gLeft + gRight + gTopL + gTopR);
			float3 brassDark = float3(0.45, 0.34, 0.16);
			float3 brassLight = float3(0.86, 0.72, 0.40);
			float grad = saturate(1.0 - uv.y * 1.15);
			float3 outerGearRgb = lerp(brassDark, brassLight, grad);

			// Subtle spinning gears inside the button background too
			float gIn1 = GearShape(p - float2(-0.75, 0.02), 0.24, 0.06, 9.0,  spin * 0.8);
			float gIn2 = GearShape(p - float2( 0.72, -0.04), 0.26, 0.07, 10.0, -spin * 0.7);
			float gIn3 = GearShape(p - float2( 0.02, 0.18), 0.20, 0.05, 8.0,  spin * 1.1);
			float innerGears = saturate(gIn1 + gIn2 + gIn3);

			float plateMask = smoothstep(0.15, 0.75, idleCol.a);
			float4 plaqueCol = lerp(idleCol, hoverCol, ease);
			plaqueCol.rgb = lerp(plaqueCol.rgb, plaqueCol.rgb + float3(0.28, 0.22, 0.10), innerGears * ease * 0.65 * plateMask);

			// Composite plaque over rotating outer gears
			float4 popCol = float4(outerGearRgb, outerGears * ease);
			float4 OutColor;
			OutColor.rgb = lerp(popCol.rgb, plaqueCol.rgb, plateMask);
			OutColor.a = max(popCol.a, plaqueCol.a);

			OutColor *= Color;
			return OutColor;
		}
	]]

	MainCode PixelShaderDown
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float2 uv = float2(v.vTexCoord.x * 2.0, v.vTexCoord.y);
			float4 OutColor = tex2D(MapTexture, float2(0.5 + uv.x * 0.5, uv.y));
			OutColor.rgb *= 0.84;
			OutColor *= Color;
			return OutColor;
		}
	]]

	MainCode PixelShaderDisable
	[[
		float4 main(VS_OUTPUT v) : PDX_COLOR
		{
			float4 OutColor = tex2D(MapTexture, v.vTexCoord);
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
