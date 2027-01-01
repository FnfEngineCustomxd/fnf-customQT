package psychlua;

import flixel.util.FlxSave;
import openfl.utils.Assets;

//
// Things to trivialize some dumb stuff like splitting strings on older Lua
//

class ExtraFunctions
{
	public static function implement(funk:FunkinLua)
	{
		var lua:State = funk.lua;
		
		// Keyboard & Gamepads
		funk.set("keyboardJustPressed", function(name:String)
		{
			switch (name.toUpperCase())
			{
				case 'SPACE':
					var space = Reflect.getProperty(FlxG.keys.justPressed, 'SPACE');
					var mobileShit:Bool = false;
					#if TOUCH_CONTROLS_ALLOWED
					if (Controls.instance.mobileC)
						if (MusicBeatState.getState().hitbox != null)
							mobileShit = MusicBeatState.getState().hitbox.buttonExtra.justPressed;
					#end
					return space || mobileShit;

				default:
					return Reflect.getProperty(FlxG.keys.justPressed, name.toUpperCase());
			}
		});
		funk.set("keyboardPressed", function(name:String)
		{
			switch (name.toUpperCase())
			{
				case 'SPACE':
					var space = Reflect.getProperty(FlxG.keys.pressed, 'SPACE');
					var mobileShit:Bool = false;
					#if TOUCH_CONTROLS_ALLOWED
					if (Controls.instance.mobileC)
						if (MusicBeatState.getState().hitbox != null)
							mobileShit = MusicBeatState.getState().hitbox.buttonExtra.pressed;
					#end
					return space || mobileShit;

				default:
					return Reflect.getProperty(FlxG.keys.pressed, name.toUpperCase());
			}
		});
		funk.set("keyboardReleased", function(name:String)
		{
			switch (name.toUpperCase())
			{
				case 'SPACE':
					var space = Reflect.getProperty(FlxG.keys.justReleased, 'SPACE');
					var mobileShit:Bool = false;
					#if TOUCH_CONTROLS_ALLOWED
					if (Controls.instance.mobileC)
						if (MusicBeatState.getState().hitbox != null)
							mobileShit = MusicBeatState.getState().hitbox.buttonExtra.justReleased;
					#end
					return space || mobileShit;

				default:
					return Reflect.getProperty(FlxG.keys.justReleased, name.toUpperCase());
			}
		});

		Lua_helper.add_callback(lua, "anyGamepadJustPressed", function(name:String) return FlxG.gamepads.anyJustPressed(name.toUpperCase()));
		Lua_helper.add_callback(lua, "anyGamepadPressed", function(name:String) return FlxG.gamepads.anyPressed(name.toUpperCase()));
		Lua_helper.add_callback(lua, "anyGamepadReleased", function(name:String) return FlxG.gamepads.anyJustReleased(name.toUpperCase()));

		Lua_helper.add_callback(lua, "gamepadAnalogX", function(id:Int, ?leftStick:Bool = true)
		{
			var controller = FlxG.gamepads.getByID(id);
			if (controller == null) return 0.0;

			return controller.getXAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
		});
		Lua_helper.add_callback(lua, "gamepadAnalogY", function(id:Int, ?leftStick:Bool = true)
		{
			var controller = FlxG.gamepads.getByID(id);
			if (controller == null) return 0.0;

			return controller.getYAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
		});
		Lua_helper.add_callback(lua, "gamepadJustPressed", function(id:Int, name:String)
		{
			var controller = FlxG.gamepads.getByID(id);
			if (controller == null) return false;

			return Reflect.getProperty(controller.justPressed, name) == true;
		});
		Lua_helper.add_callback(lua, "gamepadPressed", function(id:Int, name:String)
		{
			var controller = FlxG.gamepads.getByID(id);
			if (controller == null) return false;

			return Reflect.getProperty(controller.pressed, name) == true;
		});
		Lua_helper.add_callback(lua, "gamepadReleased", function(id:Int, name:String)
		{
			var controller = FlxG.gamepads.getByID(id);
			if (controller == null) return false;

			return Reflect.getProperty(controller.justReleased, name) == true;
		});

		Lua_helper.add_callback(lua, "keyJustPressed", function(name:String = '') {
			name = name.toLowerCase().trim();
			switch(name) {
				case 'left': return PlayState.instance.controls.NOTE_LEFT_P;
				case 'down': return PlayState.instance.controls.NOTE_DOWN_P;
				case 'up': return PlayState.instance.controls.NOTE_UP_P;
				case 'right': return PlayState.instance.controls.NOTE_RIGHT_P;
				case "space":
					var space = Reflect.getProperty(FlxG.keys.justPressed, 'SPACE');
					var mobileShit:Bool = false;
					#if TOUCH_CONTROLS_ALLOWED
					if (Controls.instance.mobileC)
						if (MusicBeatState.getState().hitbox != null)
							mobileShit = MusicBeatState.getState().hitbox.buttonExtra.justReleased;
					#end
					return space || mobileShit;
				default: return PlayState.instance.controls.justPressed(name);
			}
			return false;
		});
		Lua_helper.add_callback(lua, "keyPressed", function(name:String = '') {
			name = name.toLowerCase().trim();
			switch(name) {
				case 'left': return PlayState.instance.controls.NOTE_LEFT;
				case 'down': return PlayState.instance.controls.NOTE_DOWN;
				case 'up': return PlayState.instance.controls.NOTE_UP;
				case 'right': return PlayState.instance.controls.NOTE_RIGHT;
				case "space":
					var space = Reflect.getProperty(FlxG.keys.pressed, 'SPACE');
					var mobileShit:Bool = false;
					#if TOUCH_CONTROLS_ALLOWED
					if (Controls.instance.mobileC)
						if (MusicBeatState.getState().hitbox != null)
							mobileShit = MusicBeatState.getState().hitbox.buttonExtra.justReleased;
					#end
					return space || mobileShit;
				default: return PlayState.instance.controls.pressed(name);
			}
			return false;
		});
		Lua_helper.add_callback(lua, "keyReleased", function(name:String = '') {
			name = name.toLowerCase().trim();
			switch(name) {
				case 'left': return PlayState.instance.controls.NOTE_LEFT_R;
				case 'down': return PlayState.instance.controls.NOTE_DOWN_R;
				case 'up': return PlayState.instance.controls.NOTE_UP_R;
				case 'right': return PlayState.instance.controls.NOTE_RIGHT_R;
				default: return PlayState.instance.controls.justReleased(name);
				case "space":
					var space = Reflect.getProperty(FlxG.keys.justReleased, 'SPACE');
					var mobileShit:Bool = false;
					#if TOUCH_CONTROLS_ALLOWED
					if (Controls.instance.mobileC)
						if (MusicBeatState.getState().hitbox != null)
							mobileShit = MusicBeatState.getState().hitbox.buttonExtra.justReleased;
					#end
					return space || mobileShit;
			}
			return false;
		});

		// Save data management
		Lua_helper.add_callback(lua, "initSaveData", function(name:String, ?folder:String = 'psychenginemods') {
			var variables = MusicBeatState.getVariables();
			if(!variables.exists('save_$name'))
			{
				var save:FlxSave = new FlxSave();
				// folder goes unused for flixel 5 users. @BeastlyGhost
				save.bind(name, CoolUtil.getSavePath() + '/' + folder);
				variables.set('save_$name', save);
				return;
			}
			FunkinLua.luaTrace('initSaveData: Save file already initialized: ' + name);
		});
		Lua_helper.add_callback(lua, "flushSaveData", function(name:String) {
			var variables = MusicBeatState.getVariables();
			if(variables.exists('save_$name'))
			{
				variables.get('save_$name').flush();
				return;
			}
			FunkinLua.luaTrace('flushSaveData: Save file not initialized: ' + name, false, false, FlxColor.RED);
		});
		Lua_helper.add_callback(lua, "getDataFromSave", function(name:String, field:String, ?defaultValue:Dynamic = null) {
			var variables = MusicBeatState.getVariables();
			if(variables.exists('save_$name'))
			{
				var saveData = variables.get('save_$name').data;
				if(Reflect.hasField(saveData, field))
					return Reflect.field(saveData, field);
				else
					return defaultValue;
			}
			FunkinLua.luaTrace('getDataFromSave: Save file not initialized: ' + name, false, false, FlxColor.RED);
			return defaultValue;
		});
		Lua_helper.add_callback(lua, "setDataFromSave", function(name:String, field:String, value:Dynamic) {
			var variables = MusicBeatState.getVariables();
			if(variables.exists('save_$name'))
			{
				Reflect.setField(variables.get('save_$name').data, field, value);
				return;
			}
			FunkinLua.luaTrace('setDataFromSave: Save file not initialized: ' + name, false, false, FlxColor.RED);
		});
		Lua_helper.add_callback(lua, "eraseSaveData", function(name:String)
		{
			var variables = MusicBeatState.getVariables();
			if (variables.exists('save_$name'))
			{
				variables.get('save_$name').erase();
				return;
			}
			FunkinLua.luaTrace('eraseSaveData: Save file not initialized: ' + name, false, false, FlxColor.RED);
		});

		// File management
		Lua_helper.add_callback(lua, "checkFileExists", function(filename:String, ?absolute:Bool = false) {

			if(absolute) return NativeFileSystem.exists(filename);

			return NativeFileSystem.exists(Paths.getPath(filename, TEXT));

		});
		Lua_helper.add_callback(lua, "saveFile", function(path:String, content:String, ?absolute:Bool = false)
		{
			try {
				#if MODS_ALLOWED
				if(!absolute)
					File.saveContent(Paths.mods(path), content);
				else
				#end
					File.saveContent(path, content);

				return true;
			} catch (e:Dynamic) {
				FunkinLua.luaTrace("saveFile: Error trying to save " + path + ": " + e, false, false, FlxColor.RED);
			}
			return false;
		});
		Lua_helper.add_callback(lua, "deleteFile", function(path:String, ?ignoreModFolders:Bool = false, ?absolute:Bool = false)
		{
			try {
				var lePath:String = path;
				if(!absolute) lePath = Paths.getPath(path, TEXT, !ignoreModFolders);
				if(NativeFileSystem.exists(lePath))
				{
					NativeFileSystem.deleteFile(lePath);
					return true;
				}
			} catch (e:Dynamic) {
				FunkinLua.luaTrace("deleteFile: Error trying to delete " + path + ": " + e, false, false, FlxColor.RED);
			}
			return false;
		});
		Lua_helper.add_callback(lua, "getTextFromFile", function(path:String, ?ignoreModFolders:Bool = false) {
			return Paths.getTextFromFile(path, ignoreModFolders);
		});
		Lua_helper.add_callback(lua, "directoryFileList", function(folder:String) {
			var list:Array<String> = [];
			#if sys
			if(NativeFileSystem.exists(folder)) {
				for (folder in NativeFileSystem.readDirectory(folder)) {
					if (!list.contains(folder)) {
						list.push(folder);
					}
				}
			}
			#end
			return list;
		});

		// String tools
		Lua_helper.add_callback(lua, "stringStartsWith", function(str:String, start:String) {
			return str.startsWith(start);
		});
		Lua_helper.add_callback(lua, "stringEndsWith", function(str:String, end:String) {
			return str.endsWith(end);
		});
		Lua_helper.add_callback(lua, "stringSplit", function(str:String, split:String) {
			return str.split(split);
		});
		Lua_helper.add_callback(lua, "stringTrim", function(str:String) {
			return str.trim();
		});

		// Randomization
		Lua_helper.add_callback(lua, "getRandomInt", function(min:Int, max:Int = FlxMath.MAX_VALUE_INT, exclude:String = '') {
			var excludeArray:Array<String> = exclude.split(',');
			var toExclude:Array<Int> = [];
			for (i in 0...excludeArray.length)
			{
				if (exclude == '') break;
				toExclude.push(Std.parseInt(excludeArray[i].trim()));
			}
			return FlxG.random.int(min, max, toExclude);
		});
		Lua_helper.add_callback(lua, "getRandomFloat", function(min:Float, max:Float = 1, exclude:String = '') {
			var excludeArray:Array<String> = exclude.split(',');
			var toExclude:Array<Float> = [];
			for (i in 0...excludeArray.length)
			{
				if (exclude == '') break;
				toExclude.push(Std.parseFloat(excludeArray[i].trim()));
			}
			return FlxG.random.float(min, max, toExclude);
		});
		Lua_helper.add_callback(lua, "getRandomBool", function(chance:Float = 50) {
			return FlxG.random.bool(chance);
		});

		// ============ JSON ============
		// Convert.toLua transforma objetos anónimos y arrays de Haxe en tablas Lua,
		// así que parseJson devuelve tablas usables directamente desde Lua.
		Lua_helper.add_callback(lua, "parseJson", function(jsonString:String):Dynamic {
			if (jsonString == null || jsonString.length < 1)
			{
				FunkinLua.luaTrace('parseJson: No JSON string specified!', false, false, FlxColor.RED);
				return null;
			}
			try
			{
				return tjson.TJSON.parse(jsonString);
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace('parseJson: Error parsing JSON: $e', false, false, FlxColor.RED);
				return null;
			}
		});
		// Al revés: recibe una tabla Lua (o valor) y devuelve un String JSON
		Lua_helper.add_callback(lua, "stringifyJson", function(value:Dynamic, ?pretty:Bool = false):String {
			try
			{
				if (pretty)
					return haxe.Json.stringify(value, null, '  ');
				return haxe.Json.stringify(value);
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace('stringifyJson: Error converting to JSON: $e', false, false, FlxColor.RED);
				return null;
			}
		});
		// Lee un archivo (resolviendo mods) y lo parsea como JSON en un paso
		Lua_helper.add_callback(lua, "getJsonFromFile", function(path:String, ?ignoreModFolders:Bool = false):Dynamic {
			var data:String = Paths.getTextFromFile(path, ignoreModFolders);
			if (data == null)
			{
				FunkinLua.luaTrace('getJsonFromFile: File not found: $path', false, false, FlxColor.RED);
				return null;
			}
			try
			{
				return tjson.TJSON.parse(data);
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace('getJsonFromFile: Error parsing $path: $e', false, false, FlxColor.RED);
				return null;
			}
		});

		// ============ Archivos y carpetas ============
		// Añade contenido al final de un archivo sin borrar lo que ya tenía
		Lua_helper.add_callback(lua, "appendFile", function(path:String, content:String, ?absolute:Bool = false) {
			try
			{
				var targetPath:String = path;
				#if MODS_ALLOWED
				if (!absolute)
					targetPath = Paths.mods(path);
				#end
				var old:String = NativeFileSystem.exists(targetPath) ? NativeFileSystem.getContent(targetPath) : '';
				File.saveContent(targetPath, old + content);
				return true;
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace("appendFile: Error trying to append to " + path + ": " + e, false, false, FlxColor.RED);
			}
			return false;
		});
		// Copia un archivo a otra ruta
		Lua_helper.add_callback(lua, "copyFile", function(from:String, to:String, ?absolute:Bool = false) {
			try
			{
				var src:String = absolute ? from : Paths.getPath(from, TEXT);
				var dst:String = to;
				#if MODS_ALLOWED
				if (!absolute)
					dst = Paths.mods(to);
				#end
				if (!NativeFileSystem.exists(src))
				{
					FunkinLua.luaTrace('copyFile: File not found: $from', false, false, FlxColor.RED);
					return false;
				}
				File.saveContent(dst, NativeFileSystem.getContent(src));
				return true;
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace("copyFile: Error trying to copy " + from + ": " + e, false, false, FlxColor.RED);
			}
			return false;
		});
		// Mueve/renombra un archivo (copiar + borrar el original)
		Lua_helper.add_callback(lua, "moveFile", function(from:String, to:String, ?absolute:Bool = false) {
			try
			{
				var src:String = absolute ? from : Paths.getPath(from, TEXT);
				var dst:String = to;
				#if MODS_ALLOWED
				if (!absolute)
					dst = Paths.mods(to);
				#end
				if (!NativeFileSystem.exists(src))
				{
					FunkinLua.luaTrace('moveFile: File not found: $from', false, false, FlxColor.RED);
					return false;
				}
				File.saveContent(dst, NativeFileSystem.getContent(src));
				NativeFileSystem.deleteFile(src);
				return true;
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace("moveFile: Error trying to move " + from + ": " + e, false, false, FlxColor.RED);
			}
			return false;
		});
		// Tamaño de un archivo en bytes (-1 si no existe)
		Lua_helper.add_callback(lua, "getFileSize", function(path:String, ?absolute:Bool = false) {
			#if sys
			try
			{
				var p:String = absolute ? path : Paths.getPath(path, TEXT);
				if (NativeFileSystem.exists(p))
				{
					var st = NativeFileSystem.stat(p);
					if (st != null)
						return st.size;
				}
			}
			catch (e:Dynamic) {}
			#end
			return -1;
		});
		// Crea una carpeta
		Lua_helper.add_callback(lua, "createDirectory", function(path:String, ?absolute:Bool = false) {
			try
			{
				var target:String = path;
				#if MODS_ALLOWED
				if (!absolute)
					target = Paths.mods(path);
				#end
				if (!NativeFileSystem.exists(target))
				{
					NativeFileSystem.createDirectory(target);
					return true;
				}
				FunkinLua.luaTrace('createDirectory: Directory already exists: $path');
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace("createDirectory: Error trying to create " + path + ": " + e, false, false, FlxColor.RED);
			}
			return false;
		});
		// ¿Existe esta carpeta?
		Lua_helper.add_callback(lua, "directoryExists", function(path:String, ?absolute:Bool = false) {
			#if sys
			try
			{
				var p:String = absolute ? path : Paths.getPath(path, TEXT);
				return NativeFileSystem.isDirectory(p);
			}
			catch (e:Dynamic) {}
			#end
			return false;
		});
		// Borra una carpeta (por defecto con todo su contenido)
		Lua_helper.add_callback(lua, "deleteDirectory", function(path:String, ?recursive:Bool = true, ?absolute:Bool = false) {
			#if sys
			try
			{
				var target:String = absolute ? path : Paths.getPath(path, TEXT);
				if (!NativeFileSystem.isDirectory(target))
				{
					FunkinLua.luaTrace('deleteDirectory: Directory not found: $path', false, false, FlxColor.RED);
					return false;
				}
				if (recursive)
					deleteDirRec(target);
				NativeFileSystem.deleteDirectory(target);
				return true;
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace("deleteDirectory: Error trying to delete " + path + ": " + e, false, false, FlxColor.RED);
			}
			#end
			return false;
		});
		// Lista el contenido de una carpeta resolviendo la ruta contra los mods
		// (a diferencia de directoryFileList, que solo acepta rutas literales);
		// con recursive=true devuelve rutas relativas de todos los subdirectorios
		Lua_helper.add_callback(lua, "getFolderContents", function(folder:String, ?recursive:Bool = false, ?absolute:Bool = false) {
			var list:Array<String> = [];
			#if sys
			try
			{
				var target:String = absolute ? folder : Paths.getPath(folder, TEXT);
				if (NativeFileSystem.isDirectory(target))
				{
					if (!recursive)
					{
						for (file in NativeFileSystem.readDirectory(target))
							if (!list.contains(file))
								list.push(file);
					}
					else
					{
						var queue:Array<String> = [target];
						while (queue.length > 0)
						{
							var dir:String = queue.shift();
							for (entry in NativeFileSystem.readDirectory(dir))
							{
								var full:String = haxe.io.Path.join([dir, entry]);
								if (NativeFileSystem.isDirectory(full))
									queue.push(full);
								var rel:String = full.substr(target.length + 1);
								if (!list.contains(rel))
									list.push(rel);
							}
						}
					}
				}
			}
			catch (e:Dynamic)
			{
				FunkinLua.luaTrace("getFolderContents: Error reading " + folder + ": " + e, false, false, FlxColor.RED);
			}
			#end
			return list;
		});

		// ============ Mods ============
		// Lista de mods instalados (carpetas de mods/)
		Lua_helper.add_callback(lua, "getModsList", function() {
			#if MODS_ALLOWED
			return Mods.getModDirectories();
			#end
			return [];
		});
		// Lista de mods activados en modsList.txt
		Lua_helper.add_callback(lua, "getEnabledMods", function() {
			#if MODS_ALLOWED
			return Mods.parseList().enabled;
			#end
			return [];
		});
	}

	#if sys
	private static function deleteDirRec(target:String):Void
	{
		for (entry in NativeFileSystem.readDirectory(target))
		{
			var full:String = haxe.io.Path.join([target, entry]);
			if (NativeFileSystem.isDirectory(full))
				deleteDirRec(full);
			else
				NativeFileSystem.deleteFile(full);
		}
	}
	#end
}
