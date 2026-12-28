package objects;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import backend.ClientPrefs;

/** Barra de vida de KB: cada golpe bloquea para siempre una parte de la barra. */
class KBHealthBar
{
	static inline var BAR_WIDTH:Float = 601;
	static inline var BAR_HEIGHT:Int = 19;
	// Valores para el límite de 4 golpes; con otros límites se escalan.
	static inline var HP_STEP:Float = 0.51125;
	static inline var HIT_DAMAGE:Float = 0.265;

	/** Piso de vida (escala 0..2): por debajo de esto se muere. */
	public var maxHP(default, null):Float = 0;

	var game:PlayState;
	var sprite:FlxSprite;
	var graphic:FlxGraphic;

	public function new(game:PlayState)
	{
		this.game = game;
		// Optimización extrema: la vida de KB sigue funcionando, pero sin dibujarse
		if (ClientPrefs.data.extremeOptimization)
			return;
		graphic = Paths.image('healthBar-KB');
		if (graphic == null)
			return;
		sprite = new FlxSprite();
		sprite.antialiasing = ClientPrefs.data.antialiasing;
		sprite.cameras = [game.camHUD];
		sprite.angle = 180;
		sprite.visible = false;

		var idx:Int = game.uiGroup.members.indexOf(game.healthBar);
		if (idx >= 0)
			game.uiGroup.insert(idx + 1, sprite);
		else
			game.uiGroup.add(sprite);
	}

	/** Aplica un golpe. Devuelve true si BF sobrevive. */
	public function hit(limit:Int):Bool
	{
		var k:Float = 4 / limit;
		game.health -= HIT_DAMAGE * k;
		maxHP = Math.min(2, maxHP + HP_STEP * k);
		refresh();
		return game.health >= maxHP;
	}

	public function update():Void
	{
		if (sprite != null)
		{
			sprite.x = game.healthBar.x + (BAR_WIDTH - (BAR_WIDTH * (maxHP / 2)));
			sprite.y = game.healthBar.y;
		}
		if (maxHP > 0 && game.health < maxHP && !game.practiceMode && !backend.Cheats.infiniteHealth())
		{
			var reason:String = game.deathReason; // la causa es el golpe que bajó la vida
			game.health = 0;
			game.deathReason = reason;
		}
	}

	function refresh():Void
	{
		if (sprite == null)
			return;
		sprite.visible = maxHP > 0;
		if (!sprite.visible)
			return;
		var w:Int = Std.int(Math.max(1, Math.min(BAR_WIDTH * (maxHP / 2), graphic.width)));
		var h:Int = Std.int(Math.max(1, Math.min(BAR_HEIGHT, graphic.height)));
		sprite.loadGraphic(graphic, true, w, h);
	}
}
