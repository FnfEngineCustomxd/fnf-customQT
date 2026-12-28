package backend;

import mikolka.funkin.custom.NativeFileSystem;
import openfl.utils.Assets;

/**
 * Oculta carpetas de assets del engine sin borrar nada.
 * Funciona filtrando la lista que usa NativeFileSystem. Los mods no se ven afectados.
 */
class AssetToggles
{
	// Sin estas carpetas no hay menús, así que no se pueden apagar
	static final LOCKED:Array<String> = [
		'fonts', 'embed', 'mobile', 'shared/mobile',
		'shared/images/mainmenu', 'shared/images/freeplay', 'shared/images/soundtray',
		'shared/images/transitionSwag', 'shared/images/noteSkins', 'shared/images/noteSplashes',
		// Datos del Freeplay P-Slice (personajes jugables, canciones, estilos)
		'registry', 'shared/registry', 'data', 'shared/data', 'shared/images/digital_numbers'
	];

	static var all:Array<String>;

	/** Marca especial: apagar solo las imágenes (no sonidos, datos ni scripts). */
	public static inline var IMAGES:String = 'only-images';

	// Imágenes sueltas que los menús necesitan
	static final MENU_IMAGES:Array<String> = [
		'alphabet', 'menu', 'checkbox', 'campaign_menu', 'modsmenu', 'unknownmod', 'funkay', 'controllertype', 'cursor', 'loading', 'logo', 'gfdance', 'titleenter', 'newgrounds'
	];

	static function isOptionalImage(path:String, group:String):Bool
	{
		var lower:String = path.toLowerCase();
		if (!(lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg') || lower.endsWith('.astc')))
			return false;
		if (!lower.startsWith('assets/'))
			return false;
		var folder:String = group != null ? group : path.split('/')[1];
		if (LOCKED.indexOf(folder) != -1)
			return false;
		var file:String = lower.substr(lower.lastIndexOf('/') + 1);
		for (prefix in MENU_IMAGES)
			if (file.startsWith(prefix))
				return false;
		return true;
	}

	static function list():Array<String>
	{
		if (all == null)
			all = Assets.list();
		return all;
	}

	/** Carpeta a la que pertenece un archivo, o null si es un archivo suelto. */
	static function groupOf(path:String):String
	{
		var parts:Array<String> = path.split('/');
		if (parts.length < 3 || parts[0] != 'assets')
			return null;
		if (parts[1] != 'shared')
			return parts[1];
		if (parts.length < 4)
			return null;
		var sub:Bool = parts[2] == 'images' || parts[2] == 'sounds' || parts[2] == 'music';
		if (!sub)
			return 'shared/' + parts[2];
		return parts.length < 5 ? null : 'shared/${parts[2]}/${parts[3]}';
	}

	/** Todas las carpetas que se pueden apagar. */
	public static function groups():Array<String>
	{
		var found:Array<String> = [];
		for (path in list())
		{
			var group:String = groupOf(path);
			if (group != null && LOCKED.indexOf(group) == -1 && found.indexOf(group) == -1)
				found.push(group);
		}
		found.sort(Reflect.compare);
		return found;
	}

	public static function isEnabled(group:String):Bool
		return LOCKED.indexOf(group) != -1 || ClientPrefs.data.disabledAssets.indexOf(group) == -1;

	public static function set(groups:Array<String>, enabled:Bool):Void
	{
		for (group in groups)
		{
			ClientPrefs.data.disabledAssets.remove(group);
			if (!enabled)
				ClientPrefs.data.disabledAssets.push(group);
		}
		ClientPrefs.saveSettings();
		apply();
	}

	/** Prefijo de las entradas que apagan un solo script o shader. */
	public static inline var FILE:String = 'file:';

	/** "file:ruta" sin extensión (así .lua/.hx y .frag/.vert van juntos), o null si no es script. */
	static function fileKey(path:String):String
	{
		for (ext in ['.lua', '.hx', '.hxs', '.hxc', '.frag', '.vert'])
			if (path.endsWith(ext))
				return FILE + path.substr(0, path.length - ext.length);
		return null;
	}

	public static function scriptFiles():Array<String>
	{
		var found:Array<String> = [];
		for (path in list())
		{
			var key:String = path.startsWith('assets/') ? fileKey(path) : null;
			if (key != null && found.indexOf(key) == -1)
				found.push(key);
		}
		found.sort(Reflect.compare);
		return found;
	}

	public static function isHiddenFile(path:String):Bool
	{
		var key:String = fileKey(path);
		return key != null && !isEnabled(key);
	}

	/** true si esa carpeta del engine está apagada. */
	public static function isHiddenFolder(directory:String):Bool
	{
		if (!directory.endsWith('/'))
			directory += '/';
		var group:String = groupOf(directory + 'x');
		return group != null && !isEnabled(group);
	}

	public static function apply():Void
	{
		var off:Map<String, Bool> = [for (group in ClientPrefs.data.disabledAssets) group => true];
		// Lo bloqueado se muestra aunque se hubiera apagado antes
		for (group in LOCKED)
			off.remove(group);
		NativeFileSystem.openFlAssets = list().filter(function(path)
		{
			var group:String = groupOf(path);
			var key:String = fileKey(path);
			if (key != null && off.exists(key))
				return false;
			if (off.exists(IMAGES) && isOptionalImage(path, group))
				return false;
			return group == null || !off.exists(group);
		});
	}
}
