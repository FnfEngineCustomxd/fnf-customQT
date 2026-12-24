package objects;

import openfl.display.Sprite;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;

/**
 * Marca de agua global. En menús y pausa: PsychEngine abajo a la izquierda.
 * "QT++ Engine" siempre abajo a la derecha.
 */
class EngineWatermark extends Sprite
{
	static inline var MARGIN:Int = 6;

	var menuText:TextField;
	var gameText:TextField;

	public function new()
	{
		super();
		mouseEnabled = false;
		mouseChildren = false;
		menuText = makeText('PsychEngine ' + mikolka.vslice.ui.MainMenuState.psychEngineVersion);
		gameText = makeText('QT++ Engine');
		visible = false;
		addEventListener(Event.ENTER_FRAME, onFrame);
	}

	function makeText(content:String):TextField
	{
		var font = openfl.utils.Assets.getFont(Paths.font('vcr.ttf'));
		var field = new TextField();
		field.defaultTextFormat = new TextFormat(font != null ? font.fontName : '_sans', 16, 0xFFFFFF);
		field.embedFonts = font != null;
		field.selectable = false;
		field.autoSize = LEFT;
		field.text = content;
		field.filters = [new openfl.filters.GlowFilter(0x000000, 1, 3, 3, 8)];
		field.cacheAsBitmap = true;
		addChild(field);
		return field;
	}

	function onFrame(_:Event):Void
	{
		var show:Bool = ClientPrefs.data.watermark && FlxG.state != null;
		if (visible != show)
			visible = show;
		if (!show)
			return;

		scaleX = FlxG.scaleMode.scale.x;
		scaleY = FlxG.scaleMode.scale.y;

		var playing:Bool = Std.isOfType(FlxG.state, states.PlayState) && FlxG.state.subState == null;
		menuText.visible = !playing;
		gameText.visible = true; // QT++ Engine va siempre abajo a la derecha
		menuText.x = MARGIN;
		menuText.y = FlxG.height - menuText.height - MARGIN;
		gameText.x = FlxG.width - gameText.width - MARGIN;
		gameText.y = FlxG.height - gameText.height - MARGIN;
	}
}
