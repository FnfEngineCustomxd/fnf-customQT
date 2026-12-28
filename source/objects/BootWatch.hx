package objects;

import mikolka.vslice.components.crash.Logger;
import mikolka.vslice.ui.title.TitleState;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;

/**
 * Diagnóstico de arranque: si pasan 12 segundos sin llegar al título,
 * muestra en pantalla los últimos mensajes del log. Se quita solo al llegar.
 */
class BootWatch extends Sprite
{
	static inline var WAIT:Float = 12;

	var start:Float = haxe.Timer.stamp();
	var text:TextField;

	public function new()
	{
		super();
		addEventListener(Event.ENTER_FRAME, onFrame);
	}

	function onFrame(_:Event):Void
	{
		if (TitleState.initialized)
		{
			removeEventListener(Event.ENTER_FRAME, onFrame);
			if (parent != null)
				parent.removeChild(this);
			return;
		}
		if (haxe.Timer.stamp() - start < WAIT)
			return;

		if (text == null)
		{
			text = new TextField();
			text.defaultTextFormat = new TextFormat('_sans', 18, 0xFFFF00);
			text.background = true;
			text.backgroundColor = 0x000000;
			text.multiline = text.wordWrap = true;
			text.selectable = text.mouseEnabled = false;
			text.y = 60;
			addChild(text);
		}
		text.width = stage.stageWidth;
		text.height = stage.stageHeight - text.y;

		var state = FlxG.state;
		var content:String = 'ARRANQUE ATASCADO (haz captura)\nEstado: '
			+ (state == null ? 'ninguno' : Type.getClassName(Type.getClass(state)));
		#if sys
		content += '\n' + Logger.recent.join('\n');
		#end
		if (text.text != content)
			text.text = content;
	}
}
