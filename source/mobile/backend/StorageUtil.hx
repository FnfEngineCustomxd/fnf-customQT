

package mobile.backend;

import lime.system.System as LimeSystem;
import haxe.Exception;
import sys.FileSystem;
#if android import haxe.io.Path; #end

/**
 * A storage class for mobile.
 * @author Karim Akra and Lily Ross (mcagabe19)
 * @author Mikolka9144
 */
class StorageUtil
{
	#if sys
	// root directory, used for handling the saved storage type and path
	private static final rootDir:String = LimeSystem.applicationStorageDirectory;

	/** true = la carpeta elegida no se puede usar y esta sesión va con la interna. */
	private static var forceInternal:Bool = false;

	public static function getStorageDirectory(?force:Bool = false):String
	{
		var daPath:String = '';
		#if android
		if (!FileSystem.exists(rootDir + 'storagetype.txt'))
			File.saveContent(rootDir + 'storagetype.txt', ClientPrefs.data.storageType);
		var curStorageType:String = File.getContent(rootDir + 'storagetype.txt');

		if (forceInternal)
			curStorageType = "INTERNAL";

		//Migrate for people using older ports
		if(curStorageType == "EXTERNAL_DATA"){
			curStorageType = "INTERNAL";
			ClientPrefs.data.storageType = "INTERNAL";
			File.saveContent(rootDir + 'storagetype.txt', "INTERNAL");
		}
		daPath = force ? StorageType.fromStrForce(curStorageType) : StorageType.fromStr(curStorageType);
		daPath = Path.addTrailingSlash(daPath);
		#elseif ios
		daPath = LimeSystem.documentsDirectory;
		#else
		daPath = Sys.getCwd();
		#end
		return daPath;
	}

	public static function saveContent(fileName:String, fileData:String, ?alert:Bool = true):Void
	{
		try
		{
			if (!FileSystem.exists('saves'))
				FileSystem.createDirectory('saves');

			File.saveContent('saves/$fileName', fileData);
			if (alert)
				CoolUtil.showPopUp('$fileName has been saved.', "Success!");
		}
		catch (e:Exception)
			if (alert)
				CoolUtil.showPopUp('$fileName couldn\'t be saved.\n(${e.message})', "Error!")
			else
				trace('$fileName couldn\'t be saved. (${e.message})');
	}

	#if android
	/** Crea la carpeta y prueba a escribir en ella. */
	static function canUseDirectory():Bool
	{
		try
		{
			var directory:String = getStorageDirectory();
			if (!FileSystem.exists(directory))
				FileSystem.createDirectory(directory);
			File.saveContent(directory + '.writetest', 'ok');
			FileSystem.deleteFile(directory + '.writetest');
			return true;
		}
		catch (e:Exception)
		{
			trace(e);
			return false;
		}
	}

	public static function requestPermissions():Void
	{
		var requiresUserPermissions = AndroidVersion.SDK_INT >= AndroidVersionCode.M;
		if(requiresUserPermissions) checkUserStoragePermissions();
		else trace("We are on Lolipop?? No need to beg for permissions then");

		trace("Checking game directory...");
		if (!canUseDirectory())
		{
			// No cerrar el juego: se arranca en la carpeta interna, sin cambiar el ajuste guardado
			var wanted:String = getStorageDirectory(true);
			forceInternal = true;
			var usable:Bool = canUseDirectory();
			CoolUtil.showPopUp('Can\'t use the folder:\n' + wanted
				+ (usable ? '\n\nUsing the app\'s internal folder for now.' : '')
				+ '\nAllow "All files access", then close and reopen the game.', 'Notice!');
		}

		// La carpeta "mods" se crea sola para que haya dónde copiarlos (.QT+ o .PSliceEngine)
		try
		{
			var mods:String = getStorageDirectory() + 'mods';
			if (!FileSystem.exists(mods))
				FileSystem.createDirectory(mods);
		}
		catch (e:Exception)
			trace(e);
	}

