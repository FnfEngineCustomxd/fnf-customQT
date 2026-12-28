package objects;

import flixel.FlxCamera;
import mikolka.funkin.custom.NativeFileSystem;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import states.PlayState;

/**
 * Efecto visual: el juego se encoge como si pasara a modo ventana.
 * Solo se encogen las cámaras del juego: los controles táctiles se quedan
 * a pantalla completa. No minimiza ni mueve nada del sistema.
 */
class FakeWindow extends Sprite
{
	static inline var SMALL:Float = 0.72; // tamaño de la "ventana"
	static inline var SPEED:Float = 3.5;

	static var instance:FakeWindow;
	static var image:BitmapData;

	var background:Bitmap;
	var titleBar:Sprite;
	var frame:Sprite;
	var moved:Array<{camera:FlxCamera, x:Float, y:Float}> = [];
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

		if (image != null)
			background = new Bitmap(image, null, true);

		// Borde y sombra de la ventana
		frame = new Sprite();
		titleBar = new Sprite();
		if (background != null)
			addChild(background);
		addChild(frame);
		addChild(titleBar);

		var parent = FlxG.game.parent;
		parent.addChildAt(this, parent.getChildIndex(FlxG.game));
		lastTime = haxe.Timer.stamp();
		addEventListener(Event.ENTER_FRAME, onFrame);
		FlxG.signals.preUpdate.add(restoreCameras);
		FlxG.signals.postUpdate.add(shrinkCameras);
	}

	/** Cámaras que se encogen. Controles, botón de pausa y menú de pausa quedan fuera. */
	function gameCameras():Array<FlxCamera>
	{
		var game = PlayState.instance;
		if (game == null)
			return [];
		var list:Array<FlxCamera> = [game.camGame, game.camFog, game.camHUD, game.camOther];
		return list.filter(function(camera) return camera != null && camera.flashSprite != null);
	}

	inline function currentScale():Float
		return 1 - (1 - SMALL) * progress * progress * (3 - 2 * progress);

	function shrinkCameras():Void
	{
		var scale:Float = currentScale();
		var centerX:Float = FlxG.scaleMode.gameSize.x / 2;
		var centerY:Float = FlxG.scaleMode.gameSize.y / 2;
		restoreCameras();
		for (camera in gameCameras())
		{
			var sprite = camera.flashSprite;
			moved.push({camera: camera, x: sprite.x, y: sprite.y});
			sprite.scaleX = sprite.scaleY = scale;
			sprite.x = centerX + (sprite.x - centerX) * scale;
			sprite.y = centerY + (sprite.y - centerY) * scale;
		}
	}

	function restoreCameras():Void
	{
		for (entry in moved)
		{
			var sprite = entry.camera.flashSprite;
			if (sprite == null)
				continue;
			sprite.scaleX = sprite.scaleY = 1;
			sprite.x = entry.x;
			sprite.y = entry.y;
		}
		moved.resize(0);
	}

	function onFrame(_:Event):Void
	{
		var now:Float = haxe.Timer.stamp();
		var step:Float = Math.min(now - lastTime, 0.05) * SPEED;
		lastTime = now;
		progress = target > progress ? Math.min(target, progress + step) : Math.max(target, progress - step);

		if (target == 0 && progress == 0)
			remove();
		else
			layout();
	}

	/** Se recalcula cada frame: aguanta giros y cambios de tamaño de pantalla. */
	function layout():Void
	{
		var width:Float = FlxG.stage.stageWidth;
		var height:Float = FlxG.stage.stageHeight;
		graphics.clear();
		graphics.beginFill(0x0A3D91);
		graphics.drawRect(0, 0, width, height);
		graphics.endFill();

		if (background != null)
		{
			var cover:Float = Math.max(width / image.width, height / image.height);
			background.scaleX = background.scaleY = cover;
			background.x = (width - image.width * cover) / 2;
			background.y = (height - image.height * cover) / 2;
		}

		var scale:Float = currentScale();
		var winWidth:Float = FlxG.scaleMode.gameSize.x * scale;
		var winHeight:Float = FlxG.scaleMode.gameSize.y * scale;
		var winX:Float = FlxG.game.x + (FlxG.scaleMode.gameSize.x - winWidth) / 2;
		var winY:Float = FlxG.game.y + (FlxG.scaleMode.gameSize.y - winHeight) / 2;
		var barHeight:Float = 34;
		var eased:Float = progress * progress * (3 - 2 * progress);

		frame.graphics.clear();
		frame.graphics.beginFill(0x000000, 0.35);
		frame.graphics.drawRect(winX + 10, winY - barHeight + 12, winWidth, winHeight + barHeight);
		frame.graphics.endFill();
		frame.graphics.beginFill(0xE8E8E8);
		frame.graphics.drawRect(winX - 3, winY - 3, winWidth + 6, winHeight + 6);
		frame.graphics.endFill();
		frame.graphics.beginFill(0x000000);
		frame.graphics.drawRect(winX, winY, winWidth, winHeight);
		frame.graphics.endFill();
		frame.alpha = eased;

		titleBar.graphics.clear();
		titleBar.graphics.beginFill(0xE8E8E8);
		titleBar.graphics.drawRect(winX - 3, winY - barHeight, winWidth + 6, barHeight);
		titleBar.graphics.endFill();
		for (i => color in [0xE04B4B, 0xE0B84B, 0x4BB35A])
		{
			titleBar.graphics.beginFill(color);
			titleBar.graphics.drawCircle(winX + winWidth - 20 - i * 26, winY - barHeight / 2, 9);
			titleBar.graphics.endFill();
		}
		titleBar.alpha = eased;
	}

	function remove():Void
	{
		removeEventListener(Event.ENTER_FRAME, onFrame);
		FlxG.signals.preUpdate.remove(restoreCameras);
		FlxG.signals.postUpdate.remove(shrinkCameras);
		restoreCameras();
		if (parent != null)
			parent.removeChild(this);
		instance = null;
	}
}
