package shaders;

import flixel.FlxG;
import flixel.addons.display.FlxRuntimeShader;



/**
 * Capa de compatibilidad para shaders en tiempo de ejecución.
 *
 * Se aplica al CARGAR cada .frag/.vert (PlayState.initLuaShader y ShaderFunctions.setSpriteShader) y hace tres cosas:
 *  1. Limpia el código: quita BOM y finales de línea de Windows, que algunos drivers (sobre todo en Android) no toleran.
 *  2. Arregla lo que suele fallar en GLSL ES / OpenFL:
 *       - `texture(...)` no existe en GLSL 1.x  -> se cambia por `texture2D(...)`.
 *       - Sin `#pragma header` y sin `precision`  -> se agrega `precision mediump float;` (obligatorio en GLES).
 *  3. Convierte shaders estilo Shadertoy (los que traen `mainImage` y no `main`): agrega el `main`,
 *     los uniforms iTime / iResolution / iMouse y mapea iChannel0 a la textura del sprite o cámara.
 *
 * Los uniforms de los shaders convertidos se actualizan solos cada frame (ver track()).
 * Los shaders normales de Psych no se tocan más allá de los puntos 1 y 2.
 *
 * Rendimiento: el resultado de cada shader se guarda en caché (por nombre y código original),
 * así que volver a pedirlo, por ejemplo con setSpriteShader repetido, no repite el procesado.
 */
class ShaderCompat
{
	/** Máximo de shaders convertidos que se actualizan a la vez (si un script los crea sin parar, se descartan los más viejos). */
	static inline var MAX_TRACKED:Int = 64;

	/** Nombres de shaders que fueron convertidos desde Shadertoy. */
	static var shadertoy:Map<String, Bool> = new Map();

	// Caché: código original -> código procesado, y si fue una conversión Shadertoy.
	static var cacheRaw:Map<String, String> = new Map();
	static var cacheOut:Map<String, String> = new Map();
	static var cacheToy:Map<String, Bool> = new Map();

	static var tracked:Array<FlxRuntimeShader> = [];
	static var time:Float = 0;
	static var frame:Int = 0;
	static var hooked:Bool = false;

	// Arreglos compartidos para no crear basura en cada frame.
	static var resArr:Array<Float> = [0, 0, 1];
	static var mouseArr:Array<Float> = [0, 0, 0, 0];
	static var lastW:Float = -1;
	static var lastH:Float = -1;