	public static function checkUserStoragePermissions() {
		var isAPI33 = AndroidVersion.SDK_INT >= AndroidVersionCode.TIRAMISU;
		trace("Check perms...");
		if(ClientPrefs.data.storageType == "INTERNAL") return;
		if (!isAPI33){
			trace("Requesting EXTERNAL_STORAGE");
			AndroidPermissions.requestPermissions(['READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE']);
		}

		if (!AndroidEnvironment.isExternalStorageManager())
		{
			// if (AndroidVersion.SDK_INT >= AndroidVersionCode.S)
			// 	AndroidSettings.requestSetting('REQUEST_MANAGE_MEDIA');
			AndroidSettings.requestSetting('MANAGE_APP_ALL_FILES_ACCESS_PERMISSION');
		}
		var has_MANAGE_EXTERNAL_STORAGE = AndroidEnvironment.isExternalStorageManager();
		var has_READ_EXTERNAL_STORAGE = AndroidPermissions.getGrantedPermissions().contains('android.permission.READ_EXTERNAL_STORAGE');
		//var has_READ_MEDIA_IMAGES = AndroidPermissions.getGrantedPermissions().contains('android.permission.READ_MEDIA_IMAGES');
		if ((isAPI33 && !has_MANAGE_EXTERNAL_STORAGE)
			|| (!isAPI33 && !has_READ_EXTERNAL_STORAGE))
			CoolUtil.showPopUp('Allow the permissions for the game.' + '\nIf your mods don\'t show up, close and reopen it.',
				'Notice!');
	}

	#end
	#end
}

#if android
@:runtimeValue
enum abstract StorageType(String) from String to String
{
	final forcedPath = '/storage/emulated/0/';
	final packageNameLocal = 'com.mikolka9144.pslice';
	final fileLocal = 'PSliceEngine';

	//* Important note
	// These hold cached directories from methods 
	// that internally leak the JNI "File objects"
	static var INTERNAL_PATH = null; 
	static var EXTERNAL_PATH = null;

	var INTERNAL = "INTERNAL";
	var EXTERNAL = "EXTERNAL";

	/**
	 * Carpeta del almacenamiento externo: ".QT+" o la antigua de P-Slice.
	 * Se guarda en un archivo porque la ruta se usa antes de cargar los ajustes.
	 */
	public static function folderName():String
	{
		var flag:String = lime.system.System.applicationStorageDirectory + 'usepslicefolder.txt';
		var old:Bool = sys.FileSystem.exists(flag) && sys.io.File.getContent(flag) == 'true';
		return old ? 'PSliceEngine' : 'QT+';
	}

	public static function fromStr(str:String):StorageType
	{
		try{
			return switch (str)
			{
				case "INTERNAL": 
					if(INTERNAL_PATH == null)
						INTERNAL_PATH = AndroidContext.getExternalFilesDir();
					INTERNAL_PATH;
				case "EXTERNAL": 
					if(EXTERNAL_PATH == null)
						EXTERNAL_PATH = AndroidEnvironment.getExternalStorageDirectory() + '/.' + folderName();
					EXTERNAL_PATH;
				default: 
					if(INTERNAL_PATH == null)
						INTERNAL_PATH = AndroidContext.getExternalFilesDir();
					INTERNAL_PATH;
			}
		}
		catch(x:Exception){
			trace("Failed to read storage. Forcing paths!");
			trace(x);
			return fromStrForce(str);
		}
	}

	public static function fromStrForce(str:String):StorageType
	{
		final INTERNAL = forcedPath + 'Android/data/' + packageNameLocal + '/files';
		final EXTERNAL = forcedPath + '.' + folderName();

		return switch (str)
		{
			case "INTERNAL": INTERNAL;
			case "EXTERNAL": EXTERNAL;
			default: INTERNAL;
		}
	}
}
#end
