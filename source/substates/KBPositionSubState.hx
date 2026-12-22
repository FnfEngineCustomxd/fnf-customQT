package substates;

import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
 * Editor de posiciones de las alertas y sierras KB: se arrastran con el dedo o el ratón.
 * Con teclado: flechas mueven el elemento elegido y ACCEPT cambia de elemento.
 * La vista de la sierra es un marcador: su posición real depende del boyfriend de cada canción.
 */
class KBPositionSubState extends MusicBeatSubstate
{
	var alert:FlxSprite;
	var saw:FlxSprite;
	var resetButton:FlxSprite;
	var saveButton:FlxSprite;
	var info:FlxText;

	var sawSelected:Bool = false;
	var dragging:Bool = false;
	var lastX:Float = 0;
	var lastY:Float = 0;

	override function create()
	{
		super.create();

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF101018);
		add(bg);

		// Misma posición base que KBDodge
		alert = new FlxSprite(FlxG.width - 770, 205);
		alert.frames = Paths.getSparrowAtlas('hazard/qt-port/attack_alert_NEW');
		if (alert.frames != null)
		{
			alert.scale.set(1.5, 1.5);
			alert.updateHitbox();
			alert.offset.set(0, 0);
			alert.animation.addByPrefix('1', 'kb_attack_animation_alert-single', 24, false);
			alert.animation.play('1');
			alert.animation.pause();
		}
		else
			alert.makeGraphic(250, 200, FlxColor.RED);
		add(alert);

		saw = new FlxSprite();
		var graphic = Paths.image('hazard/Sawblade_4_Hits');
		if (graphic != null)
		{
			saw.loadGraphic(graphic);
			saw.setGraphicSize(180, 180);
			saw.updateHitbox();
		}
		else
			saw.makeGraphic(180, 180, FlxColor.GRAY);
		add(saw);

		info = makeText(0, 30, FlxG.width, 28);
		add(info);

		resetButton = makeButton(30, FlxG.height - 90, 0xFFB02020, 'RESET');
		saveButton = makeButton(FlxG.width - 250, FlxG.height - 90, 0xFF208030, 'SAVE & EXIT');

		refresh();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
	}

	function makeText(x:Float, y:Float, width:Float, size:Int):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER);
		return text;
	}

	function makeButton(x:Float, y:Float, color:FlxColor, label:String):FlxSprite
	{
		var button:FlxSprite = new FlxSprite(x, y).makeGraphic(220, 60, color);
		add(button);
		var text:FlxText = makeText(x, y + 17, 220, 24);
		text.text = label;
		add(text);
		return button;
	}

	function refresh():Void
	{
		alert.setPosition(FlxG.width - 770 + ClientPrefs.data.kbAlertX, 205 + ClientPrefs.data.kbAlertY);
		saw.setPosition(FlxG.width * 0.65 + ClientPrefs.data.kbSawX, FlxG.height * 0.55 + ClientPrefs.data.kbSawY);
		alert.alpha = sawSelected ? 0.5 : 1;
		saw.alpha = sawSelected ? 1 : 0.5;
		info.text = 'Drag the alert or the sawblade\n'
			+ 'Alert: ${Std.int(ClientPrefs.data.kbAlertX)}, ${Std.int(ClientPrefs.data.kbAlertY)}'
			+ '   Saw: ${Std.int(ClientPrefs.data.kbSawX)}, ${Std.int(ClientPrefs.data.kbSawY)}';
	}

	function move(dx:Float, dy:Float):Void
	{
		if (sawSelected)
		{
			ClientPrefs.data.kbSawX += dx;
			ClientPrefs.data.kbSawY += dy;
		}
		else
		{
			ClientPrefs.data.kbAlertX += dx;
			ClientPrefs.data.kbAlertY += dy;
		}
		refresh();
	}

	function inside(sprite:FlxSprite, p:FlxPoint):Bool
	{
		// Área dibujada: el escalado crece desde el centro
		var w:Float = sprite.frameWidth * sprite.scale.x;
		var h:Float = sprite.frameHeight * sprite.scale.y;
		var left:Float = sprite.x - sprite.offset.x + sprite.origin.x * (1 - sprite.scale.x);
		var top:Float = sprite.y - sprite.offset.y + sprite.origin.y * (1 - sprite.scale.y);
		return p.x >= left && p.x <= left + w && p.y >= top && p.y <= top + h;
	}

	function exit():Void
	{
		ClientPrefs.saveSettings();
		FlxG.sound.play(Paths.sound('cancelMenu'));
		close();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (controls.BACK)
		{
			exit();
			return;
		}
		if (controls.ACCEPT && FlxG.keys.justPressed.ENTER)
		{
			sawSelected = !sawSelected;
			refresh();
		}
		if (controls.UI_LEFT_P)
			move(-10, 0);
		if (controls.UI_RIGHT_P)
			move(10, 0);
		if (controls.UI_UP_P)
			move(0, -10);
		if (controls.UI_DOWN_P)
			move(0, 10);

		var justPressed:Bool = FlxG.mouse.justPressed;
		var pressed:Bool = FlxG.mouse.pressed;
		var p:FlxPoint = FlxG.mouse.getScreenPosition(camera);
		#if FLX_TOUCH
		for (touch in FlxG.touches.list)
			if (touch.pressed)
			{
				justPressed = touch.justPressed;
				pressed = true;
				touch.getScreenPosition(camera, p);
				break;
			}
		#end

		if (justPressed)
		{
			if (inside(saveButton, p))
				exit();
			else if (inside(resetButton, p))
			{
				ClientPrefs.data.kbAlertX = ClientPrefs.data.kbAlertY = 0;
				ClientPrefs.data.kbSawX = ClientPrefs.data.kbSawY = 0;
				dragging = false;
				refresh();
			}
			else if (inside(saw, p) || inside(alert, p))
			{
				sawSelected = inside(saw, p);
				dragging = true;
				lastX = p.x;
				lastY = p.y;
				refresh();
			}
		}
		else if (!pressed)
			dragging = false;
		else if (dragging)
		{
			move(p.x - lastX, p.y - lastY);
			lastX = p.x;
			lastY = p.y;
		}
		p.put();
	}
}
