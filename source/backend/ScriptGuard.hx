package backend;

/** Modo seguro de scripts: limpia caracteres problemáticos y corta funciones que fallan sin parar. */
class ScriptGuard
{
	static inline var MAX_ERRORS:Int = 5;
	static var errors:Map<String, Int> = [];

	/** Mientras no haya fallos, no hace falta armar la clave en cada llamada. */
	public static var hasErrors(default, null):Bool = false;

	public static function reset():Void
	{
		errors.clear();
		hasErrors = false;
	}

	public static function blocked(key:String):Bool
		return ClientPrefs.data.safeScripts && errors.exists(key) && errors.get(key) >= MAX_ERRORS;

	/** La función respondió bien: se reinicia la cuenta (solo cortan los fallos seguidos). */
	public static function success(key:String):Void
		errors.remove(key);

	/** Devuelve true justo cuando la función queda desactivada. */
	public static function fail(key:String, error:String):Bool
	{
		if (!ClientPrefs.data.safeScripts)
			return false;
		var count:Int = errors.exists(key) ? errors.get(key) + 1 : 1;
		errors.set(key, count);
		hasErrors = true;
		if (count == 1 || count == MAX_ERRORS)
			log('$key: $error' + (count == MAX_ERRORS ? ' [desactivada]' : ''));
		return count == MAX_ERRORS;
	}

	static function log(line:String):Void
	{
		#if sys
		try
		{
			var out = sys.io.File.append(lime.system.System.applicationStorageDirectory + 'script_errors.txt', false);
			out.writeString('${Date.now().toString()} $line\n');
			out.close();
		}
		catch (e:Dynamic)
			trace('[ScriptGuard] No se pudo escribir el log: $e');
		#end
	}

	static final BAD_CHARS:EReg = ~/[\x{201C}\x{201D}\x{2018}\x{2019}\x{A0}\x{FEFF}\x{200B}]/u;

	public static function needsCleaning(code:String):Bool
		return BAD_CHARS.match(code);

	/**
	 * Cambia comillas tipográficas usadas como delimitadores y caracteres invisibles.
	 * No toca el contenido de textos ni comentarios, ni el archivo original.
	 */
	public static function clean(code:String, lua:Bool):String
	{
		var out = new StringBuf();
		var i:Int = 0;
		var len:Int = code.length;

		// Copia tal cual hasta el final indicado (incluido)
		function copyUntil(end:String, from:Int):Void
		{
			var found:Int = code.indexOf(end, from);
			var stop:Int = found < 0 ? len : found + end.length;
			out.add(code.substring(i, stop));
			i = stop;
		}

		while (i < len)
		{
			var c:String = code.charAt(i);
			var next:String = code.charAt(i + 1);
			var n:Int = code.charCodeAt(i);

			if (lua && code.substr(i, 4) == '--[[')
				copyUntil(']]', i + 4);
			else if (lua && c == '[' && next == '[')
				copyUntil(']]', i + 2);
			else if (!lua && c == '/' && next == '*')
				copyUntil('*/', i + 2);
			else if (lua ? (c == '-' && next == '-') : (c == '/' && next == '/'))
				copyUntil('\n', i + 2);
			else if (c == '"' || c == "'" || (!lua && c == '~' && next == '/'))
			{
				var quote:String = c == '~' ? '/' : c;
				var j:Int = i + (c == '~' ? 2 : 1);
				while (j < len && code.charAt(j) != quote && code.charAt(j) != '\n')
					j += code.charAt(j) == '\\' ? 2 : 1;
				out.add(code.substring(i, j + 1));
				i = j + 1;
			}
			else if (n == 0x201C || n == 0x201D || n == 0x2018 || n == 0x2019)
			{
				var isDouble:Bool = n == 0x201C || n == 0x201D;
				var quote:String = isDouble ? '"' : "'";
				out.add(quote);
				i++;
				while (i < len && code.charAt(i) != '\n')
				{
					var m:Int = code.charCodeAt(i);
					if (isDouble ? (m == 0x201C || m == 0x201D || m == 34) : (m == 0x2018 || m == 0x2019 || m == 39))
					{
						out.add(quote);
						i++;
						break;
					}
					out.add(code.charAt(i));
					i++;
				}
			}
			else
			{
				if (n == 0xA0)
					out.add(' ');
				else if (n != 0xFEFF && n != 0x200B)
					out.add(c);
				i++;
			}
		}
		return out.toString();
	}
}
