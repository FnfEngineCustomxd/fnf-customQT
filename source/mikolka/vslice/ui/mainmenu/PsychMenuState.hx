package mikolka.vslice.ui.mainmenu;

import mikolka.vslice.freeplay.FreeplayState;
import states.FreeplayStatePsych;
import flixel.FlxBasic;
import flixel.effects.FlxFlicker;
import mikolka.vslice.ui.title.TitleState;
#if !LEGACY_PSYCH
#if MODS_ALLOWED
import states.ModsMenuState;
#end
import states.AchievementsMenuState;
import states.CreditsState;
import states.editors.MasterEditorMenu;
#else
import editors.MasterEditorMenu;
#end
import mikolka.compatibility.VsliceOptions;

/**
 * Menú principal de Psych clásico: todas las opciones en una columna centrada.
 */
@:access(mikolka.vslice.ui.MainMenuState)
class PsychMenuState extends FlxBasic
{
	static var curSelected:Int = 0;

	var names:Array<String> = [];
	var menuItems:FlxTypedGroup<FlxSprite>;
	var selectedSomethin:Bool = false;
	var host:MainMenuState;

	public function new(host:MainMenuState)
	{
		super();
		this.host = host;
		host.add(this);

		for (bg in [host.bg, host.magenta])
		{
			bg.scrollFactor.set();
			bg.updateHitbox();
			bg.screenCenter();
		}

		menuItems = new FlxTypedGroup<FlxSprite>();
		host.add(menuItems);

		// Una sola columna, como en las primeras versiones de Psych
		var list:Array<String> = [
			'story_mode', 'freeplay', #if MODS_ALLOWED 'mods', #end #if ACHIEVEMENTS_ALLOWED 'awards', #end 'credits', 'options'
		];
		var step:Float = Math.min(118, 690 / list.length);
		var top:Float = (FlxG.height - step * list.length) / 2;
		for (i in 0...list.length)
		{
			var item = addItem(list[i], 0);
			item.scale.set(0.75, 0.75);
			item.updateHitbox();
			item.setPosition((FlxG.width - item.width) / 2, top + step * i + (step - item.height) / 2);
		}

		if (curSelected >= menuItems.length)
			curSelected = 0;
		FlxG.camera.follow(null);
		FlxG.camera.scroll.set();
		FlxG.mouse.visible = !host.controls.mobileC;
		changeItem();

		#if TOUCH_CONTROLS_ALLOWED
		host.addTouchPad('UP_DOWN', 'A_B_C'); // C abre los editores
		#end
	}

	function addItem(name:String, y:Float):FlxSprite
	{
		var item = new FlxSprite(0, y);
		item.antialiasing = VsliceOptions.ANTIALIASING;
		item.frames = Paths.getSparrowAtlas('mainmenu/menu_' + name);
		item.animation.addByPrefix('idle', name + ' basic', 24);
		item.animation.addByPrefix('selected', name + ' white', 24);
		item.animation.play('idle');
		item.updateHitbox();
		item.scrollFactor.set();
		names.push(name);
		menuItems.add(item);
		return item;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (selectedSomethin)
			return;

		var controls = host.controls;
		if (controls.UI_UP_P)
			changeItem(-1);
		if (controls.UI_DOWN_P)
			changeItem(1);

		// Toque o clic directo sobre una opción
		var clicked:Bool = false;
		for (i in 0...menuItems.length)
		{
			if (!FlxG.mouse.overlaps(menuItems.members[i]))
				continue;
			if ((FlxG.mouse.justMoved || FlxG.mouse.justPressed) && i != curSelected)
				changeItem(i - curSelected);
			clicked = FlxG.mouse.justReleased && i == curSelected;
		}

		if (controls.BACK)
		{
			selectedSomethin = true;
			FlxG.mouse.visible = false;
			FlxG.sound.play(Paths.sound('cancelMenu'));
			MusicBeatState.switchState(new TitleState());
		}
		else if (controls.ACCEPT || clicked)
			confirm();
		else if (#if TOUCH_CONTROLS_ALLOWED host.touchPad.buttonC.justPressed || #end #if LEGACY_PSYCH FlxG.keys.anyJustPressed(ClientPrefs.keyBinds.get('debug_1')
			.filter(s -> s != -1)) #else controls.justPressed('debug_1') #end)
		{
			selectedSomethin = true;
			FlxG.mouse.visible = false;
			MusicBeatState.switchState(new MasterEditorMenu());
		}
	}

	function changeItem(change:Int = 0)
	{
		if (change != 0)
			FlxG.sound.play(Paths.sound('scrollMenu'));
		setAnim(curSelected, 'idle');
		curSelected = (curSelected + change + menuItems.length) % menuItems.length;
		setAnim(curSelected, 'selected');
	}

	// Mantiene el hitbox y solo centra la animación sobre la posición original
	function setAnim(i:Int, anim:String)
	{
		var item = menuItems.members[i];
		var midX = item.x + item.width / 2;
		var midY = item.y + item.height / 2;
		item.animation.play(anim);
		item.updateHitbox();
		item.setPosition(midX - item.width / 2, midY - item.height / 2);
	}

	function confirm()
	{
		selectedSomethin = true;
		FlxG.sound.play(Paths.sound('confirmMenu'));
		FlxTransitionableState.skipNextTransIn = false;
		FlxTransitionableState.skipNextTransOut = false;
		if (VsliceOptions.FLASHBANG)
			FlxFlicker.flicker(host.magenta, 1.1, 0.15, false);

		for (i in 0...menuItems.length)
			if (i != curSelected)
				FlxTween.tween(menuItems.members[i], {alpha: 0}, 0.4, {ease: FlxEase.quadOut});

		FlxFlicker.flicker(menuItems.members[curSelected], 1, 0.06, false, false, _ -> open(names[curSelected]));
	}

	function open(name:String)
	{
		FlxG.mouse.visible = false;
		switch (name)
		{
			case 'story_mode':
				MusicBeatState.switchState(new StoryMenuState());
			case 'freeplay':
				openFreeplay();
			#if MODS_ALLOWED
			case 'mods':
				MusicBeatState.switchState(new ModsMenuState());
			#end
			#if ACHIEVEMENTS_ALLOWED
			case 'awards':
				MusicBeatState.switchState(new AchievementsMenuState());
			#end
			case 'credits':
				MusicBeatState.switchState(new CreditsState());
			case 'options':
				host.goToOptions();
		}
	}

	function openFreeplay()
	{
		if (ClientPrefs.data.oldFreeplay || !FreeplayState.available())
		{
			MusicBeatState.switchState(new FreeplayStatePsych());
			return;
		}
		host.persistentDraw = true;
		host.persistentUpdate = false;
		// El Freeplay V-Slice tiene su propia transición
		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;
		host.openSubState(new FreeplayState());
		host.subStateOpened.addOnce(_ ->
		{
			for (item in menuItems.members)
			{
				item.alpha = 1;
				item.visible = true;
			}
			selectedSomethin = false;
		});
	}
}
