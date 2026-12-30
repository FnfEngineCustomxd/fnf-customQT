package objects;

import backend.ClientPrefs;
import openfl.display.BitmapData;
import openfl.filters.BitmapFilter;
#if (!flash && sys)
import openfl.filters.ShaderFilter;
import shaders.ErrorHandlerShader.ErrorHandledRuntimeShader;
#end

/** Viñeta y shader de las alertas y sierras. Lo usan KBDodge y KBDodge2. */
class KBEffects
{
	#if (!flash && sys)
	static final FRAGMENT:String = '
		#pragma header
		uniform float amount;
		uniform float glitch;
		uniform float time;
		uniform vec3 tint;

		void main()
		{
			vec2 uv = openfl_TextureCoordv;
			float line = floor(uv.y * 24.0);
			float noise = fract(sin(line * 12.9898 + floor(time * 20.0) * 4.1414) * 43758.5453);
			uv.x += step(0.75, noise) * (noise - 0.875) * glitch * 0.12;

			vec2 d = uv - 0.5;
			vec2 off = d * amount * 0.035;
			vec4 base = flixel_texture2D(bitmap, uv);
			float r = flixel_texture2D(bitmap, uv + off).r;
			float b = flixel_texture2D(bitmap, uv - off).b;

			float edge = smoothstep(0.25, 0.72, length(d));
			vec3 color = mix(vec3(r, base.g, b), tint * base.a, edge * amount * 0.6);
			gl_FragColor = vec4(color, base.a);
		}';

	// V2: onda de choque desde el centro, líneas de escaneo y desaturado
	static final FRAGMENT_V2:String = '
		#pragma header
		uniform float amount;
		uniform float glitch;
		uniform float time;
		uniform float wave;
		uniform vec3 tint;

		void main()
		{
			vec2 uv = openfl_TextureCoordv;
			vec2 d = uv - 0.5;
			float dist = length(d);
			float ring = (1.0 - smoothstep(0.0, 0.09, abs(dist - wave * 0.85))) * (1.0 - wave);
			vec2 dir = d / max(dist, 0.001);

			uv -= dir * ring * 0.045;
			uv.x += sin(uv.y * 90.0 + time * 35.0) * glitch * 0.006;

			vec2 off = dir * ring * 0.018;
			vec4 base = flixel_texture2D(bitmap, uv);
			float r = flixel_texture2D(bitmap, uv + off).r;
			float b = flixel_texture2D(bitmap, uv - off).b;
			vec3 color = vec3(r, base.g, b);

			float gray = dot(color, vec3(0.299, 0.587, 0.114));
			color = mix(color, vec3(gray), amount * 0.55);
			color *= 1.0 - amount * 0.18 * step(0.5, fract(uv.y * 180.0));
			color += tint * ring * 0.8 * base.a;
			gl_FragColor = vec4(color, base.a);
		}';

	var shader:ErrorHandledRuntimeShader; // V1
	var shaderV2:ErrorHandledRuntimeShader;
	var filter:ShaderFilter;
	var filterV2:ShaderFilter;
	var wave:Float = 1;
	var active:Bool = false;
	var warm:Int = 3; // primeros frames con el filtro puesto para compilar el shader ya
	#end

	static inline var GENERATED:Int = 1;
	static inline var DEFAULT_COLOR:Int = 0xFFCC0000;

	var colors:Map<String, Int> = new Map();
	var game:PlayState;
	var amount:Float = 0;
	var glitch:Float = 0;
	var time:Float = 0;

	public function new(game:PlayState)
	{
		this.game = game;
		#if (!flash && sys)
		if (ClientPrefs.data.shaders && ClientPrefs.data.flashing)
		{
			if (ClientPrefs.data.kbShaderV1)
			{
				shader = new ErrorHandledRuntimeShader('kbEffects', FRAGMENT, null);
				filter = new ShaderFilter(shader);
			}
			if (ClientPrefs.data.kbShaderV2)
			{
				shaderV2 = new ErrorHandledRuntimeShader('kbEffectsV2', FRAGMENT_V2, null);
				filterV2 = new ShaderFilter(shaderV2);
			}
			setTint([0.8, 0, 0]);
		}
		#end
	}

