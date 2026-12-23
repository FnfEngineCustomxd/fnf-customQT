package objects;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import haxe.io.Path;
import openfl.display.BitmapData;

/**
 * Skins personalizadas (PNG + XML Sparrow) para las alertas y sierras KB.
 * Se guardan en <carpeta del juego>/kbskins/{alerts,saws}/<nombre>.png|.xml
 */
class KBSkins
{
	public static inline var DEFAULT:String = 'Default';
	public static inline var ALERT:String = 'alerts';
	public static inline var SAW:String = 'saws';

	static final ALERT_KEYS:Array<Array<String>> = [
		['alert-single', 'single'], ['alert-double', 'double'], ['alert-triple', 'triple'],
		['alert-quad', 'quad'], ['alert-qn', 'quint'], ['alert-ds', 'sixt', 'sext', 'six']
	];

	static function root():String
	{
		#if sys
		return Path.addTrailingSlash(StorageUtil.getStorageDirectory()) + 'kbskins';
		#else
		return 'kbskins';
		#end
	}

	public static function folder(kind:String):String
		return root() + '/' + kind;

	public static function importFolder(kind:String):String
		return root() + '/import/' + kind;

	public static function createFolders():Void
	{
		#if sys
		try
		{
			for (dir in [root(), folder(ALERT), folder(SAW), root() + '/import', importFolder(ALERT), importFolder(SAW)])
				if (!FileSystem.exists(dir))
					FileSystem.createDirectory(dir);
		}
		catch (e:Dynamic)
			trace('KBSkins: $e');
		#end
	}

	/** Nombres (sin extensión) que tienen PNG y XML en la carpeta. */
	static function pairs(dir:String):Array<String>
	{
		var found:Array<String> = [];
		#if sys
		try
		{
			if (FileSystem.exists(dir))
				for (file in FileSystem.readDirectory(dir))
					if (Path.extension(file).toLowerCase() == 'png')
					{
						var name:String = Path.withoutExtension(file);
						if (FileSystem.exists('$dir/$name.xml'))
							found.push(name);
					}
		}
		catch (e:Dynamic)
			trace('KBSkins: $e');
		#end
		found.sort(Reflect.compare);
		return found;
	}

	public static function list(kind:String):Array<String>
		return pairs(folder(kind));

	public static function importCandidates(kind:String):Array<String>
		return pairs(importFolder(kind));

	public static function selected(kind:String):String
		return kind == ALERT ? ClientPrefs.data.kbAlertSkin : ClientPrefs.data.kbSawSkin;

	public static function select(kind:String, name:String):Void
	{
		if (kind == ALERT)
			ClientPrefs.data.kbAlertSkin = name;
		else
			ClientPrefs.data.kbSawSkin = name;
	}

	/** Deja solo letras, números, espacios, guiones y guiones bajos. */
	public static function cleanName(name:String):String
	{
		var clean:String = ~/[^A-Za-z0-9 _-]/g.replace(name, '');
		clean = ~/^ +| +$/g.replace(clean, '');
		return clean.length > 16 ? clean.substr(0, 16) : clean;
	}

	static function readXml(path:String):String
	{
		#if sys
		var text:String = File.getContent(path);
		var start:Int = text.indexOf('<'); // quita el BOM
		return start > 0 ? text.substr(start) : text;
		#else
		return '';
		#end
	}

	/** Copia la skin al juego. Devuelve null si todo fue bien, o el mensaje de error. */
	public static function importSkin(kind:String, pngPath:String, xmlPath:String, name:String):String
	{
		#if sys
		try
		{
			var bitmap:BitmapData = BitmapData.fromFile(pngPath);
			if (bitmap == null)
				return 'The PNG could not be read.';
			var tooBig:Bool = bitmap.width > 8192 || bitmap.height > 8192;
			bitmap.dispose();
			if (tooBig)
				return 'The PNG is bigger than 8192 px.';

			var xmlRoot:Xml = Xml.parse(readXml(xmlPath)).firstElement();
			if (xmlRoot == null || !xmlRoot.elementsNamed('SubTexture').hasNext())
				return 'The XML is not a Sparrow atlas (no SubTexture).';

			createFolders();
			File.saveBytes(folder(kind) + '/$name.png', File.getBytes(pngPath));
			File.saveBytes(folder(kind) + '/$name.xml', File.getBytes(xmlPath));
			return null;
		}
		catch (e:Dynamic)
			return 'Import failed: $e';
		#else
		return 'Not supported on this platform.';
		#end
	}

