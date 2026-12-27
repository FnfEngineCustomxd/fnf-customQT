package objects;

import mikolka.funkin.custom.NativeFileSystem;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;

/**
 * Efecto visual: el juego se encoge como si pasara a modo ventana.
 * No minimiza ni mueve nada del sistema.
 */
class FakeWindow extends Sprite
{
	static inline var SMALL:Float = 0.72; // tamaño de la "ventana"
	static inline var SPEED:Float = 3.5;

	static var instance:FakeWindow;
	static var image:BitmapData;

	var background:Bitmap;
	var titleBar:Sprite;
	var baseX:Float;
	var baseY:Float;
	var progress:Float = 0;
	var target:Float = 1;
	var lastTime:Float;
	var byTv:Bool = false;

	/** Carga el fondo al empezar la canción para no dar un tirón después. */
	public static function prepare(stage:String):Void
	{
		image = null;
		var folder:String = stage != null && stage.toLowerCase().indexOf('corrupt') >= 0 ? 'stage-corrupted' : 'stage';
		var path:String = Paths.getPath('images/hazard/qt-port/$folder/streetError.png', IMAGE);
		if (ClientPrefs.data.windowEffect && NativeFileSystem.exists(path))
			image = NativeFileSystem.getBitmap(path);
	}

	/** Entra con el 404 del stage, o con el evento de chart "Window Effect" (1 = ventana, 0 = normal). */
	public static function onEvent(name:String, value:String):Void
	{
		var tv:Bool = name == 'streetTV state';
		var custom:Bool = name == 'Window Effect';
		if (!tv && !custom && name != 'streetBG state')
			return;
		var state:String = value == null ? '' : value.toLowerCase();
		var on:Bool = custom ? state == '1' : (state == '404' || state == 'bsod' || state == 'bluescreen' || (!tv && state == '2'));

		if (on && ClientPrefs.data.windowEffect)
		{
			if (instance == null)
			{
				instance = new FakeWindow();
				instance.byTv = tv;
			}
			instance.target = 1;
		}
		else if (!on && instance != null && (!tv || instance.byTv))
			instance.target = 0;
	}

	/** Quita el efecto al instante (al salir de la canción). */
	public static function close():Void
	{
		if (instance != null)
			instance.remove();
	}

	function new()
	{
		super();
		baseX = FlxG.game.x;
		baseY = FlxG.game.y;
		var width:Float = FlxG.stage.stageWidth;
		var height:Float = FlxG.stage.stageHeight;

		graphics.beginFill(0x0A3D91);
		graphics.drawRect(0, 0, width, height);
		graphics.endFill();

		if (image != null)
		{
			background = new Bitmap(image);
			var scale:Float = Math.max(width / image.width, height / image.height);
			background.scaleX = background.scaleY = scale;
			background.x = (width - image.width * scale) / 2;
			background.y = (height - image.height * scale) / 2;
			addChild(background);
		}

		// Barra de título dibujada, con sus tres botones
		titleBar = new Sprite();
		var barWidth:Float = FlxG.scaleMode.gameSize.x * SMALL;
		var barHeight:Float = 34;
		titleBar.graphics.beginFill(0xE8E8E8);
		titleBar.graphics.drawRect(0, 0, barWidth, barHeight);
		titleBar.graphics.endFill();
		for (i => color in [0xE04B4B, 0xE0B84B, 0x4BB35A])
		{
			titleBar.graphics.beginFill(color);
			titleBar.graphics.drawCircle(barWidth - 20 - i * 26, barHeight / 2, 9);
			titleBar.graphics.endFill();
		}
		addChild(titleBar);

		var parent = FlxG.game.parent;
		parent.addChildAt(this, parent.getChildIndex(FlxG.game));
		lastTime = haxe.Timer.stamp();
		addEventListener(Event.ENTER_FRAME, onFrame);
	}

	function onFrame(_:Event):Void
	{
		var now:Float = haxe.Timer.stamp();
		var step:Float = Math.min(now - lastTime, 0.05) * SPEED;
		lastTime = now;
		progress = target > progress ? Math.min(target, progress + step) : Math.max(target, progress - step);

		var eased:Float = progress * progress * (3 - 2 * progress);
		var scale:Float = 1 - (1 - SMALL) * eased;
		var gameWidth:Float = FlxG.scaleMode.gameSize.x;
		var gameHeight:Float = FlxG.scaleMode.gameSize.y;

		FlxG.game.scaleX = FlxG.game.scaleY = scale;
		FlxG.game.x = baseX + gameWidth * (1 - scale) / 2;
		FlxG.game.y = baseY + gameHeight * (1 - scale) / 2;

		titleBar.x = FlxG.game.x;
		titleBar.y = FlxG.game.y - titleBar.height;
		titleBar.alpha = eased;

		if (target == 0 && progress == 0)
			remove();
	}

	function remove():Void
	{
		removeEventListener(Event.ENTER_FRAME, onFrame);
		FlxG.game.scaleX = FlxG.game.scaleY = 1;
		FlxG.game.x = baseX;
		FlxG.game.y = baseY;
		if (parent != null)
			parent.removeChild(this);
		instance = null;
	}
}
