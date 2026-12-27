package backend;

import mikolka.funkin.custom.NativeFileSystem;
import openfl.display.BitmapData;

/** Pone la imagen del error 404 de fondo de pantalla (solo si el jugador aceptó) y luego la quita. */
#if (windows && cpp)
@:cppFileCode('#include <windows.h>')
@:buildXml('<target id="haxe"><lib name="user32.lib"/></target>')
#end
class Wallpaper404
{
	public static var supported(get, never):Bool;

	static function get_supported():Bool
		return #if (android || (windows && cpp)) true #else false #end;

	static var ready:Bool = false;
	static var shown:Bool = false;

	static function folder():String
		return lime.system.System.applicationStorageDirectory;

	/** Se llama al cargar la canción, para no dar un tirón cuando llegue el error. */
	public static function prepare(stage:String):Void
	{
		ready = false;
		if (!supported || !ClientPrefs.data.wallpaper404 || stage == null)
			return;
		var name:String = stage.toLowerCase();
		if (name.indexOf('street') < 0)
			return;
		var key:String = 'images/hazard/qt-port/' + (name.indexOf('corrupt') >= 0 ? 'stage-corrupted' : 'stage') + '/streetError.png';

		try
		{
			var path:String = Paths.getPath(key, IMAGE);
			if (!NativeFileSystem.exists(path))
				return;
			var image:BitmapData = NativeFileSystem.getBitmap(path);
			if (image == null || !image.readable)
				return;

			#if windows
			// Imagen del tamaño de la pantalla, llenándola sin deformar
			var width:Int = Std.int(openfl.system.Capabilities.screenResolutionX);
			var height:Int = Std.int(openfl.system.Capabilities.screenResolutionY);
			var scale:Float = Math.max(width / image.width, height / image.height);
			var matrix = new openfl.geom.Matrix(scale, 0, 0, scale, (width - image.width * scale) / 2, (height - image.height * scale) / 2);
			var screen = new BitmapData(width, height, false, 0xFF000000);
			screen.draw(image, matrix, null, null, null, true);
			image = screen;
			#end

			sys.io.File.saveBytes(folder() + 'wallpaper_404.png', image.encode(image.rect, new openfl.display.PNGEncoderOptions()));
			ready = true;
		}
		catch (e:Dynamic)
			trace('Wallpaper404: $e');
	}

	public static function requestPermission():Void
	{
		#if android
		lime.system.JNI.createStaticMethod('kb/wallpaper/KBWallpaper', 'request', '()V')();
		#end
	}

	static var byTv:Bool = false;

	/** Recibe los eventos del stage: pone el fondo al empezar el 404 y lo quita al terminar. */
	public static function onEvent(name:String, value:String):Void
	{
		var tv:Bool = name == 'streetTV state';
		if (!tv && name != 'streetBG state')
			return;
		var state:String = value == null ? '' : value.toLowerCase();
		if (state == '404' || state == 'bsod' || state == 'bluescreen' || (!tv && state == '2'))
		{
			if (!shown)
				byTv = tv;
			else if (!tv)
				byTv = false;
			show();
		}
		// Si lo puso el fondo, un cambio de la tele no lo quita
		else if (shown && (!tv || byTv))
			restore();
	}

	public static function show():Void
	{
		if (!ready || shown || !ClientPrefs.data.wallpaper404)
			return;
		shown = true;
		var file:String = folder() + 'wallpaper_404.png';

		#if android
		lime.system.JNI.createStaticMethod('kb/wallpaper/KBWallpaper', 'set', '(Ljava/lang/String;)V')(file);
		#elseif (windows && cpp)
		var backup:String = folder() + 'wallpaper_backup.txt';
		if (!sys.FileSystem.exists(backup))
		{
			var old:String = '';
			untyped __cpp__('char buffer[MAX_PATH] = ""; SystemParametersInfoA(SPI_GETDESKWALLPAPER, MAX_PATH, buffer, 0); {0} = ::String(buffer).dup()', old);
			// Se copia el original: Windows puede sobrescribir su propio archivo al cambiarlo
			if (old != '' && sys.FileSystem.exists(old))
			{
				var copy:String = folder() + 'wallpaper_original.' + (haxe.io.Path.extension(old) == '' ? 'jpg' : haxe.io.Path.extension(old));
				try
				{
					if (sys.FileSystem.absolutePath(old) != sys.FileSystem.absolutePath(copy))
						sys.io.File.copy(old, copy);
				}
				catch (e:Dynamic)
				{
					shown = false;
					return;
				}
				old = sys.FileSystem.absolutePath(copy);
			}
			sys.io.File.saveContent(backup, old);
		}
		setDesktop(sys.FileSystem.absolutePath(file));
		#end
	}

	/** También se llama al abrir el juego, por si se cerró con el error puesto. */
	public static function restore():Void
	{
		shown = false;
		#if android
		lime.system.JNI.createStaticMethod('kb/wallpaper/KBWallpaper', 'restore', '()V')();
		#elseif (windows && cpp)
		var backup:String = folder() + 'wallpaper_backup.txt';
		if (sys.FileSystem.exists(backup))
		{
			setDesktop(sys.io.File.getContent(backup));
			sys.FileSystem.deleteFile(backup);
		}
		#end
	}

	#if (windows && cpp)
	static function setDesktop(path:String):Void
		untyped __cpp__('SystemParametersInfoA(SPI_SETDESKWALLPAPER, 0, (void*){0}.utf8_str(), SPIF_UPDATEINIFILE | SPIF_SENDCHANGE)', path);
	#end
}
