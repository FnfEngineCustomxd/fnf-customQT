package shaders;

#if (!flash && sys && HSCRIPT_ALLOWED)
import crowplexus.iris.Iris;
import crowplexus.iris.IrisConfig;
import shaders.ErrorHandlerShader.ErrorHandledRuntimeShader;

/**
 * Carga shaders .hxc usando HScript Iris. Acepta un script suelto o UNA clase estilo V-Slice.
 * No es un sistema de clases completo: no hay herencia, getters/setters ni interpolación de strings.
 */
class HxcShader
{
	static var active:Array<{script:Iris, shader:ErrorHandledRuntimeShader}> = [];
	static var hooked:Bool = false;
	static var counter:Int = 0;

	public static function load(name:String, path:String, frag:String, vert:String):ErrorHandledRuntimeShader
	{
		var shader:ErrorHandledRuntimeShader = null;
		var script:Iris = null;

		function make(f:String, v:String)
		{
			if (shader != null)
				return;
			shader = new ErrorHandledRuntimeShader(name, ShaderCompat.fixFragment(name, f), ShaderCompat.fixVertex(v));
			if (ShaderCompat.isShadertoy(name))
				ShaderCompat.track(shader);
			script.set('shader', shader);
		}
		function get():ErrorHandledRuntimeShader
		{
			make(frag, vert);
			return shader;
		}

		try
		{
			var code:String = NativeFileSystem.getContent(path);
			if (ClientPrefs.data.safeScripts && backend.ScriptGuard.needsCleaning(code))
				code = backend.ScriptGuard.clean(code, false);

			script = new Iris(convert(code), new IrisConfig('$path#${counter++}', false, false));
			script.set('Math', Math);
			script.set('Std', Std);
			script.set('FlxG', flixel.FlxG);
			script.set('Assets', {getText: function(text:String) return text});
			script.set('Paths', {
				frag: function(key:String) return frag,
				vert: function(key:String) return vert
			});
			// super(...) al estilo V-Slice: se detecta cuál argumento es código GLSL
			script.set('superShader', Reflect.makeVarArgs(function(args:Array<Dynamic>)
			{
				var f:String = frag;
				var v:String = vert;
				for (arg in args)
				{
					if (!Std.isOfType(arg, String))
						continue;
					var text:String = arg;
					if (text.indexOf('gl_Position') >= 0)
						v = text;
					else if (text.indexOf('void main') >= 0)
						f = text;
				}
				make(f, v);
			}));
			script.set('setFloat', function(n:String, x:Float) get().setFloat(n, x));
			script.set('setFloatArray', function(n:String, x:Array<Float>) get().setFloatArray(n, x));
			script.set('setInt', function(n:String, x:Int) get().setInt(n, x));
			script.set('setBool', function(n:String, x:Bool) get().setBool(n, x));
			script.set('setBitmapData', function(n:String, x:openfl.display.BitmapData) get().setSampler2D(n, x));
			script.execute();

			if (script.exists('create'))
				script.call('create', []);

			var f:Dynamic = frag;
			var v:Dynamic = vert;
			// "var fragment = '...'" en el nivel superior se expone con estas funciones opcionales
			if (script.exists('getFragment'))
				f = script.call('getFragment', []).returnValue;
			if (script.exists('getVertex'))
				v = script.call('getVertex', []).returnValue;
			make(f, v);

			if (script.exists('onCreate'))
				script.call('onCreate', [shader]);

			if (script.exists('update'))
				track(script, shader);
			else
				script.destroy();
		}
		catch (e:Dynamic)
		{
			Iris.error('Shader $name (.hxc): $e', cast {fileName: path, showLine: false});
			if (script != null)
				script.destroy();
			if (shader == null)
				shader = new ErrorHandledRuntimeShader(name);
		}
		return shader;
	}

	/** Convierte la sintaxis de clase a un script que Iris entiende. */
	static function convert(code:String):String
	{
		code = ~/^[ \t]*(package|import|using)\b[^\n;]*;/gm.replace(code, '');
		code = ~/^[ \t]*@:?\w+(\([^\n)]*\))?/gm.replace(code, '');

		var header:EReg = ~/\bclass\s+\w+[^{]*\{/;
		if (header.match(code))
		{
			var body:String = header.matchedRight();
			code = header.matchedLeft() + body.substr(0, body.lastIndexOf('}'));
		}

		code = ~/\b((public|private|override|static|inline|dynamic)\s+)+(?=(var|function|final)\b)/g.replace(code, '');
		code = ~/\bfinal\s+(?=\w+\s*[:=;])/g.replace(code, 'var ');
		code = ~/\bfunction\s+new\b/g.replace(code, 'function create');
		code = ~/\bsuper\s*\.\s*update\s*\([^;]*\)\s*;/g.replace(code, '');
		code = ~/\bsuper\s*\(/g.replace(code, 'superShader(');
		return ~/\bthis\./g.replace(code, '');
	}

	static function track(script:Iris, shader:ErrorHandledRuntimeShader):Void
	{
		if (!hooked)
		{
			hooked = true;
			flixel.FlxG.signals.preUpdate.add(onUpdate);
			flixel.FlxG.signals.preStateSwitch.add(clear);
		}
		active.push({script: script, shader: shader});
	}

	static function onUpdate():Void
	{
		var state = flixel.FlxG.state;
		if (state != null && state.subState != null && !state.persistentUpdate)
			return;

		for (item in active.copy())
		{
			try
				item.script.call('update', [flixel.FlxG.elapsed])
			catch (e:Dynamic)
			{
				// Se quita para no repetir el mismo error en cada frame
				trace('[HxcShader] update: $e');
				active.remove(item);
				item.script.destroy();
			}
		}
	}

	static function clear():Void
	{
		for (item in active)
			item.script.destroy();
		active = [];
	}
}
#end
