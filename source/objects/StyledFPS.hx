package objects;

import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.utils.Assets;

/** Contadores "Psych" y "zRamirez". El estilo "Original" sigue siendo Main.debugDisplay. */
class StyledFPS extends TextField
{
	/** Pon aquí la fuente del estilo zRamirez. Si no existe, usa vcr.ttf. */
	static inline var ZRAMIREZ_FONT:String = 'assets/fonts/zramirez.ttf';

	var times:Array<Float> = [];
	var wait:Float = 0;
	var style:String = 'Original';

	public function new()
	{
		super();
		x = 30; // súbelo para moverlo más a la derecha
		y = 10;
		selectable = false;
		mouseEnabled = false;
		multiline = true;
		width = 400;
		height = 80;
		visible = false;
	}

	private override function __enterFrame(deltaTime:Int):Void
	{
		#if sys
		mikolka.vslice.components.crash.Logger.flushPending();
		#end

		// Posición y tamaño elegidos por el jugador (para los dos contadores)
		var data = ClientPrefs.data;
		x = data.fpsX + 20;
		y = data.fpsY;
		scaleX = scaleY = data.fpsScale;
		var original = Main.debugDisplay;
		if (original != null)
		{
			original.x = data.fpsX;
			original.y = data.fpsY;
			original.scaleX = original.scaleY = data.fpsScale;
		}

		var now:Float = haxe.Timer.stamp();
		times.push(now);
		while (times[0] < now - 1)
			times.shift();

		var wanted:String = ClientPrefs.data.fpsStyle;
		var shown:Bool = ClientPrefs.data.showFPSOpacity != 0;
		if (wanted != style)
		{
			style = wanted;
			applyFormat();
			if (style == 'Original' && Main.debugDisplay != null)
				Main.debugDisplay.visible = shown;
			wait = 250;
		}

		visible = shown && style != 'Original';
		if (style != 'Original' && Main.debugDisplay != null)
			Main.debugDisplay.visible = false;

		wait += deltaTime;
		if (!visible || wait < 250)
			return;
		wait = 0;

		var memory:Float = #if cpp cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) #else openfl.system.System.totalMemory #end;
		if (style == 'Psych')
			text = 'FPS: ${times.length}\nMemory: ${flixel.util.FlxStringUtil.formatBytes(memory)}';
		else
		{
			var parts:Array<String> = Std.string(Math.round(memory / 1048576 * 100) / 100).split('.');
			var decimals:String = parts.length > 1 ? parts[1] : '';
			while (decimals.length < 2)
				decimals += '0';
			text = 'FPS:${times.length}\nRAM Usage:${parts[0]}.$decimals MB';
		}
	}

	function applyFormat():Void
	{
		var font:String = '_sans';
		if (style == 'zRamirez')
			font = Assets.getFont(Assets.exists(ZRAMIREZ_FONT) ? ZRAMIREZ_FONT : 'assets/fonts/vcr.ttf').fontName;
		defaultTextFormat = new TextFormat(font, style == 'zRamirez' ? 16 : 14, 0xFFFFFF);
		setTextFormat(defaultTextFormat);
	}
}
