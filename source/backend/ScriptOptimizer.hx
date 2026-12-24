package backend;

import mikolka.funkin.custom.NativeFileSystem;
import shaders.ShaderCompat;
#if (!flash && sys)
import shaders.ErrorHandlerShader.ErrorHandledRuntimeShader;
#end

/**
 * Opción "Script & Shader Helper": avisa de scripts lentos y precompila
 * los shaders de la canción. No modifica ningún script ni shader.
 */
class ScriptOptimizer
{
	static inline var WINDOW:Float = 2; // segundos por medición
	static inline var SLOW_MS:Float = 3; // media por frame a partir de la que avisa

	static var spent:Map<String, Float> = new Map();
	static var warned:Map<String, Bool> = new Map();
	static var windowStart:Float = 0;
	static var frames:Int = 0;

	public static function reset():Void
	{
		spent = new Map();
		warned = new Map();
		windowStart = haxe.Timer.stamp();
		frames = 0;
	}

	/** Devuelve 0 si está apagado, para que add() no haga nada. */
	public static inline function start():Float
		return ClientPrefs.data.scriptHelper ? haxe.Timer.stamp() : 0;

	public static function add(script:String, started:Float):Void
	{
		if (started == 0)
			return;
		var total:Float = haxe.Timer.stamp() - started;
		spent.set(script, (spent.exists(script) ? spent.get(script) : 0) + total);
	}

	/** Llamar una vez por frame. */
	public static function update(game:states.PlayState):Void
	{
		if (!ClientPrefs.data.scriptHelper)
			return;
		frames++;
		var now:Float = haxe.Timer.stamp();
		if (now - windowStart < WINDOW)
			return;
		// Una ventana mucho más larga viene de una pausa: se descarta
		if (now - windowStart < WINDOW * 2)
			for (script => time in spent)
			{
				var ms:Float = time * 1000 / frames;
				if (ms >= SLOW_MS && !warned.exists(script))
				{
					warned.set(script, true);
					game.addTextToDebug('Slow script: $script (${Math.round(ms * 10) / 10} ms per frame)', flixel.util.FlxColor.YELLOW);
				}
			}
		spent.clear();
		windowStart = now;
		frames = 0;
	}

	/** Compila ya los shaders que los scripts de la canción nombran, para evitar tirones. */
	public static function precacheShaders(game:states.PlayState, scripts:Array<String>):Void
	{
		#if (!flash && sys)
		if (!ClientPrefs.data.scriptHelper || !ClientPrefs.data.shaders)
			return;

		var code:String = '';
		for (path in scripts)
			if (path != null && NativeFileSystem.exists(path))
				code += NativeFileSystem.getContent(path) + '\n';

		var done:Map<String, Bool> = new Map();
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/'))
			for (file in NativeFileSystem.readDirectory(folder))
			{
				if (!StringTools.endsWith(file, '.frag'))
					continue;
				var name:String = file.substr(0, file.length - 5);
				if (done.exists(name) || (code.indexOf('"$name"') < 0 && code.indexOf("'" + name + "'") < 0))
					continue;
				done.set(name, true);
				if (!game.runtimeShaders.exists(name) && !game.initLuaShader(name))
					continue;

				var source:Array<String> = game.runtimeShaders.get(name);
				// La GPU compila al dibujar: un sprite diminuto y casi invisible durante medio segundo
				var sprite = new flixel.FlxSprite().makeGraphic(2, 2);
				sprite.shader = new ErrorHandledRuntimeShader(name, ShaderCompat.fixFragment(name, source[0]), ShaderCompat.fixVertex(source[1]));
				sprite.alpha = 0.01;
				sprite.cameras = [game.camOther];
				game.add(sprite);
				new flixel.util.FlxTimer().start(0.5, function(_)
				{
					game.remove(sprite, true);
					sprite.destroy();
				});
			}
		#end
	}
}
