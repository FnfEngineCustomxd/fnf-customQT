package options;

import mikolka.funkin.custom.mobile.MobileScaleMode;
import mikolka.vslice.components.crash.UserErrorSubstate;
import backend.StageData;
import flixel.FlxObject;

class OptionsState extends MusicBeatState
{
	var options:Array<String> = [
		'Note Colors',
		'Controls',
		'Adjust Delay and Combo',
		'Graphics',
		'Optimization',
		'Visuals',
		'Gameplay',
		'KB Dodge',
		'Engine Assets',
		'Engine Scripts',
		'Others',
		'P-Slice Options',
		'V-Slice Options',
		#if TRANSLATIONS_ALLOWED  'Language', #end
		#if (TOUCH_CONTROLS_ALLOWED || mobile)'Mobile Options' #end
	];
	private var grpOptions:FlxTypedGroup<Alphabet>;
	private static var curSelected:Int = 0;
	private static var curSelectedPartial:Float = 0;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;
	var exiting:Bool = false;

	private var mainCam:FlxCamera;
	public static var funnyCam:FlxCamera;
	private var camFollow:FlxObject;
	private var camFollowPos:FlxObject;

	function openSelectedSubstate(label:String) {
		if (label != "Adjust Delay and Combo")
			ClientPrefs.toggleVolumeKeys(true);

		if (label != "Adjust Delay and Combo")
			funnyCam.visible = persistentUpdate = false;

		switch(label)
		{
			case 'Note Colors':
				openSubState(new options.NotesColorSubState());
			case 'Controls':
				if (controls.mobileC)
				{
					funnyCam.visible = persistentUpdate = true;
					UserErrorSubstate.makeMessage("Unsupported controls", 
					"You don't need to go there on mobile!\n\nIf you wish to go there anyway\nSet 'Mobile Controls Opacity' to 0%");
				}
				else
					openSubState(new options.ControlsSubState());
			case 'Optimization':
				openSubState(new options.OptimizationSubState());
			case 'Graphics':
				openSubState(new options.GraphicsSettingsSubState());
			case 'Visuals':
				openSubState(new options.VisualsSettingsSubState());
			case 'Gameplay':
				openSubState(new options.GameplaySettingsSubState());
			case 'Engine Scripts':
				openSubState(new options.EngineScriptsSubState());
			case 'Engine Assets':
				openSubState(new options.EngineAssetsSubState());
			case 'Others':
				openSubState(new options.OtherSettingsSubState());
			case 'Cheats':
				openSubState(new options.CheatsSubState());
			case 'KB Dodge':
				openSubState(new options.KBDodgeSettingsSubState());
			case 'Adjust Delay and Combo':
				MusicBeatState.switchState(new options.NoteOffsetState());
			case 'P-Slice Options':
				openSubState(new PSliceSubState());
			case 'V-Slice Options':
				openSubState(new VSliceSubState());
			#if (TOUCH_CONTROLS_ALLOWED || mobile)
			case 'Mobile Options':
				openSubState(new mobile.options.MobileOptionsSubState());
			#end
			#if TRANSLATIONS_ALLOWED
			case 'Language':
				openSubState(new options.LanguageSubState());
			#end
		}
	}

	override function create()
	{
		mainCam = initPsychCamera();
		funnyCam = new FlxCamera();
		funnyCam.bgColor.alpha = 0;
		FlxG.cameras.add(funnyCam, false);

		camFollow = new FlxObject(0, 0, 1, 1);
		camFollowPos = new FlxObject(0, 0, 1, 1);
		add(camFollow);
		add(camFollowPos);
		FlxG.cameras.list[FlxG.cameras.list.indexOf(funnyCam)].follow(camFollowPos);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = 0xFFea71fd;
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.updateHitbox();

		bg.screenCenter();
		add(bg);

		if (ClientPrefs.data.cheatsUnlocked)
			options.insert(options.indexOf('KB Dodge') + 1, 'Cheats');
		// En el menú principal de opciones el 0 es parte del código, no "silenciar"
		ClientPrefs.toggleVolumeKeys(false);

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		for (num => option in options)
		{
			var optionText:Alphabet = new Alphabet(0, 0, Language.getPhrase('options_$option', option), true);
			optionText.screenCenter();
			optionText.x -= MobileScaleMode.gameCutoutSize.x / 2;
			optionText.y += (92 * (num - (options.length / 2))) + 45;
			optionText.cameras = [funnyCam];
			grpOptions.add(optionText);
		}

		changeSelection(0,true);
		ClientPrefs.saveSettings();

		// Precarga para que el primer submenú no tenga que cargarlo al abrirse
		Paths.getSparrowAtlas('checkboxanim');

		#if TOUCH_CONTROLS_ALLOWED
		addTouchPad('UP_DOWN', 'A_B');

		var button = new TouchZone(90,270,FlxG.width,100,FlxColor.PURPLE);
		
		var scroll = new ScrollableObject(-0.01,100,0,FlxG.width-200,FlxG.height,button);
		scroll.onPartialScroll.add(delta -> changeSelection(delta,false));
		// scroll.onFullScroll.add(delta -> {
		// 	FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		// });
        scroll.onFullScrollSnap.add(() ->changeSelection(0,true));
		scroll.onTap.add(() ->{
			openSelectedSubstate(options[curSelected]);
		});
		add(scroll);
		add(button);
		#end
		
		super.create();
	}

