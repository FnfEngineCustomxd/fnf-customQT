package substates;

import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import objects.KBSkins;

/**
 * Editor de posición de las alertas O de las sierras KB.
 * Se arrastra desde cualquier parte de la pantalla, o se usan los botones / flechas.
 * SAVE (o ACCEPT) guarda; CANCEL (o BACK) deja la posición como estaba.
 * La vista de la sierra es un marcador: su posición real depende del boyfriend de cada canción.
 */
class KBPositionSubState extends MusicBeatSubstate
{
	var moveSaw:Bool;
	var preview:FlxSprite;
	var info:FlxText;
	var buttons:Array<{bg:FlxSprite, action:String}> = [];

	var startX:Float;
	var startY:Float;
	var freeAlert:Bool = false;
	var dragging:Bool = false;
	var lastX:Float = 0;
	var lastY:Float = 0;
	var holdTime:Float = 0;
	var wait:Int = 5; // ignora el toque que abrió el menú

	public function new(moveSaw:Bool)
	{
		super();
		this.moveSaw = moveSaw;
		startX = moveSaw ? ClientPrefs.data.kbSawX : ClientPrefs.data.kbAlertX;
		startY = moveSaw ? ClientPrefs.data.kbSawY : ClientPrefs.data.kbAlertY;
	}

	var uiCam:flixel.FlxCamera;
	var mouseWasVisible:Bool = false;

	override function create()
	{
		super.create();
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF101018));

		preview = new FlxSprite();
		if (moveSaw)
			makeSaw();
		else
			makeAlert();
		add(preview);

		info = makeText(0, 30, FlxG.width, 28);

		makeButton(130, FlxG.height - 210, 0xFF2040A0, 'UP');
		makeButton(30, FlxG.height - 140, 0xFF2040A0, 'LEFT');
		makeButton(230, FlxG.height - 140, 0xFF2040A0, 'RIGHT');
		makeButton(130, FlxG.height - 70, 0xFF2040A0, 'DOWN');
		makeButton(FlxG.width - 630, FlxG.height - 70, 0xFFB02020, 'RESET');
		makeButton(FlxG.width - 420, FlxG.height - 70, 0xFF606060, 'CANCEL');
		makeButton(FlxG.width - 210, FlxG.height - 70, 0xFF208030, 'SAVE');

		refresh();
		// Cámara propia por encima de todo: Opciones oculta funnyCam al abrir submenús
		uiCam = new flixel.FlxCamera();
		uiCam.bgColor.alpha = 0;
		FlxG.cameras.add(uiCam, false);
		cameras = [uiCam];
		mouseWasVisible = FlxG.mouse.visible;
		#if desktop
		FlxG.mouse.visible = true;
		#end
	}

	function makeAlert():Void
	{
		var custom = KBSkins.load(KBSkins.ALERT);
		freeAlert = custom != null && !KBSkins.isOriginalLayout(custom, KBSkins.ALERT);
		preview.frames = custom != null ? custom : Paths.getSparrowAtlas('hazard/qt-port/attack_alert_NEW');
		if (freeAlert)
		{
			KBSkins.addAlertAnims(preview, custom, ['1', '2', '3', '4', '5', '6']);
			preview.animation.play('1');
			preview.animation.pause();
			KBSkins.fit(preview, 450);
		}
		else if (preview.frames != null)
		{
			preview.scale.set(1.5, 1.5);
			preview.updateHitbox();
			preview.offset.set(0, 0);
			preview.animation.addByPrefix('1', 'kb_attack_animation_alert-single', 24, false);
			preview.animation.play('1');
			preview.animation.pause();
		}
		else
			preview.makeGraphic(250, 200, FlxColor.RED);
	}

	function makeSaw():Void
	{
		var custom = KBSkins.load(KBSkins.SAW);
		var graphic = Paths.image('hazard/Sawblade_4_Hits');
		if (custom != null)
		{
			preview.frames = custom;
			KBSkins.addSawAnims(preview, custom);
			preview.animation.play('fire');
			preview.animation.pause();
			KBSkins.fit(preview, 220);
		}
		else if (graphic != null)
		{
			preview.loadGraphic(graphic);
			preview.setGraphicSize(180, 180);
			preview.updateHitbox();
		}
		else
			preview.makeGraphic(180, 180, FlxColor.GRAY);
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
		var x:Float = moveSaw ? ClientPrefs.data.kbSawX : ClientPrefs.data.kbAlertX;
		var y:Float = moveSaw ? ClientPrefs.data.kbSawY : ClientPrefs.data.kbAlertY;

		if (moveSaw)
			preview.setPosition(FlxG.width * 0.65 + x, FlxG.height * 0.4 + y);
		else if (freeAlert)
			KBSkins.placeAlert(preview);
		else
			preview.setPosition(FlxG.width - 770 + x, 205 + y);

		info.text = (moveSaw ? 'MOVE SAWBLADES' : 'MOVE ALERTS') + '\nDrag anywhere or use the buttons.\nX: ${Std.int(x)}   Y: ${Std.int(y)}';
	}

	function setOffsets(x:Float, y:Float):Void
	{
		if (moveSaw)
		{
			ClientPrefs.data.kbSawX = x;
			ClientPrefs.data.kbSawY = y;
		}
		else
		{
			ClientPrefs.data.kbAlertX = x;
			ClientPrefs.data.kbAlertY = y;
		}
		refresh();
	}

	function move(dx:Float, dy:Float):Void
	{
		if (moveSaw)
			setOffsets(ClientPrefs.data.kbSawX + dx, ClientPrefs.data.kbSawY + dy);
		else
			setOffsets(ClientPrefs.data.kbAlertX + dx, ClientPrefs.data.kbAlertY + dy);
	}

	function exit(save:Bool):Void
	{
		if (!save)
			setOffsets(startX, startY);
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

		var action:String = null;
		if (pressed)
			for (button in buttons)
				if (p.x >= button.bg.x && p.x <= button.bg.x + button.bg.width && p.y >= button.bg.y && p.y <= button.bg.y + button.bg.height)
					action = button.action;

		if (!pressed)
		{
			dragging = false;
			holdTime = 0;
		}
		else if (dragging)
		{
			move(p.x - lastX, p.y - lastY);
			lastX = p.x;
			lastY = p.y;
		}
		else if (action != null)
		{
			// Un toque mueve 10 px; mantener pulsado repite
			holdTime += elapsed;
			var step:Float = justPressed ? 10 : (holdTime > 0.4 ? 300 * elapsed : 0);
			switch (action)
			{
				case 'LEFT': move(-step, 0);
				case 'RIGHT': move(step, 0);
				case 'UP': move(0, -step);
				case 'DOWN': move(0, step);
				case 'RESET': if (justPressed) setOffsets(0, 0);
				case 'CANCEL': if (justPressed) exit(false);
				case 'SAVE': if (justPressed) exit(true);
			}
		}
		else if (justPressed)
		{
			dragging = true;
			lastX = p.x;
			lastY = p.y;
		}
		p.put();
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
