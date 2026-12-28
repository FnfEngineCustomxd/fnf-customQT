package substates;

/** Teclado numérico secreto. Se abre dejando pulsado "KB Dodge" en Opciones. */
class CheatCodeSubState extends MusicBeatSubstate
{
	static final KEYS:Array<String> = ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'DEL', '0', 'X'];

	var cam:FlxCamera;
	var buttons:Array<FlxSprite> = [];
	var display:FlxText;
	var typed:String = '';

	override function create()
	{
		super.create();
		controls.isInSubstate = true;
		cam = new FlxCamera();
		cam.bgColor = 0xD0000000;
		FlxG.cameras.add(cam, false);
		cameras = [cam];

		display = new FlxText(0, 60, FlxG.width, '_ _ _', 64);
		display.setFormat(Paths.font('vcr.ttf'), 64, FlxColor.WHITE, CENTER);
		add(display);

		for (i => key in KEYS)
		{
			var x:Float = FlxG.width / 2 - 215 + (i % 3) * 150;
			var y:Float = 180 + Std.int(i / 3) * 125;
			var button = new FlxSprite(x, y).makeGraphic(130, 110, 0xFF3A2A55);
			buttons.push(button);
			add(button);
			var label = new FlxText(x, y + 30, 130, key, 40);
			label.setFormat(Paths.font('vcr.ttf'), 40, FlxColor.WHITE, CENTER);
			add(label);
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (controls.BACK)
		{
			close();
			return;
		}

		#if mobile
		for (touch in FlxG.touches.list)
			if (touch.justPressed)
				for (i => button in buttons)
					if (touch.overlaps(button, cam))
					{
						press(KEYS[i]);
						return;
					}
		#else
		if (FlxG.mouse.justPressed)
			for (i => button in buttons)
				if (FlxG.mouse.overlaps(button, cam))
				{
					press(KEYS[i]);
					return;
				}
		#end
	}

	function press(key:String)
	{
		if (key == 'X')
		{
			close();
			return;
		}

		FlxG.sound.play(Paths.sound('scrollMenu'));
		typed = key == 'DEL' ? typed.substr(0, typed.length - 1) : typed + key;
		var shown:Array<String> = [for (i in 0...3) i < typed.length ? typed.charAt(i) : '_'];
		display.text = shown.join(' ');

		if (typed.length < 3)
			return;

		if (typed == backend.Cheats.CODE)
		{
			ClientPrefs.data.cheatsUnlocked = true;
			ClientPrefs.saveSettings();
			FlxG.sound.play(Paths.sound('confirmMenu'));
			close();
		}
		else
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			typed = '';
			display.text = '_ _ _';
		}
	}

	override function destroy()
	{
		if (cam != null && FlxG.cameras.list.contains(cam))
			FlxG.cameras.remove(cam);
		super.destroy();
	}
}