	public static function erase(kind:String, name:String):Void
	{
		#if sys
		for (ext in ['png', 'xml'])
		{
			var path:String = folder(kind) + '/$name.$ext';
			try
			{
				if (FileSystem.exists(path))
					FileSystem.deleteFile(path);
			}
			catch (e:Dynamic)
				trace('KBSkins: $e');
		}
		#end
		if (selected(kind) == name)
			select(kind, DEFAULT);
	}

	/** Frames de la skin elegida, o null si es la original (o está rota). */
	public static function load(kind:String):FlxAtlasFrames
	{
		#if sys
		var name:String = selected(kind);
		if (name == null || name == DEFAULT)
			return null;
		var base:String = folder(kind) + '/' + name;
		try
		{
			if (!FileSystem.exists('$base.png') || !FileSystem.exists('$base.xml'))
				return null;
			var bitmap:BitmapData = BitmapData.fromFile('$base.png');
			if (bitmap == null)
				return null;
			// Sin caché: así un reimport con el mismo nombre se ve al momento
			var graphic:FlxGraphic = FlxGraphic.fromBitmapData(bitmap, false, null, false);
			var frames:FlxAtlasFrames = FlxAtlasFrames.fromSparrow(graphic, readXml('$base.xml'));
			return (frames == null || frames.frames.length == 0) ? null : frames;
		}
		catch (e:Dynamic)
			trace('KBSkins: could not load $name: $e');
		#end
		return null;
	}

	static function matching(frames:FlxAtlasFrames, keys:Array<String>):Array<String>
	{
		for (key in keys)
		{
			var names:Array<String> = [];
			for (frame in frames.frames)
				if (frame.name != null && frame.name.toLowerCase().indexOf(key) != -1)
					names.push(frame.name);
			if (names.length > 0)
			{
				names.sort(Reflect.compare);
				return names;
			}
		}
		return [];
	}

	static function allNames(frames:FlxAtlasFrames):Array<String>
	{
		var names:Array<String> = [for (frame in frames.frames) frame.name];
		names.sort(Reflect.compare);
		return names;
	}

	/** true si el XML usa los mismos nombres que la hoja original (un recolor, por ejemplo). */
	public static function isOriginalLayout(frames:FlxAtlasFrames, kind:String):Bool
		return matching(frames, [kind == ALERT ? 'kb_attack_animation_alert' : 'kb_attack_animation_fire']).length > 0;

	/** animNames: un nombre de animación por nivel (1 a 6). */
	public static function addAlertAnims(spr:FlxSprite, frames:FlxAtlasFrames, animNames:Array<String>):Void
	{
		var fallback:Array<String> = matching(frames, ALERT_KEYS[0]);
		if (fallback.length == 0)
			fallback = allNames(frames);
		for (i in 0...6)
		{
			var names:Array<String> = matching(frames, ALERT_KEYS[i]);
			spr.animation.addByNames(animNames[i], names.length > 0 ? names : fallback, 24, false);
		}
	}

	public static function addSawAnims(spr:FlxSprite, frames:FlxAtlasFrames):Void
	{
		var fire:Array<String> = matching(frames, ['kb_attack_animation_fire', 'fire', 'attack', 'spin']);
		if (fire.length == 0)
			fire = allNames(frames);
		var prepare:Array<String> = matching(frames, ['kb_attack_animation_prepare', 'prepare', 'warn', 'idle']);
		spr.animation.addByNames('fire', fire, 24, false);
		spr.animation.addByNames('prepare', prepare.length > 0 ? prepare : fire, 24, false);
		var kill:Array<String> = matching(frames, ['kill']);
		if (kill.length > 0)
			spr.animation.addByNames('kill', kill, 24, true);
	}

	/** Reduce las skins demasiado grandes. */
	public static function fit(spr:FlxSprite, maxSize:Float):Void
	{
		var scale:Float = Math.min(1, maxSize / Math.max(1, Math.max(spr.frameWidth, spr.frameHeight)));
		spr.scale.set(scale, scale);
		spr.updateHitbox();
	}

	/** Posición de una alerta con diseño propio (centrada en la zona de la original). */
	public static function placeAlert(spr:FlxSprite):Void
		spr.setPosition(FlxG.width - 500 - spr.width / 2 + ClientPrefs.data.kbAlertX, 360 - spr.height / 2 + ClientPrefs.data.kbAlertY);

	/** Tiempo que se ve una skin propia antes de ocultarse. */
	public static function showTime(spr:FlxSprite, min:Float):Float
		return Math.max(min, spr.animation.curAnim == null ? 0 : spr.animation.curAnim.frames.length / 24);
}
