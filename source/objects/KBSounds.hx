package objects;

import openfl.utils.AssetType;

/**
 * Sonidos de KB Dodge: cada uno se carga una vez y tiene su propio FlxSound,
 * así ningún otro efecto le quita el canal.
 */
class KBSounds
{
	var sounds:Map<String, FlxSound> = [];

	public function new() {}

	public static function exists(path:String):Bool
		return Paths.fileExists('sounds/$path.${Paths.SOUND_EXT}', AssetType.SOUND);

	public function preload(paths:Array<String>):Void
		for (path in paths)
			get(path);

	function get(path:String):FlxSound
	{
		var snd:FlxSound = sounds.get(path);
		if (snd == null)
		{
			var asset = Paths.sound(path);
			if (asset == null)
				return null;
			snd = FlxG.sound.load(asset); // sin autoDestroy: no se recicla
			sounds.set(path, snd);
		}
		return snd;
	}

	public function play(path:String, volume:Float = 1):Void
	{
		var snd:FlxSound = get(path);
		if (snd == null)
		{
			trace('KB: falta el sonido $path');
			return;
		}
		snd.volume = volume;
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
	}
}
