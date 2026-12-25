package objects;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import backend.ClientPrefs;
import backend.Paths;
import states.PlayState;

// Script original by Santuu_144 (Perroh Modifiqued), porteado al source
class CustomRating extends FlxSpriteGroup
{
	static inline var PIXEL_SCALE:Float = 6;
	static inline var RATING_BOUNCE:Float = 1.14;
	static inline var COMBO_BOUNCE:Float = 1.06;
	static inline var HIDE_DELAY:Float = 0.68;
	static inline var NUZZUS_RATING_SCALE:Float = 2.2;
	static inline var NUZZUS_COMBO_SCALE:Float = 2;
	static inline var NUZZUS_SEPARATION:Float = 15;

	var game:PlayState;
	var nuzzus:Bool;
	var fadeTween:FlxTween;
	var fadeTimer:FlxTimer = new FlxTimer();
	// Gráficos ya resueltos: evita buscar la ruta en Paths en cada nota
	var graphics:Map<String, flixel.graphics.FlxGraphic> = [];

	public function new(game:PlayState)
	{
		super();
		this.game = game;

		var song:String = PlayState.SONG.song.toLowerCase();
		nuzzus = (song == 'sussus-nuzzus' || song == 'sussus nuzzus');

		scrollFactor.set();
		cameras = [game.camHUD];

		// Oculta los ratings originales
		game.showRating = false;
		game.showCombo = false;
		game.showComboNum = false;

		// Precarga para evitar tirones al jugar
		for (name in ['epic', 'sick', 'good', 'bad', 'shit', 'miss'])
			getGraphic(name);
		for (i in 0...10)
			getGraphic('num$i');
	}

	function getGraphic(name:String):flixel.graphics.FlxGraphic
	{
		var graphic = graphics.get(name);
		if (graphic == null)
		{
			graphic = Paths.image(imagePath(name));
			// Sin imagen de miss se dibuja una, para no dejar la del rating anterior
			if (graphic == null && name == 'miss')
				graphic = makeMissGraphic();
			graphics.set(name, graphic);
		}
		return graphic;
	}

	var missGraphic:flixel.graphics.FlxGraphic;

	function makeMissGraphic():flixel.graphics.FlxGraphic
	{
		// El rating se escala después, así que la fuente compensa esa escala
		var size:Float = nuzzus ? NUZZUS_RATING_SCALE : (PlayState.isPixelStage ? PIXEL_SCALE * 0.48 : 0.49);
		var text = new flixel.text.FlxText(0, 0, 0, 'MISS', Std.int(64 / size));
		text.setFormat(Paths.font('vcr.ttf'), Std.int(64 / size), 0xFFFF4040, CENTER,
			flixel.text.FlxText.FlxTextBorderStyle.OUTLINE, 0xFF000000);
		text.borderSize = Math.max(1, 5 / size);
		text.drawFrame(true);
		missGraphic = flixel.graphics.FlxGraphic.fromBitmapData(text.pixels.clone(), true);
		missGraphic.destroyOnNoUse = false;
		text.destroy();
		return missGraphic;
	}

	public function hit(rating:String)
		show(rating);

	public function miss()
		show('miss');

	function show(rating:String)
	{
		if (fadeTween != null) fadeTween.cancel();
		fadeTimer.cancel();
		wipe();
		alpha = 1;

		if (!ClientPrefs.data.hideHud && ClientPrefs.data.popUpRating)
		{
			displayRating(rating);
			displayCombo(game.combo);
		}

		fadeTimer.start(HIDE_DELAY, function(_) {
			fadeTween = FlxTween.tween(this, {alpha: 0}, 0.2);
		});
	}

	// Los sprites se reutilizan: no se crean ni destruyen en cada nota
	function wipe()
	{
		for (spr in members)
		{
			FlxTween.cancelTweensOf(spr.scale);
			spr.visible = false;
		}
	}

	function getSprite(index:Int, graphic:String):FlxSprite
	{
		var spr:FlxSprite = members[index];
		if (spr == null)
		{
			spr = new FlxSprite();
			add(spr);
		}
		var image = getGraphic(graphic);
		spr.visible = image != null;
		if (image != null)
			spr.loadGraphic(image);
		return spr;
	}

	function baseY():Float
	{
		if (ClientPrefs.data.downScroll) return game.healthBar.y + 100;
		return FlxG.height * (ClientPrefs.data.middleScroll ? 0.25 : 0.12);
	}

	function imagePath(name:String):String
	{
		if (nuzzus) return 'nuzzusUI/$name-nuzzus';
		if (PlayState.isPixelStage) return 'pixelUI/$name-pixel';
		return name;
	}

	function setup(spr:FlxSprite, size:Float)
	{
		spr.setGraphicSize(Std.int(spr.width * size));
		spr.antialiasing = !nuzzus && !PlayState.isPixelStage && ClientPrefs.data.antialiasing;
		spr.updateHitbox();
	}

	function bounce(spr:FlxSprite, scale:Float, force:Float)
	{
		if (ClientPrefs.data.optSimpleRating)
		{
			spr.scale.set(scale, scale);
			return;
		}
		spr.scale.set(scale * force, scale * force);
		FlxTween.tween(spr.scale, {x: scale, y: scale}, 0.3, {ease: FlxEase.circOut});
	}

	function displayRating(rating:String)
	{
		var spr:FlxSprite = getSprite(0, rating);
		spr.setPosition(FlxG.width * 0.498, baseY());

		var size:Float = nuzzus ? NUZZUS_RATING_SCALE : (PlayState.isPixelStage ? PIXEL_SCALE * 0.48 : 0.49);
		setup(spr, size);
		spr.x -= spr.width * 0.5;
		spr.y -= spr.height * 0.5;

		var scale:Float = nuzzus ? NUZZUS_RATING_SCALE : (PlayState.isPixelStage ? PIXEL_SCALE * 0.5 : 0.49);
		bounce(spr, scale, RATING_BOUNCE);
	}

	function displayCombo(combo:Int)
	{
		var digits:String = Std.string(Std.int(Math.max(combo, 0)));
		while (digits.length < 3)
			digits = '0' + digits;
		var separation:Float = nuzzus ? NUZZUS_SEPARATION : (PlayState.isPixelStage ? 27 : 30);
		var scale:Float = nuzzus ? NUZZUS_COMBO_SCALE : (PlayState.isPixelStage ? PIXEL_SCALE * 0.5 : 0.40);

		for (i in 0...digits.length)
		{
			// De derecha a izquierda, como en el script
			var num:String = digits.charAt(digits.length - 1 - i);
			var spr:FlxSprite = getSprite(i + 1, 'num$num');
			spr.setPosition(FlxG.width * 0.574 - separation * (i + 1) - 65, baseY() + 30);
			setup(spr, scale);
			bounce(spr, scale, COMBO_BOUNCE);
		}
	}

	override function destroy()
	{
		fadeTimer.cancel();
		if (fadeTween != null) fadeTween.cancel();
		super.destroy();
		if (missGraphic != null)
		{
			FlxG.bitmap.remove(missGraphic);
			missGraphic = null;
		}
	}
}