	/** Viñeta roja: usa tu imagen si existe y, si no, la dibuja. */
	public static function makeVignette(camera:FlxCamera):FlxSprite
	{
		var sprite = new FlxSprite();
		var graphic = Paths.image('hazard/inhuman-port/alert-vignette');
		if (graphic != null)
			sprite.loadGraphic(graphic);
		else
		{
			var w:Int = 160;
			var h:Int = 90;
			var bitmap = new BitmapData(w, h, true, 0);
			for (x in 0...w)
				for (y in 0...h)
				{
					var dx:Float = (x / (w - 1)) * 2 - 1;
					var dy:Float = (y / (h - 1)) * 2 - 1;
					var edge:Float = FlxMath.bound((Math.sqrt(dx * dx + dy * dy) - 0.55) / 0.75, 0, 1);
					bitmap.setPixel32(x, y, (Std.int(edge * 255) << 24) | 0xFFFFFF);
				}
			sprite.loadGraphic(bitmap, false, 0, 0, true);
			sprite.ID = GENERATED;
			sprite.color = DEFAULT_COLOR;
		}
		sprite.setGraphicSize(FlxG.width, FlxG.height);
		sprite.updateHitbox();
		sprite.antialiasing = true;
		sprite.cameras = [camera];
		sprite.visible = ClientPrefs.data.kbVignette;
		sprite.alpha = 0;
		return sprite;
	}

	/** Pinta la viñeta generada y el borde del shader con el color de esa alerta. */
	public function matchColor(vignette:FlxSprite, alert:FlxSprite):Void
	{
		// Apagado: no se lee ningún píxel y todo queda en rojo
		if (!ClientPrefs.data.kbVignetteColor)
			return;
		var color:Int = colorOf(alert);
		// Tu propia imagen de viñeta conserva sus colores
		if (vignette != null && vignette.ID == GENERATED)
			vignette.color = color;
		#if (!flash && sys)
		setTint([((color >> 16) & 0xFF) / 255, ((color >> 8) & 0xFF) / 255, (color & 0xFF) / 255]);
		#end
	}

	/**
	 * Calcula al cargar el color de cada alerta. Con el cacheo en GPU hay que
	 * releer el PNG, y hacerlo en plena canción daba un tirón.
	 */
	public function warmUp(alerts:Array<FlxSprite>):Void
	{
		if (!ClientPrefs.data.kbVignetteColor)
			return;
		for (alert in alerts)
		{
			if (alert == null || alert.graphic == null)
				continue;
			var bitmap:BitmapData = alert.graphic.bitmap;
			if (bitmap == null || !bitmap.readable)
				bitmap = mikolka.funkin.custom.NativeFileSystem.getBitmap(alert.graphic.key);
			if (bitmap == null)
				continue;
			for (name in alert.animation.getNameList())
			{
				alert.animation.play(name, true);
				colorOf(alert, bitmap);
			}
		}
	}

