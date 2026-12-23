package substates;

import flixel.math.FlxPoint;

/** Mueve el contador de FPS y cambia su tamaño. Arrastra o usa los botones. */
class FPSEditSubState extends MusicBeatSubstate
{
	var info:FlxText;
	var buttons:Array<{bg:FlxSprite, action:String}> = [];
	var uiCam:flixel.FlxCamera;
	var mouseWasVisible:Bool = false;

	var startX:Float;
	var startY:Float;
	var startScale:Float;
	var dragging:Bool = false;
	var lastX:Float = 0;
	var lastY:Float = 0;
	var wait:Int = 5; // ignora el toque que abrió el menú

	override function create()
	{
		super.create();
		startX = ClientPrefs.data.fpsX;
		startY = ClientPrefs.data.fpsY;
		startScale = ClientPrefs.data.fpsScale;

		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF101018));
		info = makeText(0, FlxG.height * 0.4, FlxG.width, 28);

		makeButton(30, FlxG.height - 140, 0xFF7040A0, 'SIZE -');
		makeButton(230, FlxG.height - 140, 0xFF7040A0, 'SIZE +');
		makeButton(FlxG.width - 630, FlxG.height - 70, 0xFFB02020, 'RESET');
		makeButton(FlxG.width - 420, FlxG.height - 70, 0xFF606060, 'CANCEL');
		makeButton(FlxG.width - 210, FlxG.height - 70, 0xFF208030, 'SAVE');
		refresh();

		uiCam = new flixel.FlxCamera();
		uiCam.bgColor.alpha = 0;
		FlxG.cameras.add(uiCam, false);
		cameras = [uiCam];
		mouseWasVisible = FlxG.mouse.visible;
		#if desktop
		FlxG.mouse.visible = true;
		#end
	}

	function makeText(x:Float, y:Float, width:Float, size:Int):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER);
		add(text);
		return text;
	}

	function makeButton(x:Float, y:Float, color:FlxColor, label:String):Void
	{
		var bg:FlxSprite = new FlxSprite(x, y).makeGraphic(190, 60, color);
		add(bg);
		makeText(x, y + 17, 190, 24).text = label;
		buttons.push({bg: bg, action: label});
	}

	function refresh():Void
	{
		var data = ClientPrefs.data;
		data.fpsX = FlxMath.bound(data.fpsX, 0, FlxG.stage.stageWidth - 60);
		data.fpsY = FlxMath.bound(data.fpsY, 0, FlxG.stage.stageHeight - 30);
		data.fpsScale = FlxMath.roundDecimal(FlxMath.bound(data.fpsScale, 0.5, 3), 1);
		info.text = 'MOVE FPS COUNTER\nDrag anywhere. Size: ${data.fpsScale}x'
			+ (data.showFPSOpacity == 0 ? '\nThe counter is hidden: turn on "FPS Counter" to see it.' : '');
	}

	function exit(save:Bool):Void
	{
		if (!save)
		{
			ClientPrefs.data.fpsX = startX;
			ClientPrefs.data.fpsY = startY;
			ClientPrefs.data.fpsScale = startScale;
		}
		ClientPrefs.saveSettings();
		FlxG.sound.play(Paths.sound(save ? 'confirmMenu' : 'cancelMenu'));
		close();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (wait > 0)
		{
			wait--;
			return;
		}
		if (controls.BACK)
		{
			exit(false);
			return;
		}
		if (controls.ACCEPT)
		{
			exit(true);
			return;
		}
		var data = ClientPrefs.data;
		if (controls.UI_LEFT_P || controls.UI_RIGHT_P || controls.UI_UP_P || controls.UI_DOWN_P)
		{
			if (controls.UI_LEFT_P) data.fpsX -= 10;
			if (controls.UI_RIGHT_P) data.fpsX += 10;
			if (controls.UI_UP_P) data.fpsY -= 10;
			if (controls.UI_DOWN_P) data.fpsY += 10;
			refresh();
		}

		var justPressed:Bool = FlxG.mouse.justPressed;
		var pressed:Bool = FlxG.mouse.pressed;
		var p:FlxPoint = FlxG.mouse.getScreenPosition(uiCam);
		#if FLX_TOUCH
		for (touch in FlxG.touches.list)
			if (touch.pressed)
			{
				justPressed = touch.justPressed;
				pressed = true;
				touch.getScreenPosition(uiCam, p);
				break;
			}
		#end

		var action:String = null;
		if (justPressed)
			for (button in buttons)
				if (p.x >= button.bg.x && p.x <= button.bg.x + button.bg.width && p.y >= button.bg.y && p.y <= button.bg.y + button.bg.height)
					action = button.action;

		if (!pressed)
			dragging = false;
		else if (dragging)
		{
			// El contador está en píxeles de la ventana, no del juego
			data.fpsX += (p.x - lastX) * FlxG.scaleMode.scale.x;
			data.fpsY += (p.y - lastY) * FlxG.scaleMode.scale.y;
			lastX = p.x;
			lastY = p.y;
			refresh();
		}
		else if (justPressed && action == null)
		{
			dragging = true;
			lastX = p.x;
			lastY = p.y;
		}
		p.put();

		switch (action)
		{
			case 'SIZE -':
				data.fpsScale -= 0.1;
				refresh();
			case 'SIZE +':
				data.fpsScale += 0.1;
				refresh();
			case 'RESET':
				data.fpsX = 10;
				data.fpsY = 10;
				data.fpsScale = 1;
				refresh();
			case 'CANCEL':
				exit(false);
			case 'SAVE':
				exit(true);
		}
	}

	override function destroy()
	{
		super.destroy();
		if (uiCam != null)
		{
			FlxG.mouse.visible = mouseWasVisible;
			FlxG.cameras.remove(uiCam);
			uiCam = null;
		}
	}
}
