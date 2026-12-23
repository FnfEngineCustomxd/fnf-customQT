package objects;

import flixel.FlxCamera;
import substates.GameOverSubstate;

/**
 * Extras del Game Over: la sierra de muerte (port de SawKillByFrisk.lua)
 * y el texto que dice por qué moriste.
 */
class KBDeathScreen
{
	public static inline var SAW:String = 'You die by a Sawblade (Space or Touch to Dodge)';
	static inline var UNKNOWN:String = 'You die by running out of Health';

	var sub:GameOverSubstate;
	var cam:FlxCamera;
	var reason:String;
	var ohShit:FlxText;
	var label:FlxText;

	public function new(sub:GameOverSubstate)
	{
		this.sub = sub;
		var game = PlayState.instance;
		reason = game.deathReason != null ? game.deathReason : UNKNOWN;

		cam = new FlxCamera();
		cam.bgColor.alpha = 0;
		FlxG.cameras.add(cam, false);

		if (reason == SAW && ClientPrefs.data.kbSawVisible)
			makeSawKill();
	}

	function makeSawKill():Void
	{
		FlxG.sound.play(Paths.sound('fnf_loss_sfx'), 1);

		var custom = KBSkins.load(KBSkins.SAW);
		if (custom != null)
		{
			var test:FlxSprite = new FlxSprite();
			test.frames = custom;
			KBSkins.addSawAnims(test, custom);
			if (test.animation.getByName('kill') == null)
				custom = null;
		}
		var path:String = Paths.fileExists('images/sawkillanimation2.png', openfl.utils.AssetType.IMAGE) ? 'sawkillanimation2' : 'hazard/qt-port/sawkillanimation2';
		var frames = custom != null ? custom : Paths.getSparrowAtlas(path);
		if (frames == null)
			return;

		var saw:FlxSprite = new FlxSprite();
		saw.frames = frames;
		saw.antialiasing = ClientPrefs.data.antialiasing;
		saw.cameras = [cam];
		if (custom != null)
			KBSkins.addSawAnims(saw, custom);
		else
			saw.animation.addByPrefix('kill', 'kb_attack_animation_kill_moving', 24, true);
		if (saw.animation.getByName('kill') != null)
			saw.animation.getByName('kill').looped = true;

		// Como en el Lua, la animación ya está puesta antes de escalar: el tamaño
		// sale del frame de 'kill' y no del primer frame de la hoja
		saw.animation.play('kill', true);

		// Mismo tamaño y posición que en el Lua
		if (custom != null && !KBSkins.isOriginalLayout(custom, KBSkins.SAW))
		{
			KBSkins.fit(saw, 700);
			saw.screenCenter();
		}
		else
		{
			saw.scale.set(0.75, 0.75);
			saw.updateHitbox();
			saw.setPosition(FlxG.width / 2 - saw.width / 2 - 480, FlxG.height / 2 - saw.height / 2 + 40);
		}
		sub.add(saw);

		ohShit = makeText(500, 48, 'OH SHIT!');
		ohShit.screenCenter(X);
		ohShit.y = Math.max(20, saw.y - 115);
	}

	function makeText(width:Float, size:Int, content:String):FlxText
	{
		var text:FlxText = new FlxText(0, 0, width, content, size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		text.borderSize = 3;
		text.antialiasing = ClientPrefs.data.antialiasing;
		text.cameras = [cam];
		sub.add(text);
		return text;
	}

	/** Se llama cuando empieza la música del Game Over. */
	public function showReason():Void
	{
		if (label != null)
			return;
		label = makeText(FlxG.width * 0.7, 32, reason);

		// Arriba de BF: pasa su posición del mundo a la pantalla, sin salirse
		var bf = sub.boyfriend;
		var world = FlxG.camera;
		var mid = bf.getGraphicMidpoint();
		var screenX:Float = (mid.x - world.scroll.x - world.width / 2) * world.zoom + FlxG.width / 2;
		var screenTop:Float = (bf.y - bf.offset.y - world.scroll.y - world.height / 2) * world.zoom + FlxG.height / 2;
		mid.put();

		label.x = FlxMath.bound(screenX - label.width / 2, 10, FlxG.width - label.width - 10);
		var targetY:Float = FlxMath.bound(screenTop - label.height - 20, 30, FlxG.height * 0.6);
		// Si choca con "OH SHIT!", baja el texto para que se lean los dos
		if (ohShit != null && targetY < ohShit.y + ohShit.height + 10 && targetY + label.height > ohShit.y - 10)
			targetY = ohShit.y + ohShit.height + 10;
		label.y = targetY + 30;
		label.alpha = 0;
		FlxTween.tween(label, {alpha: 1, y: targetY}, 2.5, {ease: FlxEase.quadOut});
	}

	public function destroy():Void
	{
		if (cam != null)
			FlxG.cameras.remove(cam);
		cam = null;
	}
}
