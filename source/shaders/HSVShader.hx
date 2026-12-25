package shaders;

import flixel.system.debug.watch.Tracker.TrackerProfile;
import flixel.addons.display.FlxRuntimeShader;
import openfl.utils.Assets;

class HSVShader extends FlxRuntimeShader
{
  // Respaldo si hsv.frag no está en los assets (con 1, 1, 1 no cambia nada)
  static inline var FALLBACK:String = "
#pragma header

uniform float _hue;
uniform float _sat;
uniform float _val;

vec3 rgb2hsv(vec3 c)
{
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 0.0001)), d / (q.x + 0.0001), q.x);
}

vec3 hsv2rgb(vec3 c)
{
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void main()
{
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	vec3 hsv = rgb2hsv(color.rgb);
	hsv.x = fract(hsv.x + _hue - 1.0);
	hsv.y = clamp(hsv.y * _sat, 0.0, 1.0);
	hsv.z = hsv.z * _val;
	gl_FragColor = vec4(hsv2rgb(hsv), color.a);
}
";

  public var hue(default, set):Float;
  public var saturation(default, set):Float;
  public var value(default, set):Float;

  public function new()
  {
    super(ShaderSource.get('hsv', FALLBACK));
    FlxG.debugger.addTrackerProfile(new TrackerProfile(HSVShader, ['hue', 'saturation', 'value']));
    hue = 1;
    saturation = 1;
    value = 1;
  }

  function set_hue(value:Float):Float
  {
    this.setFloat('_hue', value);
    this.hue = value;

    return this.hue;
  }

  function set_saturation(value:Float):Float
  {
    this.setFloat('_sat', value);
    this.saturation = value;

    return this.saturation;
  }

  function set_value(value:Float):Float
  {
    this.setFloat('_val', value);
    this.value = value;

    return this.value;
  }
}