	override function closeSubState()
	{
		super.closeSubState();
		ClientPrefs.saveSettings();
		ClientPrefs.toggleVolumeKeys(false);
		holdTime = 0;
		typed = '';
		// Recién desbloqueado: se recarga el menú para que salga "Cheats"
		if (ClientPrefs.data.cheatsUnlocked && options.indexOf('Cheats') < 0)
			MusicBeatState.resetState();
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end
		controls.isInSubstate = false;
		persistentUpdate = funnyCam.visible = true;
		
		#if TOUCH_CONTROLS_ALLOWED
		removeTouchPad();
		addTouchPad('UP_DOWN', 'A_B');
		#end
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		if(exiting) return;
		if (subState == null && !ClientPrefs.data.cheatsUnlocked && checkSecret(elapsed)) return;

		if (controls.UI_UP_P){
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(-1,true);
		}
		if (controls.UI_DOWN_P){
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(1,true);
		}

		var lerpVal:Float = Math.max(0, Math.min(1, elapsed * 7.5));
		camFollowPos.setPosition(635, FlxMath.lerp(camFollowPos.y, camFollow.y, lerpVal));


		if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			exiting = false;
			if(onPlayState)
			{
				StageData.loadDirectory(PlayState.SONG);
				LoadingState.loadAndSwitchState(new PlayState());
				FlxG.sound.music.volume = 0;
			}
			else MusicBeatState.switchState(new MainMenuState());
		}
		else if (controls.ACCEPT) openSelectedSubstate(options[curSelected]);
	}
	
	var typed:String = '';
	var typedIdle:Float = 0;
	var holdTime:Float = 0;
	var holdY:Float = 0;

	/** PC: escribir 404. Táctil: dejar pulsado "KB Dodge" 8 segundos para abrir el teclado. */
	function checkSecret(elapsed:Float):Bool
	{
		typedIdle += elapsed;
		if (typedIdle > 2)
			typed = '';
		var digit:String = null;
		if (FlxG.keys.anyJustPressed([FOUR, NUMPADFOUR]))
			digit = '4';
		else if (FlxG.keys.anyJustPressed([ZERO, NUMPADZERO]))
			digit = '0';
		else if (FlxG.keys.justPressed.ANY)
			typed = '';

		if (digit != null)
		{
			typedIdle = 0;
			typed += digit;
			if (typed.endsWith(backend.Cheats.CODE))
			{
				ClientPrefs.data.cheatsUnlocked = true;
				ClientPrefs.saveSettings();
				FlxG.sound.play(Paths.sound('confirmMenu'));
				MusicBeatState.resetState();
				exiting = true;
				return true;
			}
		}

		var item = grpOptions.members[options.indexOf('KB Dodge')];
		var held:Bool = false;
		var y:Float = 0;
		#if mobile
		for (touch in FlxG.touches.list)
			if (touch.pressed && touch.overlaps(item, funnyCam))
			{
				held = true;
				y = touch.viewY;
			}
		#else
		if (FlxG.mouse.pressed && FlxG.mouse.overlaps(item, funnyCam))
		{
			held = true;
			y = FlxG.mouse.viewY;
		}
		#end

		// Arrastrar la lista no cuenta como mantener pulsado
		if (!held || (holdTime > 0 && Math.abs(y - holdY) > 30))
		{
			holdTime = 0;
			return false;
		}
		if (holdTime == 0)
			holdY = y;
		holdTime += elapsed;
		if (holdTime < 8)
			return false;

		holdTime = 0;
		funnyCam.visible = persistentUpdate = false;
		ClientPrefs.toggleVolumeKeys(true);
		openSubState(new substates.CheatCodeSubState());
		return true;
	}

	function changeSelection(delta:Float,usePrecision:Bool = false) {
		if(usePrecision) {
			if(delta != 0) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			curSelected =  FlxMath.wrap(curSelected + Std.int(delta), 0, options.length - 1);
			curSelectedPartial = curSelected;
		}
		else {
			curSelectedPartial = FlxMath.bound(curSelectedPartial + delta, 0, options.length - 1);
			if(curSelected != Math.round(curSelectedPartial)) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			curSelected = Math.round(curSelectedPartial);
		}
		for (num => item in grpOptions.members)
		{
			item.targetY = num - curSelectedPartial;
			item.alpha = 0.6;
			if (num == curSelected)
			{
				item.alpha = 1;
				var thing:Float = grpOptions.members.length > 6 ? grpOptions.members.length * 2 : 0;
				var partialDiff = (curSelectedPartial-curSelected);
				if(partialDiff > 0 && grpOptions.length > curSelected+1){
					var nextItem = grpOptions.members[curSelected+1];
					var camY = FlxMath.lerp(item.y,nextItem.y,partialDiff);
					camFollow.setPosition(635, camY + 100 - thing);
				}
				else if(partialDiff < 0 && 0 <= curSelected-1) {
					 var prevItem = grpOptions.members[curSelected-1];
					 var camY = FlxMath.lerp(prevItem.y,item.y,1+partialDiff);
					 camFollow.setPosition(635, camY + 100 - thing);
				}
				else camFollow.setPosition(635, item.y + 100 - thing);
			}
		}

	}

	override function destroy()
	{
		ClientPrefs.toggleVolumeKeys(true);
		ClientPrefs.loadPrefs();
		super.destroy();
	}
}