	/** Color vivo más repetido en el frame actual de la alerta. */
	function colorOf(alert:FlxSprite, ?source:BitmapData):Int
	{
		if (alert == null || alert.frame == null || alert.graphic == null)
			return DEFAULT_COLOR;
		var rect = alert.frame.frame;
		var key:String = alert.graphic.key + ':' + rect.x + ':' + rect.y;
		if (colors.exists(key))
			return colors.get(key);

		var bitmap:BitmapData = source != null ? source : alert.graphic.bitmap;
		// Con el cacheo en GPU los píxeles ya no se pueden leer: se vuelve a abrir el archivo
		if (bitmap == null || !bitmap.readable)
			bitmap = mikolka.funkin.custom.NativeFileSystem.getBitmap(alert.graphic.key);

		var result:Int = DEFAULT_COLOR;
		if (bitmap != null && bitmap.readable)
		{
			// 12 grupos de tono, para que no se mezclen colores distintos
			var count:Array<Int> = [for (i in 0...12) 0];
			var red:Array<Float> = [for (i in 0...12) 0.0];
			var green:Array<Float> = [for (i in 0...12) 0.0];
			var blue:Array<Float> = [for (i in 0...12) 0.0];
			var step:Int = Std.int(Math.max(1, Math.min(rect.width, rect.height) / 64));
			var x:Int = Std.int(rect.x);
			while (x < rect.x + rect.width && x < bitmap.width)
			{
				var y:Int = Std.int(rect.y);
				while (y < rect.y + rect.height && y < bitmap.height)
				{
					var pixel:flixel.util.FlxColor = bitmap.getPixel32(x, y);
					// Ignora transparencias, contornos negros y blancos
					if (pixel.alpha > 128 && pixel.saturation > 0.45 && pixel.brightness > 0.35)
					{
						var group:Int = Std.int(pixel.hue / 30) % 12;
						count[group]++;
						red[group] += pixel.red;
						green[group] += pixel.green;
						blue[group] += pixel.blue;
					}
					y += step;
				}
				x += step;
			}
			var best:Int = 0;
			for (i in 1...12)
				if (count[i] > count[best])
					best = i;
			if (count[best] > 0)
				result = 0xFF000000 | (Std.int(red[best] / count[best]) << 16)
					| (Std.int(green[best] / count[best]) << 8) | Std.int(blue[best] / count[best]);
		}
		colors.set(key, result);
		return result;
	}

	public function pulse(strength:Float, distortion:Float = 0):Void
	{
		amount = Math.max(amount, strength);
		glitch = Math.max(glitch, distortion);
		#if (!flash && sys)
		wave = 0;
		#end
	}

	public function update(elapsed:Float):Void
	{
		#if (!flash && sys)
		if (shader == null && shaderV2 == null)
			return;
		// PERF: sin efecto activo ni residual no hay nada que actualizar
		if (!active && amount <= 0 && glitch <= 0 && warm <= 0)
			return;
		time = (time + elapsed) % 60;
		amount = Math.max(0, amount - 1.6 * elapsed);
		glitch = Math.max(0, glitch - 2.5 * elapsed);
		wave = Math.min(1, wave + 2.2 * elapsed);

		// El filtro solo existe mientras hay efecto, para no gastar GPU
		var wanted:Bool = amount > 0 || glitch > 0 || warm > 0;
		if (warm > 0)
			warm--;
		if (wanted)
		{
			// PERF: sin alojar el array [shader, shaderV2] en cada frame
			if (shader != null)
			{
				shader.setFloat('amount', amount);
				shader.setFloat('glitch', glitch);
				shader.setFloat('time', time);
			}
			if (shaderV2 != null)
			{
				shaderV2.setFloat('amount', amount);
				shaderV2.setFloat('glitch', glitch);
				shaderV2.setFloat('time', time);
				shaderV2.setFloat('wave', wave);
			}
		}
		if (wanted != active)
			toggle(wanted);
		#end
	}

	#if (!flash && sys)
	function setTint(rgb:Array<Float>):Void
	{
		for (s in [shader, shaderV2])
			if (s != null)
				s.setFloatArray('tint', rgb);
	}

	function toggle(on:Bool):Void
	{
		active = on;
		var list:Array<BitmapFilter> = game.camGame.filters != null ? game.camGame.filters.copy() : [];
		for (f in [filter, filterV2])
			if (f != null)
			{
				list.remove(f);
				if (on)
					list.push(f);
			}
		game.camGame.filters = list;
	}
	#end

	public function destroy():Void
	{
		#if (!flash && sys)
		if (active && game.camGame != null)
			toggle(false);
		#end
	}
}