	// ----------------------------------------------------------------------
	//  Preprocesado de código
	//  (las expresiones regulares se crean dentro de cada función: EReg guarda estado
	//   interno y así no se comparten entre hilos de carga)
	// ----------------------------------------------------------------------
	public static function fixFragment(name:String, src:String):String
	{
		if (src == null)
			return null;

		// Caché: mismo nombre y mismo código = mismo resultado.
		var cached:String = cacheOut.get(name);
		if (cached != null && cacheRaw.get(name) == src)
		{
			if (cacheToy.get(name) == true)
				shadertoy.set(name, true);
			return cached;
		}

		var out:String = clean(src);
		var toy:Bool = false;

		if (!~/void\s+main\s*\(/.match(out) && ~/void\s+mainImage\s*\(/.match(out))
		{
			out = convertShadertoy(out);
			toy = true;
			shadertoy.set(name, true);
			trace('[ShaderCompat] "$name": convertido desde Shadertoy (mainImage).');
		}
		else
			out = ensurePrecision(~/\btexture\s*\(/g.replace(out, 'texture2D('));

		cacheRaw.set(name, src);
		cacheOut.set(name, out);
		cacheToy.set(name, toy);
		return out;
	}

	public static function fixVertex(src:String):String
	{
		return src == null ? null : clean(src);
	}

	public static function isShadertoy(name:String):Bool
	{
		return shadertoy.exists(name);
	}

	static function clean(s:String):String
	{
		// BOM (como un caracter o como 3 bytes): ningún shader válido empieza con un caracter no ASCII.
		while (s.length > 0 && s.charCodeAt(0) > 127)
			s = s.substr(1);
		s = s.split('\r\n').join('\n').split('\r').join('\n');
		// El motor antepone su propio #version; uno repetido impide compilar.
		return ~/^[ \t]*#version[^\n]*/gm.replace(s, '');
	}

	static function ensurePrecision(src:String):String
	{
		if (src.indexOf('precision ') >= 0 || src.indexOf('#pragma header') >= 0)
			return src;

		var block:String = '#ifdef GL_ES\nprecision mediump float;\n#endif\n';
		// "#version" tiene que seguir siendo lo primero del archivo.
		var reVersion:EReg = ~/^[ \t]*#version[^\n]*\n?/m;
		if (reVersion.match(src))
		{
			var p = reVersion.matchedPos();
			var end:Int = p.pos + p.len;
			return src.substr(0, end) + block + src.substr(end);
		}
		return block + src;
	}

	static function isDeclared(src:String, name:String):Bool
	{
		return new EReg('\\buniform\\s+\\w+\\s+' + name + '\\b', '').match(src);
	}

	static function convertShadertoy(src:String):String
	{
		var body:String = src.split('#pragma header').join('');
		body = ~/^[ \t]*#version[^\n]*\n?/m.replace(body, '');
		body = ~/\btexture\s*\(\s*iChannel0\s*,/g.replace(body, 'flixel_texture2D(bitmap,');
		body = ~/\btexture2D\s*\(\s*iChannel0\s*,/g.replace(body, 'flixel_texture2D(bitmap,');
		body = ~/\btexture\s*\(/g.replace(body, 'texture2D(');

		var out:StringBuf = new StringBuf();
		out.add('#pragma header\n');
		if (!isDeclared(body, 'iTime'))
			out.add('uniform float iTime;\n');
		if (!isDeclared(body, 'iTimeDelta'))
			out.add('uniform float iTimeDelta;\n');
		if (!isDeclared(body, 'iFrame'))
			out.add('uniform int iFrame;\n');
		if (!isDeclared(body, 'iResolution'))
			out.add('uniform vec3 iResolution;\n');
		if (!isDeclared(body, 'iMouse'))
			out.add('uniform vec4 iMouse;\n');
		if (body.indexOf('#define iChannel0') < 0)
			out.add('#define iChannel0 bitmap\n');
		out.add(body);
		out.add('\nvoid main()\n{\n');
		out.add('\tvec4 shaderCompatColor = vec4(0.0, 0.0, 0.0, 1.0);\n');
		out.add('\tmainImage(shaderCompatColor, openfl_TextureCoordv * iResolution.xy);\n');
		out.add('\tgl_FragColor = shaderCompatColor;\n');
		out.add('}\n');
		return out.toString();
	}

	// ----------------------------------------------------------------------
	//  Uniforms automáticos (solo shaders convertidos)
	// ----------------------------------------------------------------------

	/** Registra un shader convertido para que reciba iTime / iResolution / iMouse cada frame. */
	public static function track(shader:Dynamic):Void
	{
		if (!Std.isOfType(shader, FlxRuntimeShader))
			return;

		if (!hooked)
		{
			hooked = true;
			FlxG.signals.preUpdate.add(onPreUpdate);
			FlxG.signals.preStateSwitch.add(reset);
		}

		var s:FlxRuntimeShader = cast shader;
		if (tracked.indexOf(s) >= 0)
			return;
		if (tracked.length >= MAX_TRACKED)
			tracked.shift();
		tracked.push(s);

		// Valores iniciales completos (el resto de frames solo manda lo que cambió).
		resArr[0] = FlxG.width;
		resArr[1] = FlxG.height;
		s.setFloat('iTime', time);
		s.setFloat('iTimeDelta', FlxG.elapsed);
		s.setInt('iFrame', frame);
		s.setFloatArray('iResolution', resArr);
		s.setFloatArray('iMouse', mouseArr);
	}

	static function onPreUpdate():Void
	{
		if (tracked.length == 0)
			return;

		// Con el menú de pausa abierto el tiempo se congela, como pasa con los scripts.
		var st = FlxG.state;
		if (st != null && st.subState != null && !st.persistentUpdate)
			return;

		time += FlxG.elapsed;
		frame++;

		var resChanged:Bool = (FlxG.width != lastW || FlxG.height != lastH);
		if (resChanged)
		{
			lastW = FlxG.width;
			lastH = FlxG.height;
			resArr[0] = lastW;
			resArr[1] = lastH;
		}

		var down:Bool = FlxG.mouse.pressed;
		var mx:Float = FlxG.mouse.x;
		var my:Float = FlxG.mouse.y;
		var cx:Float = down ? mx : 0;
		var cy:Float = down ? my : 0;
		var mouseChanged:Bool = (mx != mouseArr[0] || my != mouseArr[1] || cx != mouseArr[2] || cy != mouseArr[3]);
		if (mouseChanged)
		{
			mouseArr[0] = mx;
			mouseArr[1] = my;
			mouseArr[2] = cx;
			mouseArr[3] = cy;
		}

		for (s in tracked)
		{
			s.setFloat('iTime', time);
			s.setFloat('iTimeDelta', FlxG.elapsed);
			s.setInt('iFrame', frame);
			if (resChanged)
				s.setFloatArray('iResolution', resArr);
			if (mouseChanged)
				s.setFloatArray('iMouse', mouseArr);
		}
	}

	/** Se llama solo al cambiar de state: los shaders registrados mueren con él (la caché de código se conserva). */
	static function reset():Void
	{
		tracked = [];
		time = 0;
		frame = 0;
		shadertoy.clear();
	}
}
