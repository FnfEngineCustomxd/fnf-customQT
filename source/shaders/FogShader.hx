package shaders;

import flixel.system.FlxAssets.FlxShader;

class FogShader extends FlxShader
{
	@:glFragmentSource('
		#pragma header

		uniform float uTime;
		uniform float uIntensity;

		float hash(vec2 p)
		{
			return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
		}

		float noise(vec2 p)
		{
			vec2 i = floor(p);
			vec2 f = fract(p);
			f = f * f * (3.0 - 2.0 * f);
			return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
				mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
		}

		float fbm(vec2 p)
		{
			float v = 0.0;
			float a = 0.5;
			for (int i = 0; i < 4; i++)
			{
				v += a * noise(p);
				p *= 2.0;
				a *= 0.5;
			}
			return v;
		}

		void main()
		{
			vec2 uv = openfl_TextureCoordv;
			float n = fbm(uv * vec2(4.0, 3.0) + vec2(uTime * 0.15, uTime * 0.03));
			// más densa abajo
			float height = mix(0.35, 1.0, smoothstep(0.1, 1.0, uv.y));
			float a = clamp(n * height * uIntensity * 1.3, 0.0, 0.85);
			// alfa premultiplicado
			gl_FragColor = vec4(vec3(0.82, 0.84, 0.88) * a, a);
		}
	')

	public function new()
	{
		super();
		uTime.value = [0];
		uIntensity.value = [0.5];
	}

	public function update(elapsed:Float, intensity:Float)
	{
		uTime.value[0] += elapsed;
		uIntensity.value = [intensity];
	}
}
