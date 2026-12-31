package objects;

import openfl.utils.AssetType;

/**
 * Sonidos de KB Dodge: cada uno se carga una vez y tiene su propio FlxSound,
 * así ningún otro efecto le quita el canal.
 */
class KBSounds
{
	/** Categorías: al reproducir una, se corta la anterior de la misma categoría. */
	public static inline var CAT_ALERT:String = 'alert';
	public static inline var CAT_ATTACK:String = 'attack';

	var sounds:Map<String, FlxSound> = [];
	var active:Map<String, FlxSound> = new Map();

	public function new() {}

	public static function exists(path:String):Bool
		return Paths.fileExists('sounds/$path.${Paths.SOUND_EXT}', AssetType.SOUND);

	/** PlaybackRate -> pitch seguro (evita 0, negativos o valores absurdos). */
	public static function pitchFromRate(rate:Float):Float
	{
		if (Math.isNaN(rate) || rate <= 0)
			return 1;
		return Math.max(0.5, Math.min(3.0, rate));
	}

	public function preload(paths:Array<String>):Void
		for (path in paths)
			get(path);

	function get(path:String):FlxSound
	{
		var snd:FlxSound = sounds.get(path);
		// También se recarga si flixel destruyó el sonido detrás nuestro
		// (FlxG.sound.destroy() al cambiar de estado: Pausa > Opciones > volver, etc.)
		if (snd == null || !snd.exists)
		{
			var asset = Paths.sound(path);
			if (asset == null)
				return null;
			snd = FlxG.sound.load(asset); // sin autoDestroy: no se recicla
			// persist: flixel destruye los sonidos NO persistentes en cada cambio
			// de estado, y luego los recicla para OTROS sonidos del juego (menús,
			// countdown...). Así nuestro sonido nunca es reutilizado por nadie más.
			snd.persist = true;
			sounds.set(path, snd);
		}
		return snd;
	}

	/**
	 * Reproduce el sonido con el pitch indicado.
	 * Reutiliza el mismo FlxSound por ruta y lo reinicia desde 0: no se
	 * duplica ni deja cola. Si hay categoría, corta el sonido anterior de
	 * esa categoría (alertas o sierras) antes de empezar.
	 */
	public function play(path:String, volume:Float = 1, rate:Float = 1, category:String = ''):Void
	{
		var snd:FlxSound = get(path);
		if (snd == null)
		{
			trace('KB: falta el sonido $path');
			return;
		}

		if (category != '')
		{
			var prev:FlxSound = active.get(category);
			if (prev != null && prev != snd)
				prev.stop();
			active.set(category, snd);
		}

		// Parar antes de tocar el pitch: cambiar el pitch de un canal vivo y
		// reiniciar justo después puede dejar el canal viejo sonando distinto.
		snd.stop();
		snd.volume = volume;
		#if FLX_PITCH
		snd.pitch = pitchFromRate(rate);
		#end
		snd.play(true);
	}

	public function destroy():Void
	{
		for (snd in sounds)
		{
			snd.stop();
			FlxG.sound.list.remove(snd, true);
			snd.destroy();
		}
		sounds.clear();
		active.clear();
	}
}
