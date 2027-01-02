package states;

import openfl.Assets;
import mikolka.vslice.components.crash.UserErrorSubstate;
import backend.PsychCamera;
import mikolka.compatibility.VsliceOptions;
import mikolka.stages.EventLoader;
import mikolka.vslice.StickerSubState;
import objects.KBDodge;
import objects.KBDodge2;
import mikolka.vslice.freeplay.FreeplayState;
import backend.Highscore;
import backend.StageData;
import backend.WeekData;
import backend.Song;
import backend.Rating;
import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.graphics.FlxGraphic;
import openfl.events.KeyboardEvent;
import mikolka.funkin.Scoring;
import mikolka.vslice.results.Tallies;
import mikolka.vslice.results.ResultState;
import states.editors.ChartingState;
import states.editors.CharacterEditorState;
import substates.PauseSubState;
import substates.GameOverSubstate;
#if !flash
import flixel.addons.display.FlxRuntimeShader;
import shaders.ErrorHandlerShader.ErrorHandledRuntimeShader;
import shaders.ShaderCompat;
import openfl.filters.ShaderFilter;
#end
import objects.VideoSprite;
import objects.Note.EventNote;
import objects.*;
#if LUA_ALLOWED
import psychlua.*;
#else
import psychlua.LuaUtils;
#end
#if HSCRIPT_ALLOWED
import psychlua.HScript;
import psychlua.HScript.HScriptInfos;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

/**
 * This is where all the Gameplay stuff happens and is managed
 *
 * here's some useful tips if you are making a mod in source:
 *
 * If you want to add your stage to the game, copy states/stages/Template.hx,
 * and put your stage code there, then, on PlayState, search for
 * "switch (curStage)", and add your stage to that list.
 *
 * If you want to code Events, you can either code it on a Stage file or on PlayState, if you're doing the latter, search for:
 *
 * "function eventPushed" - Only called *one time* when the game loads, use it for precaching events that use the same assets, no matter the values
 * "function eventPushedUnique" - Called one time per event, use it for precaching events that uses different assets based on its values
 * "function eventEarlyTrigger" - Used for making your event start a few MILLISECONDS earlier
 * "function triggerEvent" - Called when the song hits your event's timestamp, this is probably what you were looking for
**/
class PlayState extends MusicBeatState
{
	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;

	public static var ratingStuff:Array<Dynamic> = [
		['You Suck!', 0.2], // From 0% to 19%
		['Shit', 0.4], // From 20% to 39%
		['Bad', 0.5], // From 40% to 49%
		['Bruh', 0.6], // From 50% to 59%
		['Meh', 0.69], // From 60% to 68%
		['Nice', 0.7], // 69%
		['Good', 0.8], // From 70% to 79%
		['Great', 0.9], // From 80% to 89%
		['Sick!', 1], // From 90% to 99%
		['Perfect!!', 1] // The value on this one isn't used actually, since Perfect is always "1"
	];

	// event variables
	private var isCameraOnForcedPos:Bool = false;

	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScript> = [];
	#end

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;

	/**
	 * Último valor del reloj de audio (music.time + offset) leído en update.
	 * Sirve para detectar cuándo el reloj de audio se "congela" unos frames
	 * (típico en Android) y no dejar que arrastre el tiempo de la canción.
	 */
	var lastAudioClock:Float = -1;

	public var playbackRate(default, set):Float = 1;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;

	public static var curStage:String = '';
	public static var stageUI:String = "normal";
	public static var isPixelStage(get, never):Bool;

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	// ! new shit P-Slice
	public static var storyCampaignTitle = "";
	public static var altInstrumentals:String = null;
	public static var storyDifficultyColor = FlxColor.GRAY;

	public var spawnTime:Float = 2000;

	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	// Multi-character support: all chart players/opponents live in these arrays.
	// Each section selects one slot per side via playerChar / opponentChar (0-indexed).
	public var playerCharacters:Array<Character> = [];
	public var opponentCharacters:Array<Character> = [];
	public var playerNames:Array<String> = [];
	public var opponentNames:Array<String> = [];
	public var activePlayerIndex:Int = -1;
	public var activeOpponentIndex:Int = -1;

	public var notes:FlxTypedGroup<Note>;
	public var unspawnNotes:Array<Note> = [];
	/** Head index for unspawnNotes: avoids O(n) shift() for every spawned note. */
	public var unspawnHead:Int = 0;
	public var eventNotes:Array<EventNote> = [];
	/** Head index for eventNotes: avoids O(n) shift() for every triggered event. */
	public var eventHead:Int = 0;

	public var camFollow:FlxObject;

	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var opponentStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var playerStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();
	public var grpHoldSplashes:FlxTypedGroup<SustainSplash> = new FlxTypedGroup<SustainSplash>();

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingFrequency:Float = 4;
	public var camZoomingDecay:Float = 1;

	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health(default, set):Float = 1;
	/** Causa del último daño, para el texto del Game Over. */
	public var deathReason:String = null;
	/** Esquiva solo las sierras (se activa desde la pausa). */
	public var autoDodge:Bool = false;
	public var sawImmune(get, never):Bool;

	function get_sawImmune():Bool
		return cpuControlled || autoDodge;

	private var healthLerp:Float = 1;

	public var combo:Int = 0;
	public var maxCombo:Int = 0;

	public var healthBar:Bar;
	public var timeBar:Bar;

	var songPercent:Float = 0;

	public var ratingsData:Array<Rating> = Rating.loadDefault();

	private var generatedMusic:Bool = false;

	public var endingSong:Bool = false;
	public var startingSong:Bool = false;

	private var updateTime:Bool = true;

	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;
	/** Se usó botplay, práctica o saltar tiempo desde la pausa: no se guarda puntaje. */
	public static var usedPauseHelp:Bool = false;

	// Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var kbDodge:KBDodge = null;
	public var kbDodge2:KBDodge2 = null;
	public var cpuControlled:Bool = false;
	public var practiceMode:Bool = false;
	public var autoHold:Bool = false;
	public var pressMissDamage:Float = 0.05;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camFog:FlxCamera;
	var fogSprite:objects.FogOverlay;
	public var camOther:FlxCamera;
	public var luaTpadCam:FlxCamera;
	public var cameraSpeed:Float = 1;

	public var songScore:Int = 0;
	public var songHits:Int = 0;
	public var songMisses:Int = 0;
	public var scoreTxt:FlxText;

	var timeTxt:FlxText;
	var scoreTxtTween:FlxTween;

	public static var campaignScore:Int = 0;
	public static var campaignMisses:Int = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public static var campaignSaveData:SaveScoreData = FunkinTools.newTali();

	public var defaultCamZoom:Float = 1.05;
	public var defaultStageZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;

	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;

	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	// Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	public static var instance:PlayState;

	#if LUA_ALLOWED public var luaArray:Array<FunkinLua> = []; #end

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<psychlua.DebugLuaText>;
	#end

	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;

	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	private static var _lastLoadedModDirectory:String = '';
	public static var nextReloadAll:Bool = false;

	#if TOUCH_CONTROLS_ALLOWED
	public var luaTouchPad:TouchPad;
	#end

	override public function create()
	{
		backend.ScriptGuard.reset();
		if (!isStoryMode)
			usedPauseHelp = false;
		if (startOnTime > 0)
			usedPauseHelp = true;
		// trace('Playback Rate: ' + playbackRate);
		_lastLoadedModDirectory = Mods.currentModDirectory;
		#if STRICT_LOADING_SCREEN
		if (!backend.ClientPrefs.strictLoading())
		{
			CacheSystem.clearStoredMemory();
			CacheSystem.clearUnusedMemory();
		}
		#end
		#if cpp
		cpp.vm.Gc.run(true);
		#end
		
		if (nextReloadAll)
		{
			CacheSystem.clearUnusedMemory();
			Language.reloadPhrases();
		}
		nextReloadAll = false;

		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;

		PauseSubState.songName = null; // Reset to default
		playbackRate = ClientPrefs.getGameplaySetting('songspeed');

		// Multi-key: chart keyCount defines the number of lanes per side (4..18).
		Song.ensureMultiData(SONG);
		_initialKeyStartTime = startOnTime;
		totalColumns = Song.getKeyCountAtTime(SONG, _initialKeyStartTime > 0 ? _initialKeyStartTime : 0);
		keysArray = ClientPrefs.getNoteKeys(totalColumns);

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = ClientPrefs.getGameplaySetting('healthgain');
		healthLoss = ClientPrefs.getGameplaySetting('healthloss');
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill');
		practiceMode = ClientPrefs.getGameplaySetting('practice');
		autoHold = ClientPrefs.getGameplaySetting('autohold', false);
		cpuControlled = ClientPrefs.getGameplaySetting('botplay');
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;

		// Cheats: usedPauseHelp ya impide guardar récords y logros
		if (backend.Cheats.active())
		{
			usedPauseHelp = true;
			autoDodge = backend.Cheats.autoDodge();
			if (backend.Cheats.botplay())
				cpuControlled = true;
			playbackRate *= backend.Cheats.speed();
		}

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = new PsychCamera();
		camOther = new PsychCamera();
		luaTpadCam = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;
		luaTpadCam.bgColor.alpha = 0;

		// Niebla: cámara propia entre el escenario y el HUD
		// La niebla cubre toda la pantalla: en calidad baja o con intensidad 0 ni se crea
		if (ClientPrefs.data.fogShader && !ClientPrefs.data.performanceMode && !ClientPrefs.data.lowQuality && ClientPrefs.data.fogIntensity > 0)
		{
			camFog = new FlxCamera();
			camFog.bgColor.alpha = 0;
			FlxG.cameras.add(camFog, false);

			fogSprite = new objects.FogOverlay();
			fogSprite.cameras = [camFog];
			fogSprite.alpha = ClientPrefs.data.fogIntensity;
			add(fogSprite);
		}

		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camOther, false);
		FlxG.cameras.add(luaTpadCam, false);

		persistentUpdate = true;
		persistentDraw = true;

		if(SONG == null) throw "SONG value uninitialised!";

		Conductor.mapBPMChanges(SONG);
		Conductor.bpm = SONG.bpm;

		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		if (isStoryMode)
			detailsText = "Story Mode: " + WeekData.getCurrentWeek().weekName;
		else
			detailsText = "Freeplay";

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		// PERF: evita comparar el nombre completo de la cancion en cada nota del rival
		isTutorialSong = (songName == 'tutorial');
		if (SONG.stage == null || SONG.stage.length < 1)
			SONG.stage = StageData.vanillaSongStage(Paths.formatToSongPath(Song.loadedSongName));

		curStage = SONG.stage;

		var stageData:StageFile = StageData.getStageFile(curStage);
		defaultCamZoom = stageData.defaultZoom;
		defaultStageZoom = defaultCamZoom;

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if (stageData.isPixelStage == true) // Backward compatibility
			stageUI = "pixel";

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if (stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if (boyfriendCameraOffset == null) // Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if (opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if (girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		EventLoader.addstage(curStage);
		if (isPixelStage)
			introSoundsSuffix = '-pixel';

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<psychlua.DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		if (!stageData.hide_girlfriend)
		{
			if (SONG.gfVersion == null || SONG.gfVersion.length < 1)
				SONG.gfVersion = 'gf'; // Fix for the Chart Editor
			gf = new Character(0, 0, SONG.gfVersion);
			startCharacterPos(gf);
			gfGroup.scrollFactor.set(1, 1);
			gfGroup.add(gf);
		}

		// Multi-character: create every opponent and player declared in the chart.
		Song.ensureMultiData(SONG);
		playerNames = SONG.players;
		opponentNames = SONG.opponents;
		playerCharacters = [];
		opponentCharacters = [];
		for (name in opponentNames)
		{
			var newOpp:Character = createSideCharacter(name, false);
			opponentCharacters.push(newOpp);
		}
		for (name in playerNames)
		{
			var newPlr:Character = createSideCharacter(name, true);
			playerCharacters.push(newPlr);
		}
		if (opponentCharacters.length < 1)
		{
			var fallbackOpp:Character = createSideCharacter('dad', false);
			opponentCharacters.push(fallbackOpp);
		}
		if (playerCharacters.length < 1)
		{
			var fallbackPlr:Character = createSideCharacter('bf', true);
			playerCharacters.push(fallbackPlr);
		}

		// Force the first apply to update visibility/active state for every character.
		activePlayerIndex = -1;
		activeOpponentIndex = -1;
		boyfriend = playerCharacters[0];
		dad = opponentCharacters[0];
		applyActiveCharactersForSection(0);

		if (stageData.objects != null && stageData.objects.length > 0)
		{
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup,
				boyfriendGroup, this);
			for (key => spr in list)
				if (!StageData.reservedNames.contains(key))
					variables.set(key, spr);
		}
		else
		{
			add(gfGroup);
			add(dadGroup);
			add(boyfriendGroup);
		}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// "SCRIPTS FOLDER" SCRIPTS
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/'))
			#if linux
			for (file in CoolUtil.sortAlphabetically(NativeFileSystem.readDirectory(folder)))
			#else
			for (file in NativeFileSystem.readDirectory(folder))
			#end
		{
			#if LUA_ALLOWED
			if (file.toLowerCase().endsWith('.lua'))
				new FunkinLua(folder + file);
			#end

			#if HSCRIPT_ALLOWED
			if (file.toLowerCase().endsWith('.hx') || file.toLowerCase().endsWith('.hxs'))
				initHScript(folder + file);
			#end
		}
		#end

		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if (gf != null)
		{
			camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
			camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
		}

		if (dad != null && dad.curCharacter.startsWith('gf'))
		{
			dad.setPosition(GF_X, GF_Y);
			if (gf != null)
				gf.visible = false;
		}
		updateCharacterVisibility();

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// STAGE SCRIPTS
		#if LUA_ALLOWED startLuasNamed('stages/' + curStage + '.lua'); #end
		#if HSCRIPT_ALLOWED
		startHScriptsNamed('stages/' + curStage + '.hx');
		startHScriptsNamed('stages/' + curStage + '.hxs');
		#end

		// CHARACTER SCRIPTS (all unique characters in the chart)
		var startedCharScripts:Array<String> = [];
		if (gf != null && !startedCharScripts.contains(gf.curCharacter))
		{
			startedCharScripts.push(gf.curCharacter);
			startCharacterScripts(gf.curCharacter);
		}
		for (char in opponentCharacters)
		{
			if (char != null && !startedCharScripts.contains(char.curCharacter))
			{
				startedCharScripts.push(char.curCharacter);
				startCharacterScripts(char.curCharacter);
			}
		}
		for (char in playerCharacters)
		{
			if (char != null && !startedCharScripts.contains(char.curCharacter))
			{
				startedCharScripts.push(char.curCharacter);
				startCharacterScripts(char.curCharacter);
			}
		}
		#end

		uiGroup = new FlxSpriteGroup();
		comboGroup = new FlxSpriteGroup();
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(comboGroup);
		add(uiGroup);
		add(noteGroup);

		Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		var showTime:Bool = (ClientPrefs.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(STRUM_X + (FlxG.width / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if (ClientPrefs.data.downScroll)
			timeTxt.y = FlxG.height - 44;
		if (ClientPrefs.data.timeBarType == 'Song Name')
			timeTxt.text = SONG.song;

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBar.screenCenter(X);
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);

		noteGroup.add(strumLineNotes);

		if (ClientPrefs.data.timeBarType == 'Song Name')
		{
			timeTxt.size = 24;
			timeTxt.y += 3;
		}

		// Multi-key metrics must be ready before notes/strums are created.
		Note.configureMetrics(totalColumns, isHitboxArrowMode() ? 0.8 : 0.7);
		generateSong();

		noteGroup.add(grpNoteSplashes);
		noteGroup.add(grpHoldSplashes);

		camFollow = new FlxObject();
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		add(camFollow);

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, FlxG.height * (!ClientPrefs.data.downScroll ? 0.89 : 0.11), 'healthBar', function()
		{
			if (ClientPrefs.data.vsliceSmoothBar || ClientPrefs.data.hudStyle == 'V-Slice')
			{
				// Igual de suave a 60, 90 o 120 FPS
				healthLerp = FlxMath.lerp(health, healthLerp, Math.exp(-FlxG.elapsed * 9));
				return healthLerp;
			}
			return health;
		}, 0, 2);
		healthBar.screenCenter(X);
		healthBar.leftToRight = false;
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.data.hideHud;
		healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		reloadHealthBarColors();
		if (!ClientPrefs.data.extremeOptimization)
			uiGroup.add(healthBar);

		iconP1 = new HealthIcon(boyfriend.healthIcon, true);
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !ClientPrefs.data.hideHud;
		iconP1.alpha = ClientPrefs.data.healthBarAlpha;
		if (!ClientPrefs.data.extremeOptimization)
			uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !ClientPrefs.data.hideHud;
		iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		if (!ClientPrefs.data.extremeOptimization)
			uiGroup.add(iconP2);

		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		if (ClientPrefs.data.hudStyle == 'V-Slice')
		{
			// Solo el score, a la derecha debajo de la barra
			scoreTxt.x = healthBar.x;
			scoreTxt.fieldWidth = healthBar.width;
			scoreTxt.alignment = RIGHT;
			scoreTxt.y = healthBar.y + 30;
		}
		updateScore(false);
		uiGroup.add(scoreTxt);

		botplayTxt = new FlxText(400, healthBar.y - 90, FlxG.width - 800, Language.getPhrase("Botplay").toUpperCase(), 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		botplayTxt.visible = cpuControlled;
		uiGroup.add(botplayTxt);
		if (ClientPrefs.data.downScroll)
			botplayTxt.y = healthBar.y + 70;

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		comboGroup.cameras = [camHUD];

		startingSong = true;

		#if LUA_ALLOWED
		for (notetype in noteTypes)
			startLuasNamed('custom_notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('custom_events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		for (notetype in noteTypes)
		{
			startHScriptsNamed('custom_notetypes/' + notetype + '.hx');
			startHScriptsNamed('custom_notetypes/' + notetype + '.hxs');
		}
		for (event in eventsPushed)
		{
			startHScriptsNamed('custom_events/' + event + '.hx');
			startHScriptsNamed('custom_events/' + event + '.hxs');
		}
		#end
		noteTypes = null;
		eventsPushed = null;

		if (eventNotes.length > 1)
		{
			for (event in eventNotes)
				event.strumTime -= eventEarlyTrigger(event);
			eventNotes.sort(sortByTime);
		}

		// SONG SPECIFIC SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'data/$songName/'))
			#if linux
			for (file in CoolUtil.sortAlphabetically(NativeFileSystem.readDirectory(folder)))
			#else
			for (file in NativeFileSystem.readDirectory(folder))
			#end
		{
			#if LUA_ALLOWED
			if (file.toLowerCase().endsWith('.lua'))
				new FunkinLua(folder + file);
			#end

			#if HSCRIPT_ALLOWED
			if (file.toLowerCase().endsWith('.hx') || file.toLowerCase().endsWith('.hxs'))
				initHScript(folder + file);
			#end
		}
		#end

		#if TOUCH_CONTROLS_ALLOWED
		// Las canciones con KB necesitan el botón extra para esquivar
		var needsDodge:Bool = (ClientPrefs.data.kbDodge || ClientPrefs.data.kbDodge2) && KBDodge.chartHasKBEvents();
		addHitbox(false, needsDodge, totalColumns);
		hitbox.visible = true;
		hitbox.onButtonDown.add(onHintPress);
		hitbox.onButtonUp.add(onHintRelease);
		#end

		startCallback();
		RecalculateRating(false, false);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		// PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if (ClientPrefs.data.hitsoundVolume > 0)
			Paths.sound('hitsound');
		if (!ClientPrefs.data.ghostTapping)
			for (i in 1...4)
				Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if (Paths.formatToSongPath(ClientPrefs.data.pauseMusic) != 'none')
			Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic));

		resetRPC();

		stagesFunc(function(stage:BaseStage) stage.createPost());

		// Las dos versiones son excluyentes: si por algún motivo ambas están activas, gana la 1.
		if (KBDodge.chartHasKBEvents())
		{
			if (ClientPrefs.data.kbDodge)
			{
				kbDodge = new KBDodge(this);
				kbDodge.setHitLimit(ClientPrefs.data.kbHitLimit);
			}
			else if (ClientPrefs.data.kbDodge2)
			{
				kbDodge2 = new KBDodge2(this);
				kbDodge2.setHitLimit(ClientPrefs.data.kbHitLimit);
			}
		}

		if (ClientPrefs.data.extremeOptimization)
			showRating = showCombo = showComboNum = false;
		else
		{
			customRating = new objects.CustomRating(this);
			add(customRating);
		}

		if (ClientPrefs.data.showMs && !ClientPrefs.data.extremeOptimization)
		{
			msText = new FlxText(0, FlxG.height * 0.5 + 60, FlxG.width, "", 24);
			msText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			msText.borderSize = 2;
			msText.scrollFactor.set();
			msText.cameras = [camHUD];
			msText.alpha = 0;
			add(msText);
		}

		backend.ScriptOptimizer.reset();
		objects.FakeWindow.prepare(curStage);
		callOnScripts('onCreatePost');

		var scriptFiles:Array<String> = [];
		#if LUA_ALLOWED
		for (script in luaArray)
			scriptFiles.push(script.scriptName);
		#end
		#if HSCRIPT_ALLOWED
		for (script in hscriptArray)
			scriptFiles.push(script.origin);
		#end
		backend.ScriptOptimizer.precacheShaders(this, scriptFiles);

		if (!ClientPrefs.data.extremeOptimization)
		{
			var splash:NoteSplash = new NoteSplash();
			grpNoteSplashes.add(splash);
			splash.alpha = 0.000001; // cant make it invisible or it won't allow precaching

			SustainSplash.startCrochet = Conductor.stepCrochet;
			SustainSplash.frameRate = Math.floor(24 / 100 * SONG.bpm);
			var holdSplash:SustainSplash = new SustainSplash();
			holdSplash.alpha = 0.0001;
		}

		#if (TOUCH_CONTROLS_ALLOWED)
		if (ClientPrefs.data.pauseButton)
		{
			addTouchPad('NONE', 'P');
			addTouchPadCamera();
		}
		#end

		super.create();

		cacheCountdown();
		cachePopUpScore();

		if (eventNotes.length < 1)
			checkEventNote();
	}

	function set_songSpeed(value:Float):Float
	{
		if (generatedMusic)
		{
			var ratio:Float = value / songSpeed; // funny word huh
			if (ratio != 1)
			{
				for (note in notes.members)
					note.resizeByRatio(ratio);
				for (i in unspawnHead...unspawnNotes.length)
					unspawnNotes[i].resizeByRatio(ratio);
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		// Mantiene la variable songSpeed al día en scripts al cambiarla en runtime
		setOnScripts('songSpeed', value);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if (generatedMusic)
		{
			vocals.pitch = value;
			opponentVocals.pitch = value;
			FlxG.sound.music.pitch = value;

			var ratio:Float = playbackRate / value; // funny word huh
			if (ratio != 1)
			{
				for (note in notes.members)
					note.resizeByRatio(ratio);
				for (i in unspawnHead...unspawnNotes.length)
					unspawnNotes[i].resizeByRatio(ratio);
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.offset = Reflect.hasField(PlayState.SONG, 'offset') ? (PlayState.SONG.offset / value) : 0;
		Conductor.safeZoneOffset = (ClientPrefs.data.safeFrames / 60) * 1000 * value;
		#if VIDEOS_ALLOWED
		videoCutscene?.setSpeed(value);
		#end
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor)
	{
		var newText:psychlua.DebugLuaText = luaDebugGroup.recycle(psychlua.DebugLuaText);
		newText.text = text;
		newText.color = color;
		newText.disableTime = 6;
		newText.alpha = 1;
		newText.setPosition(10, 8 - newText.height);

		luaDebugGroup.forEachAlive(function(spr:psychlua.DebugLuaText)
		{
			spr.y += newText.height + 2;
		});
		luaDebugGroup.add(newText);

		trace(text);
	}
	#end

	public function reloadHealthBarColors()
	{
		if (ClientPrefs.data.vsliceLegacyBar || ClientPrefs.data.hudStyle == 'V-Slice')
			healthBar.setColors(FlxColor.RED, FlxColor.LIME);
		else
			healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
				FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));
	}

	public function addCharacterToList(newCharacter:String, type:Int)
	{
		switch (type)
		{
			case 0:
				if (!boyfriendMap.exists(newCharacter))
				{
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if (!dadMap.exists(newCharacter))
				{
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if (gf != null && !gfMap.exists(newCharacter))
				{
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(1, 1);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if (NativeFileSystem.exists(replacePath))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if (NativeFileSystem.exists(luaFile))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if (Assets.exists(luaFile))
			doPush = true;
		#end

		if (doPush)
		{
			for (script in luaArray)
			{
				if (script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if (doPush)
				new FunkinLua(luaFile);
		}
		#end

		// HScript (soporta .hx y .hxs)
		#if HSCRIPT_ALLOWED
		for (ext in ['.hx', '.hxs'])
		{
			var doPush:Bool = false;
			var scriptFile:String = 'characters/' + name + ext;
			#if MODS_ALLOWED
			var replacePath:String = Paths.modFolders(scriptFile);
			if (NativeFileSystem.exists(replacePath))
			{
				scriptFile = replacePath;
				doPush = true;
			}
			else
			#end
			{
				scriptFile = Paths.getSharedPath(scriptFile);
				if (NativeFileSystem.exists(scriptFile))
					doPush = true;
			}

			if (doPush)
			{
				if (Iris.instances.exists(scriptFile))
					doPush = false;

				if (doPush)
					initHScript(scriptFile);
			}
		}
		#end
	}

	// P-Slice 0.7.3 compatibility stuff
	public function getLuaObject(tag:String, text:Bool = true):FlxSprite
		return variables.get(tag);

	public var modchartTweens(get,never):Map<String,Dynamic>;
	function get_modchartTweens() {
		return variables;
	}
	public var modchartSprites(get,never):Map<String,Dynamic>;
	function get_modchartSprites() {
		return variables;
	}
	public var modchartTimers(get,never):Map<String,Dynamic>;
	function get_modchartTimers() {
		return variables;
	}
	public var modchartSounds(get,never):Map<String,Dynamic>;
	function get_modchartSounds() {
		return variables;
	}
	public var modchartTexts(get,never):Map<String,Dynamic>;
	function get_modchartTexts() {
		return variables;
	}
	public var bfGroup(get,never):FlxSpriteGroup;
	function get_bfGroup() {
		return boyfriendGroup;
	}
	//*

	/** Creates (or reuses) a character on the requested side and registers it in the map/group. */
	private function createSideCharacter(name:String, isPlayerSide:Bool):Character
	{
		var map:Map<String, Character> = isPlayerSide ? boyfriendMap : dadMap;
		var group:FlxSpriteGroup = isPlayerSide ? boyfriendGroup : dadGroup;
		var existing:Character = map.get(name);
		if (existing != null)
			return existing;

		var char:Character = new Character(0, 0, name, isPlayerSide);
		startCharacterPos(char, !isPlayerSide);
		group.add(char);
		char.visible = false;
		char.active = false;
		map.set(name, char);
		return char;
	}

	/** Only the currently active character per side is visible and updated (plus GF when not replaced by an opponent). */
	public function updateCharacterVisibility():Void
	{
		for (char in playerCharacters)
			if (char != null)
			{
				var playerShown:Bool = (char == boyfriend);
				if (char.visible != playerShown) char.visible = playerShown;
				if (char.active != playerShown) char.active = playerShown;
			}
		for (char in opponentCharacters)
			if (char != null)
			{
				var opponentShown:Bool = (char == dad);
				if (char.visible != opponentShown) char.visible = opponentShown;
				if (char.active != opponentShown) char.active = opponentShown;
			}
		if (gf != null)
		{
			var gfVisible:Bool = (dad == null || !dad.curCharacter.startsWith('gf'));
			if (gf.visible != gfVisible) gf.visible = gfVisible;
		}
	}

	public function getPlayerCharacterForIndex(index:Int):Character
	{
		if (playerCharacters == null || playerCharacters.length < 1)
			return boyfriend;
		if (index < 0) index = 0;
		if (index >= playerCharacters.length) index = playerCharacters.length - 1;
		var char:Character = playerCharacters[index];
		return char != null ? char : boyfriend;
	}

	public function getOpponentCharacterForIndex(index:Int):Character
	{
		if (opponentCharacters == null || opponentCharacters.length < 1)
			return dad;
		if (index < 0) index = 0;
		if (index >= opponentCharacters.length) index = opponentCharacters.length - 1;
		var char:Character = opponentCharacters[index];
		return char != null ? char : dad;
	}

	/** Picks the active BF/opponent for a chart section and refreshes HUD icons/colors/visibility. */
	public function applyActiveCharactersForSection(sectionIndex:Int):Void
	{
		if (playerCharacters == null || playerCharacters.length < 1 || opponentCharacters == null || opponentCharacters.length < 1)
			return;
		if (SONG == null || SONG.notes == null)
			return;
		if (sectionIndex < 0) sectionIndex = 0;
		var section:SwagSection = (sectionIndex < SONG.notes.length) ? SONG.notes[sectionIndex] : null;
		var playerIdx:Int = Song.getSectionPlayerIndex(section, playerCharacters.length);
		var opponentIdx:Int = Song.getSectionOpponentIndex(section, opponentCharacters.length);
		var newPlayer:Character = playerCharacters[playerIdx];
		var newOpponent:Character = opponentCharacters[opponentIdx];
		if (newPlayer == null) newPlayer = boyfriend;
		if (newOpponent == null) newOpponent = dad;
		// Same characters and same slots: nothing to touch (common case with multi-character charts).
		var changed:Bool = (newPlayer != boyfriend || newOpponent != dad
			|| activePlayerIndex != playerIdx || activeOpponentIndex != opponentIdx);
		if (!changed)
			return;
		activePlayerIndex = playerIdx;
		activeOpponentIndex = opponentIdx;
		boyfriend = newPlayer;
		dad = newOpponent;
		updateCharacterVisibility();

		if (boyfriend != null && dad != null)
		{
			if (iconP1 != null)
				iconP1.changeIcon(boyfriend.healthIcon);
			if (iconP2 != null)
				iconP2.changeIcon(dad.healthIcon);
			if (healthBar != null)
				reloadHealthBarColors();
			setOnScripts('boyfriendName', boyfriend.curCharacter);
			setOnScripts('dadName', dad.curCharacter);
		}
	}

	private function hasKBChartEvents():Bool
	{
		if (SONG == null || SONG.events == null)
			return false;
		for (ev in SONG.events)
		{
			if (ev == null || ev.length < 2 || ev[1] == null || !Std.isOfType(ev[1], Array))
				continue;
			for (sub in (cast ev[1] : Array<Dynamic>))
			{
				if (sub != null && sub.length > 0 && sub[0] != null && Std.string(sub[0]).indexOf('KB_') == 0)
					return true;
			}
		}
		return false;
	}

	/** True when the mobile ARROWS hitbox layout is active (solid 4-lane special layout). */
	private function isHitboxArrowMode():Bool
	{
		#if TOUCH_CONTROLS_ALLOWED
		return totalColumns <= 4 && ClientPrefs.data.extraHints == "ARROWS" && ClientPrefs.data.middleScroll
			&& !((ClientPrefs.data.kbDodge || ClientPrefs.data.kbDodge2) && hasKBChartEvents());
		#else
		return false;
		#end
	}

	function startCharacterPos(char:Character, ?gfCheck:Bool = false)
	{
		if (gfCheck && char.curCharacter.startsWith('gf'))
		{ // IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(1, 1);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public var videoCutscene:VideoSprite = null;

	public function startVideo(name:String, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		inCutscene = !forMidSong;
		canPause = forMidSong;

		var foundFile:Bool = false;
		var fileName:String = Paths.video(name);

		#if sys
		if (NativeFileSystem.exists(fileName))
		#else
		if (openfl.Assets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop);
			if (forMidSong)
				videoCutscene.setSpeed(playbackRate);

			// Finish callback
			if (!forMidSong)
			{
				function onVideoEnd()
				{
					if (!isDead
						&& generatedMusic
						&& PlayState.SONG.notes[Std.int(curStep / 16)] != null
						&& !endingSong
						&& !isCameraOnForcedPos)
					{
						moveCameraSection();
						FlxG.camera.snapToTarget();
					}
					videoCutscene = null;
					canPause = true;
					inCutscene = false;
					startAndEnd();
				}
				videoCutscene.finishCallback = onVideoEnd;
				videoCutscene.onSkip = onVideoEnd;
			}
			if (GameOverSubstate.instance != null && isDead)
				GameOverSubstate.instance.add(videoCutscene);
			else
				add(videoCutscene);

			if (playOnLoad)
				videoCutscene.play();
			return videoCutscene;
		}
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		else
			addTextToDebug("Video not found: " + fileName, FlxColor.RED);
		#else
		else
			FlxG.log.error("Video not found: " + fileName);
		#end
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		#end
		return null;
	}

	function startAndEnd()
	{
		if (endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;

	public var psychDialogue:DialogueBoxPsych;

	// You don't have to add a song, just saying. You can just do "startDialogue(DialogueBoxPsych.parseDialogue(Paths.json(songName + '/dialogue')))" and it should load dialogue.json
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if (psychDialogue != null)
			return;

		if (dialogueFile.dialogue.length > 0)
		{
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song); // TODO
			psychDialogue.scrollFactor.set();
			if (endingSong)
			{
				psychDialogue.finishThing = function()
				{
					psychDialogue = null;
					endSong();
				}
			}
			else
			{
				psychDialogue.finishThing = function()
				{
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		}
		else
		{
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;

	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		var introImagesArray:Array<String> = switch (stageUI)
		{
			case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
			case "normal": ["ready", "set", "go"];
			default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
		}
		introAssets.set(stageUI, introImagesArray);
		var introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts)
			Paths.image(asset);

		Paths.sound('intro3' + introSoundsSuffix);
		Paths.sound('intro2' + introSoundsSuffix);
		Paths.sound('intro1' + introSoundsSuffix);
		Paths.sound('introGo' + introSoundsSuffix);
	}

	public function startCountdown()
	{
		if (startedCountdown)
		{
			callOnScripts('onStartCountdown');
			return false;
		}

		seenCutscene = true;
		inCutscene = false;
		var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			if (skipCountdown || startOnTime > 0)
				skipArrowStartTween = true;

			canPause = true;
			generateStaticArrows(0);
			generateStaticArrows(1);
			refreshDefaultStrumVars();

			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted');

			var swagCounter:Int = 0;
			if (startOnTime > 0)
			{
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return true;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return true;
			}
			moveCameraSection();

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch (stageUI)
				{
					case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
					case "normal": ["ready", "set", "go"];
					default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
					case 4:
						tick = START;
				}

				if (!skipArrowStartTween)
				{
					// PERF: plain loop instead of forEachAlive closure.
					var countdownNoteIdx:Int = notes.length - 1;
					while (countdownNoteIdx >= 0)
					{
						var note:Note = notes.members[countdownNoteIdx--];
						if (note == null || !note.exists || !note.alive)
							continue;
						if (ClientPrefs.data.opponentStrums || note.mustPress)
						{
							note.copyAlpha = false;
							note.alpha = note.multAlpha;
							if (ClientPrefs.data.middleScroll && !note.mustPress)
								note.alpha *= 0.35;
						}
					}
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}
		return true;
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.screenCenter();
		spr.antialiasing = antialias;
		insert(members.indexOf(noteGroup), spr);
		FlxTween.tween(spr, {/*y: spr.y + 100,*/ alpha: 0}, Conductor.crochet / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}

	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}

	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		var i:Int = unspawnNotes.length - 1;
		while (i >= unspawnHead)
		{
			var daNote:Note = unspawnNotes[i];
			if (daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;

				// if(!ClientPrefs.data.lowQuality || !ClientPrefs.data.popUpRating || !cpuControlled) daNote.kill();
				unspawnNotes.splice(i, 1);
				daNote.destroy();
			}
			--i;
		}

		i = notes.length - 1;
		while (i >= 0)
		{
			var daNote:Note = notes.members[i];
			if (daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;
				invalidateNote(daNote);
			}
			--i;
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public dynamic function updateScore(miss:Bool = false, scoreBop:Bool = true)
	{
		if (ClientPrefs.data.vsliceLegacyBar || ClientPrefs.data.hudStyle == 'V-Slice')
			scoreBop = false;
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		updateScoreText();
		if (!miss && !cpuControlled && scoreBop)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	// PERF: frases del marcador cacheadas; getPhrase pasa por un regex (formatKey)
	// en cada llamada y esto corre con cada nota acertada.
	var ratingPhraseCache:Map<String, String> = new Map();
	var scorePhrase:String = null;
	var scorePhraseChecked:Bool = false;
	var scorePhraseKill:String = null;
	var scorePhraseKillChecked:Bool = false;
	static inline var SCORE_PHRASE:String = 'Score: {1} | Misses: {2} | Rating: {3}';
	static inline var SCORE_PHRASE_KILL:String = 'Score: {1} | Rating: {2}';

	public dynamic function updateScoreText()
	{
		if (ClientPrefs.data.hudStyle == 'V-Slice')
		{
			scoreTxt.text = 'Score: ' + flixel.util.FlxStringUtil.formatMoney(songScore, false);
			return;
		}

		// PERF: 'rating_$ratingName' solo cambia al cambiar de tier de precision
		var str:String = ratingPhraseCache.get(ratingName);
		if (str == null)
		{
			str = Language.getPhrase('rating_$ratingName', ratingName);
			ratingPhraseCache.set(ratingName, str);
		}
		if (totalPlayed != 0)
		{
			var percent:Float = CoolUtil.floorDecimal(ratingPercent * 100, 2);
			// PERF: ratingFC solo cambia con los combos (FC/GFC/SFC/...)
			var fcPhrase:String = null;
			if (ratingFC != null) // Map.get(null) puede fallar en C++
			{
				fcPhrase = ratingPhraseCache.get(ratingFC);
				if (fcPhrase == null)
				{
					fcPhrase = Language.getPhrase(ratingFC);
					ratingPhraseCache.set(ratingFC, fcPhrase);
				}
			}
			str += ' (${percent}%) - ' + fcPhrase;
		}

		var tempScore:String;
		if (!instakillOnMiss)
		{
			// PERF: la plantilla traducida se resuelve una sola vez; sin traduccion se concatena directo
			if (!scorePhraseChecked)
			{
				scorePhrase = Language.getPhrase('score_text', SCORE_PHRASE);
				scorePhraseChecked = true;
			}
			if (scorePhrase == SCORE_PHRASE)
				tempScore = 'Score: ' + songScore + ' | Misses: ' + songMisses + ' | Rating: ' + str;
			else
				tempScore = scorePhrase.replace('{1}', Std.string(songScore)).replace('{2}', Std.string(songMisses)).replace('{3}', str);
		}
		else
		{
			if (!scorePhraseKillChecked)
			{
				scorePhraseKill = Language.getPhrase('score_text_instakill', SCORE_PHRASE_KILL);
				scorePhraseKillChecked = true;
			}
			if (scorePhraseKill == SCORE_PHRASE_KILL)
				tempScore = 'Score: ' + songScore + ' | Rating: ' + str;
			else
				tempScore = scorePhraseKill.replace('{1}', Std.string(songScore)).replace('{2}', str);
		}
		scoreTxt.text = tempScore;
	}

	public dynamic function fullComboFunction()
	{
		var sicks:Int = ratingsData[0].hits + ratingsData[1].hits; // epic + sick
		var goods:Int = ratingsData[2].hits;
		var bads:Int = ratingsData[3].hits;
		var shits:Int = ratingsData[4].hits;

		ratingFC = "";
		if (songMisses == 0)
		{
			if (bads > 0 || shits > 0)
				ratingFC = 'FC';
			else if (goods > 0)
				ratingFC = 'GFC';
			else if (sicks > 0)
				ratingFC = 'SFC';
		}
		else
		{
			if (songMisses < 10)
				ratingFC = 'SDCB';
			else
				ratingFC = 'Clear';
		}
	}

	public function doScoreBop():Void
	{
		if (!ClientPrefs.data.scoreZoom)
			return;

		if (scoreTxtTween != null)
			scoreTxtTween.cancel();

		scoreTxt.scale.x = 1.075;
		scoreTxt.scale.y = 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
			onComplete: function(twn:FlxTween)
			{
				scoreTxtTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		FlxG.sound.music.pause();
		vocals.pause();
		opponentVocals.pause();

		FlxG.sound.music.time = time - Conductor.offset;
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.play();

		if (Conductor.songPosition < vocals.length)
		{
			vocals.time = time - Conductor.offset;
			#if FLX_PITCH vocals.pitch = playbackRate; #end
			vocals.play();
		}
		else
			vocals.pause();

		if (Conductor.songPosition < opponentVocals.length)
		{
			opponentVocals.time = time - Conductor.offset;
			#if FLX_PITCH opponentVocals.pitch = playbackRate; #end
			opponentVocals.play();
		}
		else
			opponentVocals.pause();
		Conductor.songPosition = time;
		// Tras un seek, el reloj de audio parte limpio: evita correcciones falsas
		lastAudioClock = FlxG.sound.music.time + Conductor.offset;
	}

	public function startNextDialogue()
	{
		@:privateAccess
		dialogueCount = psychDialogue.currentText;
		callOnScripts('onNextDialogue', [dialogueCount]);
		stagesFunc(function(stage:BaseStage) stage.startNextDialogue(dialogueCount));
	}

	public function skipDialogue()
	{
		callOnScripts('onSkipDialogue', [dialogueCount]);
		stagesFunc(function(stage:BaseStage) stage.onSkipDialogue(dialogueCount));
	}

	function startSong():Void
	{
		startingSong = false;
		setOnScripts('startingSong', false);

		@:privateAccess
		FlxG.sound.playMusic(inst._sound, 1, false);
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.onComplete = finishSong.bind();
		vocals.play();
		opponentVocals.play();

		setSongTime(Math.max(0, startOnTime - 500) + Conductor.offset);
		startOnTime = 0;

		if (paused)
		{
			// trace('Oopsie doopsie! Paused sound');
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length;
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if (autoUpdateRPC)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
		#end
		setOnScripts('songLength', songLength);
		callOnScripts('onSongStart');
	}

	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private var totalColumns:Int = 4;
	public function getCurrentKeyCount():Int
	{
		return totalColumns;
	}
	private var _skipStrumTween:Bool = false;
	private var _initialKeyStartTime:Float = 0;

	private function generateSong():Void
	{
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype');
		switch (songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		Conductor.bpm = songData.bpm;

		curSong = songData.song;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (songData.needsVoices)
			{
				var sng_name = Paths.formatToSongPath(songData.song); // !
				var legacy_path = Paths.getPath('songs/${sng_name}/Voices.ogg');
				var opponent_path = Paths.getPath('songs/${sng_name}/Voices-Opponent.ogg');
				var is_base_legacy_path = legacy_path.startsWith("assets/shared/");
				var is_base_opponent_path = opponent_path.startsWith("assets/shared/");

				var legacyVoices = Paths.voices(songData.song);
				if (legacyVoices == null)
				{
					var playerVocals = Paths.voices(songData.song,
						(boyfriend.vocalsFile == null || boyfriend.vocalsFile.length < 1) ? 'Player' : boyfriend.vocalsFile);
					vocals.loadEmbedded(playerVocals);
				}
				else
					vocals.loadEmbedded(legacyVoices);

				if (legacyVoices == null || (is_base_legacy_path == is_base_opponent_path))
				{
					var oppVocals = Paths.voices(songData.song, (dad.vocalsFile == null || dad.vocalsFile.length < 1) ? 'Opponent' : dad.vocalsFile);
					if (oppVocals != null && oppVocals.length > 0)
						opponentVocals.loadEmbedded(oppVocals);
				}
			}
		}
		catch (e:Dynamic)
		{
		}

		#if FLX_PITCH
		vocals.pitch = playbackRate;
		opponentVocals.pitch = playbackRate;
		#end
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		inst = new FlxSound();
		try
		{
			inst.loadEmbedded(Paths.inst(altInstrumentals ?? songData.song));
		}
		catch (e:Dynamic)
		{
		}
		FlxG.sound.list.add(inst);

		notes = new FlxTypedGroup<Note>();
		noteGroup.add(notes);

		try
		{
			var eventsChart:SwagSong = Song.getChart('events', songName);
			if (eventsChart != null)
				for (event in eventsChart.events) // Event Notes
					for (i in 0...event[1].length)
						makeEvent(event, i);
		}
		catch (e:Dynamic)
		{
		}

		// Eventos externos (antes events.lua)
		for (file in ['saws-events', 'cam-events'])
		{
			try
			{
				var extraChart:SwagSong = Song.getChart(file, songName);
				if (extraChart != null)
					for (event in extraChart.events)
						for (i in 0...event[1].length)
							makeEvent(event, i);
			}
			catch (e:Dynamic)
			{
			}
		}

		var oldNote:Note = null;
		unspawnNotes = [];
		unspawnHead = 0;
		var sectionsData:Array<SwagSection> = PlayState.SONG.notes;
		var keyCountChanges:Array<KeyCountChange> = Song.getKeyCountChanges(songData);
		var ghostNotesCaught:Int = 0;
		// Índice de notas por columna/lado/tipo/tiempo: evita recorrer todas las notas en cada nota nueva
		var noteIndex:Map<String, Array<Note>> = new Map<String, Array<Note>>();
		function noteKey(column:Int, mustPress:Bool, type:String, time:Float):String
			return column + ':' + mustPress + ':' + type + ':' + time;
		function indexNote(note:Note):Void
		{
			var key:String = noteKey(note.noteData, note.mustPress, note.noteType, note.strumTime);
			var list:Array<Note> = noteIndex.get(key);
			if (list == null)
				noteIndex.set(key, [note]);
			else
				list.push(note);
		}
		var daBpm:Float = Conductor.bpm;
		var playerCount:Int = playerCharacters.length > 0 ? playerCharacters.length : 1;
		var opponentCount:Int = opponentCharacters.length > 0 ? opponentCharacters.length : 1;
		var middleLaneSplit:Int = Std.int(totalColumns / 2);
		if (middleLaneSplit < 1) middleLaneSplit = 1;

		for (section in sectionsData)
		{
			if (section.changeBPM != null && section.changeBPM && section.bpm != null && daBpm != section.bpm)
				daBpm = section.bpm;

			var sectionPlayerIdx:Int = Song.getSectionPlayerIndex(section, playerCount);
			var sectionOpponentIdx:Int = Song.getSectionOpponentIndex(section, opponentCount);

			for (i in 0...section.sectionNotes.length)
			{
				final songNotes:Array<Dynamic> = section.sectionNotes[i];
				var spawnTime:Float = songNotes[0];
				final noteKeyCount:Int = Song.getKeyCountAtTime(songData, spawnTime, keyCountChanges);
				var noteColumn:Int = Std.int(songNotes[1] % noteKeyCount);
				if (noteColumn < 0) noteColumn += noteKeyCount;
				var holdLength:Float = songNotes[2];
				var noteType:String = songNotes[3];
				if (Math.isNaN(holdLength))
					holdLength = 0.0;

				var gottaHitNote:Bool = (songNotes[1] < noteKeyCount);

				if (i != 0)
				{
					// CLEAR ANY POSSIBLE GHOST NOTES
					var key:String = noteKey(noteColumn, gottaHitNote, noteType, spawnTime);
					var ghosts:Array<Note> = noteIndex.get(key);
					if (ghosts != null)
					{
						for (evilNote in ghosts)
						{
							evilNote.destroy();
							unspawnNotes.remove(evilNote);
							ghostNotesCaught++;
						}
						noteIndex.remove(key);
					}
				}

				var swagNote:Note = new Note(spawnTime, noteColumn, oldNote);
				var isAlt:Bool = section.altAnim && !gottaHitNote;
				swagNote.gfNote = (section.gfSection && gottaHitNote == section.mustHitSection);
				swagNote.animSuffix = isAlt ? "-alt" : "";
				swagNote.mustPress = gottaHitNote;
				swagNote.charIndex = gottaHitNote ? sectionPlayerIdx : sectionOpponentIdx;
				swagNote.sustainLength = holdLength;
				swagNote.noteType = noteType;

				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);
				indexNote(swagNote);

				var curStepCrochet:Float = 60 / daBpm * 1000 / 4.0;
				final roundSus:Int = Math.round(swagNote.sustainLength / curStepCrochet);
				if (roundSus > 0)
				{
					for (susNote in 0...roundSus)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainNote:Note = new Note(spawnTime + (curStepCrochet * susNote), noteColumn, oldNote, true);
						sustainNote.animSuffix = swagNote.animSuffix;
						sustainNote.mustPress = swagNote.mustPress;
						sustainNote.charIndex = swagNote.charIndex;
						sustainNote.gfNote = swagNote.gfNote;
						sustainNote.noteType = swagNote.noteType;
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						indexNote(sustainNote);
						swagNote.tail.push(sustainNote);

						sustainNote.correctionOffset = swagNote.height / 2;
						if (!PlayState.isPixelStage)
						{
							if (oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
							}

							if (ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if (oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
						}

						if (ClientPrefs.data.middleScroll && totalColumns > 4)
							sustainNote.x = sustainNote.mustPress ? getMiddleScrollPlayerX(noteColumn, totalColumns) : getMiddleScrollOpponentX(noteColumn, totalColumns);
						else if (sustainNote.mustPress)
							sustainNote.x += FlxG.width / 2; // general offset
						else if (ClientPrefs.data.middleScroll)
						{
							sustainNote.x += 310;
							if (noteColumn >= middleLaneSplit) // Right half of the lane group
								sustainNote.x += FlxG.width / 2 + 25;
						}
					}
				}

				if (ClientPrefs.data.middleScroll && totalColumns > 4)
					swagNote.x = swagNote.mustPress ? getMiddleScrollPlayerX(noteColumn, totalColumns) : getMiddleScrollOpponentX(noteColumn, totalColumns);
				else if (swagNote.mustPress)
				{
					swagNote.x += FlxG.width / 2; // general offset
				}
				else if (ClientPrefs.data.middleScroll)
				{
					swagNote.x += 310;
					if (noteColumn >= middleLaneSplit) // Right half of the lane group
					{
						swagNote.x += FlxG.width / 2 + 25;
					}
				}
				if (!noteTypes.contains(swagNote.noteType))
					noteTypes.push(swagNote.noteType);

				oldNote = swagNote;
			}
		}
		trace('["${SONG.song.toUpperCase()}" CHART INFO]: Ghost Notes Cleared: $ghostNotesCaught');
		for (event in songData.events) // Event Notes
			for (i in 0...event[1].length)
				makeEvent(event, i);

		unspawnNotes.sort(sortByTime);
		generatedMusic = true;
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote)
	{
		eventPushedUnique(event);
		if (eventsPushed.contains(event.event))
		{
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote)
	{
		switch (event.event)
		{
			case "Change Character":
				var charType:Int = 0;
				switch (event.value1.toLowerCase())
				{
					case 'gf' | 'girlfriend' | '1':
						charType = 2;
					case 'dad' | 'opponent' | '0':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(event.value1);
						if (Math.isNaN(val1))
							val1 = 0;
						charType = val1;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				Paths.sound(event.value1); // Precache sound
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float
	{
		var returnedValue:Null<Float> = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true);
		if(returnedValue != null && Std.isOfType(returnedValue,Float) && returnedValue != 0) //! I hate js
		{
			return returnedValue;
		}

		switch (event.event)
		{
			case 'Kill Henchmen': // Better timing so that the kill sound matches the beat intended
				return 280; // Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var subEvent:EventNote = {
			strumTime: event[0] + ClientPrefs.data.noteOffset,
			event: event[1][i][0],
			value1: event[1][i][1],
			value2: event[1][i][2]
		};
		eventNotes.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onEventPushed', [
			subEvent.event,
			subEvent.value1 != null ? subEvent.value1 : '',
			subEvent.value2 != null ? subEvent.value2 : '',
			subEvent.strumTime
		]);
	}

	public var skipArrowStartTween:Bool = false; // for lua

	/** Center X for player strums/notes when middleScroll is on and the chart has 5+ keys. */
	public static function getMiddleScrollPlayerX(noteColumn:Int, keyCount:Int):Float
	{
		return (FlxG.width - Note.swagWidth * keyCount) / 2 + Note.swagWidth * noteColumn;
	}

	/** Edge-anchored X for opponent strums/notes when middleScroll is on and the chart has 5+ keys. */
	public static function getMiddleScrollOpponentX(noteColumn:Int, keyCount:Int):Float
	{
		final margin:Float = 20;
		final split:Int = Std.int(keyCount / 2);
		if (noteColumn < split)
			return margin + Note.swagWidth * noteColumn;
		final rightCount:Int = keyCount - split;
		return FlxG.width - margin - Note.swagWidth * rightCount + Note.swagWidth * (noteColumn - split);
	}

	private function generateStaticArrows(player:Int):Void
	{
		var strumLineX:Float = ClientPrefs.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;
		var strumLineY:Float = ClientPrefs.data.downScroll ? (FlxG.height - 150) : 50;
		var playerStrumLineY = strumLineY;

			final hitboxArrowMode:Bool = isHitboxArrowMode();
		if(hitboxArrowMode && ClientPrefs.data.downScroll) playerStrumLineY -= 50;
		final middleLaneSplit:Int = Std.int(totalColumns / 2);

		for (i in 0...totalColumns)
		{
		// FlxG.log.add(i);
		var targetAlpha:Float = 1;
		if (player < 1)
		{
			if (!ClientPrefs.data.opponentStrums)
				targetAlpha = 0;
			else if (ClientPrefs.data.middleScroll)
				targetAlpha = 0.35;
		}

		var babyArrow:StrumNote = new StrumNote(strumLineX, player==1 ? playerStrumLineY : strumLineY, i, player);
		babyArrow.downScroll = ClientPrefs.data.downScroll;
		if (!isStoryMode && !skipArrowStartTween && !_skipStrumTween)
		{
			// babyArrow.y -= 10;
			babyArrow.alpha = 0;
			FlxTween.tween(babyArrow, {/*y: babyArrow.y + 10,*/ alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
		}
		else
			babyArrow.alpha = targetAlpha;

		if (player == 1)
		{
			if (hitboxArrowMode)
			{
				var playerArrowScale = isPixelStage? 1.2*daPixelZoom : 0.8;
				final ARROW_SPREAD = 30;
				babyArrow.scale.set(playerArrowScale,playerArrowScale);
				babyArrow.updateHitbox();
				babyArrow.x -= 25;
				if (i > 1)
					babyArrow.x += ARROW_SPREAD;
				else 
					babyArrow.x -= ARROW_SPREAD;
			}
			else if(!ClientPrefs.data.middleScroll){
				babyArrow.x += (FlxG.width-FlxG.initialWidth)/2;
			}
			playerStrums.add(babyArrow);
		}
		else
		{
			if (ClientPrefs.data.middleScroll)
			{
				babyArrow.x += 310;
				if (i >= middleLaneSplit)
				{ // Right half of the lane group
					babyArrow.x = FlxG.width - 310 - 168 - 100;
					if(hitboxArrowMode)
						babyArrow.x += 40;
					// babyArrow.x += FlxG.width / 2 + 25;
				}
				else if(hitboxArrowMode)
					babyArrow.x -= 90;
			}
			opponentStrums.add(babyArrow);
		}

		strumLineNotes.add(babyArrow);
		babyArrow.playerPosition();
		if (ClientPrefs.data.middleScroll && totalColumns > 4)
		{
			if (player == 1)
				babyArrow.x = getMiddleScrollPlayerX(i, totalColumns);
			else
				babyArrow.x = getMiddleScrollOpponentX(i, totalColumns);
		}
	}
}

private function remapNotesForKeyCount(keyCount:Int, boundaryTime:Float):Void
{
	// Only notes from the previous key-count era need clamping; future notes were
	// decoded per note time by generateSong and must keep their lane for later counts.
	var maxLane:Int = keyCount - 1;
	if (notes != null)
	{
		for (note in notes)
		{
			if (note == null) continue;
			var fromOldEra:Bool = note.strumTime <= boundaryTime + 0.001;
			if (!fromOldEra && note.isSustainNote && note.parent != null && note.parent.strumTime <= boundaryTime + 0.001)
				fromOldEra = true;
			if (fromOldEra && note.noteData > maxLane)
				note.setLaneData(maxLane);
		}
	}
}

private function refreshDefaultStrumVars():Void
{
	setOnScripts('activeKeyCount', totalColumns);
	setOnScripts('noteSwagWidth', Note.swagWidth);
	if (playerStrums != null)
	{
		for (i in 0...playerStrums.length)
		{
			setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
			setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
		}
		for (i in playerStrums.length...Song.MAX_KEY_COUNT)
		{
			setOnScripts('defaultPlayerStrumX' + i, 0);
			setOnScripts('defaultPlayerStrumY' + i, 0);
		}
	}
	if (opponentStrums != null)
	{
		for (i in 0...opponentStrums.length)
		{
			setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
			setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
		}
		for (i in opponentStrums.length...Song.MAX_KEY_COUNT)
		{
			setOnScripts('defaultOpponentStrumX' + i, 0);
			setOnScripts('defaultOpponentStrumY' + i, 0);
		}
	}
}

/** Keeps opponent arrows/notes hidden even if a modchart or effect tries to fade them in. */
private function hideOpponentStrumsIfDisabled():Void
{
	if (ClientPrefs.data.opponentStrums || opponentStrums == null) return;
	for (i in 0...opponentStrums.length)
	{
		var s:StrumNote = opponentStrums.members[i];
		if (s != null && s.alpha != 0) s.alpha = 0;
	}
}

/** Rebuilds both strum lines for the current totalColumns (optionally animating old arrows out / new in). */
private function rebuildStrumLines(animate:Bool):Void
{
	var oldMembers:Array<StrumNote> = [];
	for (s in strumLineNotes.members)
		if (s != null) oldMembers.push(s);

	for (s in oldMembers)
	{
		playerStrums.remove(s, true);
		opponentStrums.remove(s, true);
		strumLineNotes.remove(s, true);
	}
	playerStrums.clear();
	opponentStrums.clear();
	strumLineNotes.clear();

	if (oldMembers.length > 0)
	{
		if (animate && noteGroup != null)
		{
			var ghosts:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
			noteGroup.add(ghosts);
			for (s in oldMembers)
			{
				ghosts.add(s);
				FlxTween.cancelTweensOf(s);
				var ghost:StrumNote = s;
				FlxTween.tween(ghost.scale, {x: 0, y: 0}, 0.22, {
					ease: FlxEase.cubeIn,
					onComplete: function(_)
					{
						if (ghosts.members.contains(ghost))
							ghosts.remove(ghost, true);
						if (ghost != null && ghost.exists)
							ghost.destroy();
					}
				});
			}
			new FlxTimer().start(0.35, function(_)
			{
				if (ghosts != null)
				{
					if (ghosts.members.length > 0)
					{
						for (s in ghosts.members.copy())
						{
							ghosts.remove(s, true);
							if (s != null && s.exists) s.destroy();
						}
					}
					if (noteGroup != null && noteGroup.members.contains(ghosts))
						noteGroup.remove(ghosts, true);
					ghosts.destroy();
				}
			});
		}
		else
		{
			for (s in oldMembers)
			{
				FlxTween.cancelTweensOf(s);
				s.destroy();
			}
		}
	}

	_skipStrumTween = true;
	generateStaticArrows(0);
	generateStaticArrows(1);
	_skipStrumTween = false;

	if (animate)
	{
		for (s in strumLineNotes.members)
		{
			if (s == null) continue;
			var targetX:Float = s.scale.x;
			var targetY:Float = s.scale.y;
			s.scale.set(0, 0);
			FlxTween.tween(s.scale, {x: targetX, y: targetY}, 0.28, {ease: FlxEase.backOut});
		}
	}
}

/** Changes the active lane count mid-song, remapping present/future notes and rebuilding strums + hitbox. */
private function changeKeyCount(rawCount:Int, animate:Bool = true, ?boundaryTime:Null<Float> = null):Void
{
	var newCount:Int = Song.parseKeyCountValue(rawCount, -1);
	if (newCount < 0) return;
	if (newCount == totalColumns) return;

	var boundary:Float = boundaryTime != null ? boundaryTime : Conductor.songPosition;
	totalColumns = newCount;
	keysArray = ClientPrefs.getNoteKeys(totalColumns);
	strumsBlocked.resize(totalColumns);
	Note.configureMetrics(totalColumns, isHitboxArrowMode() ? 0.8 : 0.7);

	remapNotesForKeyCount(totalColumns, boundary);

	if (strumLineNotes.length > 0 || playerStrums.length > 0 || opponentStrums.length > 0)
	{
		rebuildStrumLines(animate);
		refreshDefaultStrumVars();
	}

	#if TOUCH_CONTROLS_ALLOWED
	if (hitbox != null)
	{
		var wasVisible:Bool = hitbox.visible;
		var needsDodge:Bool = (ClientPrefs.data.kbDodge || ClientPrefs.data.kbDodge2) && KBDodge.chartHasKBEvents();
		removeHitbox();
		addHitbox(false, needsDodge, totalColumns);
		hitbox.visible = wasVisible;
		hitbox.onButtonDown.add(onHintPress);
		hitbox.onButtonUp.add(onHintRelease);
	}
	#end
}

override function openSubState(SubState:FlxSubState)
{
	stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
	if (paused)
	{
		if (FlxG.sound.music != null)
		{
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}
		FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if (!tmr.finished)
			tmr.active = false);
		FlxTween.globalManager.forEach(function(twn:FlxTween) if (!twn.finished)
			twn.active = false);
	}

	super.openSubState(SubState);
}

public var canResync:Bool = true;

override function closeSubState()
{
	super.closeSubState();

	stagesFunc(function(stage:BaseStage) stage.closeSubState());
	if (paused)
	{
		if (FlxG.sound.music != null && !startingSong && canResync)
		{
			resyncVocals();
		}
		FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if (!tmr.finished)
			tmr.active = true);
		FlxTween.globalManager.forEach(function(twn:FlxTween) if (!twn.finished)
			twn.active = true);

		paused = false;
		callOnScripts('onResume');
		resetRPC(startTimer != null && startTimer.finished);
	}
}

// Hooks de focus disponibles para scripts en todas las builds
override public function onFocus():Void
{
	super.onFocus();
	callOnScripts('onFocus');
	#if DISCORD_ALLOWED
	if (!paused && health > 0)
	{
		resetRPC(Conductor.songPosition > 0.0);
	}
	#end
}

override public function onFocusLost():Void
{
	super.onFocusLost();
	callOnScripts('onFocusLost');
	#if DISCORD_ALLOWED
	if (!paused && health > 0 && autoUpdateRPC)
	{
		DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
	}
	#end
}

// Updating Discord Rich Presence.
public var autoUpdateRPC:Bool = true; // performance setting for custom RPC things

function resetRPC(?showTime:Bool = false)
{
	#if DISCORD_ALLOWED
	if (!autoUpdateRPC)
		return;

	if (showTime)
		DiscordClient.changePresence(detailsText, SONG.song
			+ " ("
			+ storyDifficultyText
			+ ")", iconP2.getCharacter(), true,
			songLength
			- Conductor.songPosition
			- ClientPrefs.data.noteOffset);
	else
		DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
	#end
}

function resyncVocals():Void
{
	if (finishTimer != null)
		return;


	FlxG.sound.music.play();
	#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
	Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;
	lastAudioClock = Conductor.songPosition;

	var checkVocals = [vocals, opponentVocals];
	for (voc in checkVocals)
	{
		if (FlxG.sound.music.time < vocals.length)
		{
			voc.time = FlxG.sound.music.time;
			#if FLX_PITCH voc.pitch = playbackRate; #end
			voc.play();
		}
		else
			voc.pause();
	}
}

public var paused:Bool = false;
public var canReset:Bool = true;

var startedCountdown:Bool = false;
var canPause:Bool = true;
var freezeCamera:Bool = false;
var allowDebugKeys:Bool = true;

override public function update(elapsed:Float)
{
	if (ClientPrefs.data.scriptHelper)
		backend.ScriptOptimizer.update(this);
	if (fogSprite != null)
	{
		fogSprite.visible = ClientPrefs.data.fogShader;
		fogSprite.alpha = ClientPrefs.data.fogIntensity;
	}

	if (!inCutscene && !paused && !freezeCamera)
	{
		FlxG.camera.followLerp = 0.04 * cameraSpeed * playbackRate;
		var bfAnim:String = boyfriend.getAnimationName();
		var idleAnim:Bool = (bfAnim.startsWith('idle') || bfAnim.startsWith('danceLeft') || bfAnim.startsWith('danceRight'));
		if (!startingSong && !endingSong && idleAnim)
		{
			boyfriendIdleTime += elapsed;
			if (boyfriendIdleTime >= 0.15)
			{ // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
				boyfriendIdled = true;
			}
		}
		else
		{
			boyfriendIdleTime = 0;
		}
	}
	else
		FlxG.camera.followLerp = 0;
	var runScripts:Bool = !ClientPrefs.data.optScriptSkip || hasScripts();
	if (runScripts)
		callOnScripts('onUpdate', [elapsed]);
	hideOpponentStrumsIfDisabled();

	super.update(elapsed);

	if (runScripts)
	{
		setOnScripts('curDecStep', curDecStep);
		setOnScripts('curDecBeat', curDecBeat);
	}

	if (botplayTxt != null && botplayTxt.visible)
	{
		botplaySine += 180 * elapsed;
		botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
	}

	if ((controls.PAUSE #if TOUCH_CONTROLS_ALLOWED || touchPad?.buttonP.justPressed #end#if android || FlxG.android.justReleased.BACK #end)
		&& startedCountdown
		&& canPause)
	{
		var ret:Dynamic = callOnScripts('onPause', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			openPauseMenu();
		}
	}

	if (!endingSong && !inCutscene && allowDebugKeys)
	{
		if (controls.justPressed('debug_1'))
			openChartEditor();
		else if (controls.justPressed('debug_2'))
			openCharacterEditor();
	}

	if (healthBar.bounds.max != null && health > healthBar.bounds.max)
		health = healthBar.bounds.max;

	updateIconsScale(elapsed);
	updateIconsPosition();

	if (startedCountdown && !paused)
	{
		// FIX DESYNC: en móvil el reloj del audio se congela unos frames y luego
		// salta de golpe. Antes el lerp sin límites seguía ese reloj a ciegas:
		// las notas se frenaban (reloj congelado) y luego llegaban rapidísimo
		// (salto acumulado). Ahora el tiempo SIEMPRE avanza con el frame y el
		// audio solo puede corregirlo poco a poco.
		var deltaMs:Float = elapsed * 1000 * playbackRate;
		Conductor.songPosition += deltaMs;

		var music = FlxG.sound.music;
		if (music != null && music.playing && Conductor.songPosition >= Conductor.offset)
		{
			var target:Float = music.time + Conductor.offset;

			// Solo corrige si el reloj de audio realmente avanzó este frame;
			// si se congeló, se ignora y se recupera cuando vuelva a moverse.
			if (target > lastAudioClock)
			{
				lastAudioClock = target;
				var lerped:Float = target + (Conductor.songPosition - target) * Math.exp(-elapsed * 5);

				// Nunca más lento que 75% ni más rápido que 150% en un frame:
				// las notas no se frenan en seco ni "vuelan" tras un salto.
				var maxBack:Float = Conductor.songPosition - deltaMs * 0.25;
				var maxFwd:Float = Conductor.songPosition + deltaMs * 0.5;
				Conductor.songPosition = FlxMath.bound(lerped, maxBack, maxFwd);
			}

			// Desync enorme (más de 1s): resincroniza de golpe, no queda otra.
			if (Math.abs(target - Conductor.songPosition) > 1000 * playbackRate)
			{
				Conductor.songPosition = target;
				lastAudioClock = target;
			}
		}
	}

	if (startingSong)
	{
		if (startedCountdown && Conductor.songPosition >= Conductor.offset)
			startSong();
		else if (!startedCountdown)
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
	}
	else if (!paused && updateTime)
	{
		var curTime:Float = Math.max(0, Conductor.songPosition - ClientPrefs.data.noteOffset);
		songPercent = (curTime / songLength);

		var songCalc:Float = (songLength - curTime);
		if (ClientPrefs.data.timeBarType == 'Time Elapsed')
			songCalc = curTime;

		var secondsTotal:Int = Math.floor(songCalc / 1000);
		if (secondsTotal < 0)
			secondsTotal = 0;

		if (ClientPrefs.data.timeBarType != 'Song Name' && secondsTotal != lastTimeShown)
		{
			lastTimeShown = secondsTotal;
			timeTxt.text = FlxStringUtil.formatTime(secondsTotal, false);
		}
	}

	if (camZooming)
	{
		FlxG.camera.zoom = FlxMath.lerp(defaultCamZoom, FlxG.camera.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
		camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
	}

	#if debug
	FlxG.watch.addQuick("secShit", curSection);
	FlxG.watch.addQuick("beatShit", curBeat);
	FlxG.watch.addQuick("stepShit", curStep);
	#end

	// RESET = Quick Game Over Screen
	if (!ClientPrefs.data.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong)
	{
		health = 0;
		deathReason = 'You die by pressing Reset';
	}
	doDeathCheck();

	if (unspawnHead < unspawnNotes.length)
	{
		var nextNote:Note = unspawnNotes[unspawnHead];
		var time:Float = spawnTime * playbackRate;
		if (songSpeed < 1)
			time /= songSpeed;
		if (nextNote.multSpeed < 1)
			time /= nextNote.multSpeed;

		// PERF: index head instead of shift() avoids O(n) copies per spawned note.
		while (unspawnHead < unspawnNotes.length && unspawnNotes[unspawnHead].strumTime - Conductor.songPosition < time)
		{
			var dunceNote:Note = unspawnNotes[unspawnHead++];
			notes.insert(0, dunceNote);
			dunceNote.spawned = true;

			#if LUA_ALLOWED
			// don't build the args array / indexOf when there are no Lua scripts
			if (luaArray != null && luaArray.length > 0)
				callOnLuas('onSpawnNote', [
					0, // recién insertada en notes[0]
					dunceNote.noteData,
					dunceNote.noteType,
					dunceNote.isSustainNote,
					dunceNote.strumTime
				]);
			#end
			callOnHScript('onSpawnNote', [dunceNote]);
		}

		// Drop the already spawned prefix in bulk; amortized O(1) per note.
		if (unspawnHead >= unspawnNotes.length)
		{
			unspawnNotes = [];
			unspawnHead = 0;
		}
		else if (unspawnHead >= 512)
		{
			unspawnNotes = unspawnNotes.slice(unspawnHead);
			unspawnHead = 0;
		}
	}

	if (generatedMusic)
	{
		if (!inCutscene)
		{
			if (!cpuControlled)
				keysCheck();
			else
				playerDance();

			if (notes.length > 0)
			{
				if (startedCountdown)
				{
					var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
					// PERF: reverse loop (same order as forEachAlive) without closure and safe when a note is removed.
					var noteIdx:Int = notes.length - 1;
					while (noteIdx >= 0)
					{
						var currentNoteIdx:Int = noteIdx;
						var daNote:Note = notes.members[noteIdx--];
						if (daNote == null || !daNote.exists || !daNote.alive)
							continue;

						var strumGroup:FlxTypedGroup<StrumNote> = playerStrums;
						if (!daNote.mustPress)
							strumGroup = opponentStrums;

						var laneIndex:Int = daNote.noteData;
						if (strumGroup.length > 0 && laneIndex >= strumGroup.length) laneIndex = strumGroup.length - 1;
						var strum:StrumNote = strumGroup.members[laneIndex];
						if (strum == null) continue;
						daNote.followStrumNote(strum, fakeCrochet, songSpeed / playbackRate);
						if (!daNote.mustPress && !ClientPrefs.data.opponentStrums)
							daNote.alpha = 0;

						if (daNote.mustPress)
						{
							if (cpuControlled
								&& !daNote.blockHit
								&& daNote.canBeHit
								&& (daNote.isSustainNote || daNote.strumTime <= Conductor.songPosition))
								goodNoteHit(daNote, currentNoteIdx);
						}
						else if (daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
							opponentNoteHit(daNote, currentNoteIdx);

						if (daNote.isSustainNote && strum.sustainReduce)
							daNote.clipToStrumNote(strum);

						// Kill extremely late notes and cause misses
						if (Conductor.songPosition - daNote.strumTime > noteKillOffset)
						{
							if (daNote.mustPress && !cpuControlled && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit))
								noteMiss(daNote, currentNoteIdx);

							daNote.active = daNote.visible = false;
							invalidateNote(daNote);
						}
					}
				}
				else
				{
					var resetIdx:Int = notes.length - 1;
					while (resetIdx >= 0)
					{
						var daNote:Note = notes.members[resetIdx--];
						if (daNote != null && daNote.exists && daNote.alive)
						{
							daNote.canBeHit = false;
							daNote.wasGoodHit = false;
						}
					}
				}
			}
		}
		checkEventNote();
	}

	#if debug
	if (!endingSong && !startingSong)
	{
		if (FlxG.keys.justPressed.ONE)
		{
			KillNotes();
			FlxG.sound.music.onComplete();
		}
		if (FlxG.keys.justPressed.TWO)
		{ // Go 10 seconds into the future :O
			setSongTime(Conductor.songPosition + 10000);
			clearNotesBefore(Conductor.songPosition);
		}
	}
	#end

	if (runScripts)
	{
		setOnScripts('botPlay', cpuControlled);
		callOnScripts('onUpdatePost', [elapsed]);
	}
	hideOpponentStrumsIfDisabled();

	#if debug
	if (FlxG.keys.justPressed.F1)
	{
		KillNotes();
		endSong();
	}
	#end
}

// Health icon updaters
function hasScripts():Bool
{
	#if LUA_ALLOWED
	if (luaArray != null && luaArray.length > 0)
		return true;
	#end
	#if HSCRIPT_ALLOWED
	if (hscriptArray != null && hscriptArray.length > 0)
		return true;
	#end
	return false;
}

public dynamic function updateIconsScale(elapsed:Float)
{
	if (ClientPrefs.data.extremeOptimization || iconP1 == null || iconP2 == null)
		return;
	// En reposo (escala 1) no hace falta recalcular nada
	if (!ClientPrefs.data.optIconScale || iconP1.scale.x != 1)
	{
		var mult1:Float = FlxMath.lerp(1, iconP1.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		if (ClientPrefs.data.optIconScale && Math.abs(mult1 - 1) < 0.001)
			mult1 = 1;
		iconP1.scale.set(mult1, mult1);
		iconP1.updateHitbox();
	}

	// En reposo (escala 1) no hace falta recalcular nada
	if (!ClientPrefs.data.optIconScale || iconP2.scale.x != 1)
	{
		var mult2:Float = FlxMath.lerp(1, iconP2.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		if (ClientPrefs.data.optIconScale && Math.abs(mult2 - 1) < 0.001)
			mult2 = 1;
		iconP2.scale.set(mult2, mult2);
		iconP2.updateHitbox();
	}
}

public dynamic function updateIconsPosition()
{
	if (ClientPrefs.data.extremeOptimization || iconP1 == null || iconP2 == null || healthBar == null)
		return;
	var iconOffset:Int = 26;
	iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
	iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
}

var iconsAnimations:Bool = true;

function set_health(value:Float):Float // You can alter how icon animations work here
{
	// Todo daño borra la causa; quien lo hace la escribe justo después
	if (value < health)
		deathReason = null;

	value = FlxMath.roundDecimal(value, 5); // Fix Float imprecision
	if (!iconsAnimations || healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
	{
		health = value;
		return health;
	}

	// update health bar
	health = value;
	var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max),
		healthBar.bounds.min, healthBar.bounds.max, 0, 100);
	healthBar.percent = (newPercent != null ? newPercent : 0);

	if(iconP1?.animation?.curAnim?.curFrame != null)
		iconP1.animation.curAnim.curFrame = (healthBar.percent < 20) ? 1 : 0; // If health is under 20%, change player icon to frame 1 (losing icon), otherwise, frame 0 (normal)
	if(iconP2?.animation?.curAnim?.curFrame != null)
		iconP2.animation.curAnim.curFrame = (healthBar.percent > 80) ? 1 : 0; // If health is over 80%, change opponent icon to frame 1 (losing icon), otherwise, frame 0 (normal)
	return health;
}

function openPauseMenu()
{
	FlxG.camera.followLerp = 0;
	persistentUpdate = false;
	persistentDraw = true;
	paused = true;

	if (FlxG.sound.music != null)
	{
		FlxG.sound.music.pause();
		vocals.pause();
		opponentVocals.pause();
	}
	if (!cpuControlled)
	{
		for (note in playerStrums)
			if (note.animation.curAnim != null && note.animation.curAnim.name != 'static')
			{
				note.playAnim('static');
				note.resetAnim = 0;
			}
	}
	openSubState(new PauseSubState());

	#if DISCORD_ALLOWED
	if (autoUpdateRPC)
		DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
	#end
}

public function openChartEditor()
{
	canResync = false;
	FlxG.camera.followLerp = 0;
	persistentUpdate = false;
	paused = true;

	if (FlxG.sound.music != null)
		FlxG.sound.music.stop();
	if (vocals != null)
		vocals.pause();
	if (opponentVocals != null)
		opponentVocals.pause();

	#if DISCORD_ALLOWED
	DiscordClient.changePresence("Chart Editor", null, null, true);
	DiscordClient.resetClientID();
	#end

	MusicBeatState.switchState(new ChartingState(!chartingMode));
	chartingMode = true;
}

function openCharacterEditor()
{
	canResync = false;
	FlxG.camera.followLerp = 0;
	persistentUpdate = false;
	paused = true;

	if (FlxG.sound.music != null)
		FlxG.sound.music.stop();
	if (vocals != null)
		vocals.pause();
	if (opponentVocals != null)
		opponentVocals.pause();

	#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
	MusicBeatState.switchState(new CharacterEditorState(SONG.player2));
}

public var isDead:Bool = false; // Don't mess with this on Lua!!!
public var gameOverTimer:FlxTimer;

function doDeathCheck(?skipHealthCheck:Bool = false)
{
	if (backend.Cheats.infiniteHealth() && !isDead)
	{
		if (health < 0.1)
			health = 0.1;
		return false;
	}
	if (((skipHealthCheck && instakillOnMiss) || health <= 0) && !practiceMode && !isDead && gameOverTimer == null)
	{
		var ret:Dynamic = callOnScripts('onGameOver', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			FlxG.animationTimeScale = 1;
			boyfriend.stunned = true;
			if (kbDodge2 != null)
				kbDodge2.onGameOver();
			objects.FakeWindow.close();
			deathCounter++;

			paused = true;
			canResync = false;
			canPause = false;
			#if VIDEOS_ALLOWED
			if (videoCutscene != null)
			{
				videoCutscene.destroy();
				videoCutscene = null;
			}
			#end

			persistentUpdate = false;
			persistentDraw = false;
			FlxTimer.globalManager.clear();
			FlxTween.globalManager.clear();
			FlxG.camera.filters = [];
			if (camFog != null) camFog.visible = false;

			if (GameOverSubstate.deathDelay > 0)
			{
				gameOverTimer = new FlxTimer().start(GameOverSubstate.deathDelay, function(_)
				{
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					openSubState(new GameOverSubstate(boyfriend));
					gameOverTimer = null;
				});
			}
			else
			{
				vocals.stop();
				opponentVocals.stop();
				FlxG.sound.music.stop();
				openSubState(new GameOverSubstate(boyfriend));
			}

			// MusicBeatState.switchState(new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));

			#if DISCORD_ALLOWED
			// Game Over doesn't get his its variable because it's only used here
			if (autoUpdateRPC)
				DiscordClient.changePresence("Game Over - " + detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
			#end
			isDead = true;
			return true;
		}
	}
	return false;
}

public function checkEventNote()
{
	while (eventHead < eventNotes.length)
	{
		var eventNote:EventNote = eventNotes[eventHead];
		var leStrumTime:Float = eventNote.strumTime;
		if (Conductor.songPosition < leStrumTime)
		{
			return;
		}

		var value1:String = '';
		if (eventNote.value1 != null)
			value1 = eventNote.value1;

		var value2:String = '';
		if (eventNote.value2 != null)
			value2 = eventNote.value2;

		eventHead++;
		triggerEvent(eventNote.event, value1, value2, leStrumTime);

		if (eventHead >= eventNotes.length)
		{
			eventNotes = [];
			eventHead = 0;
		}
		else if (eventHead >= 128)
		{
			eventNotes = eventNotes.slice(eventHead);
			eventHead = 0;
		}
	}
}

public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float)
{
		// Error 404: efecto de ventana
		objects.FakeWindow.onEvent(eventName, value1);

	var flValue1:Null<Float> = Std.parseFloat(value1);
	var flValue2:Null<Float> = Std.parseFloat(value2);
	if (Math.isNaN(flValue1))
		flValue1 = null;
	if (Math.isNaN(flValue2))
		flValue2 = null;

	// Al saltar tiempo, las sierras que quedaron atrás no deben atacar de golpe
	var skipped:Bool = Conductor.songPosition - strumTime > 1500 && (eventName.startsWith('KB_') || eventName == 'Careless_Alert');

	if (!skipped && kbDodge != null && KBDodge.isKBEvent(eventName))
		kbDodge.onEvent(eventName, value1, value2);
	if (!skipped && kbDodge2 != null && KBDodge2.isKBEvent(eventName))
		kbDodge2.onEvent(eventName, value1, value2);

	switch (eventName)
	{
		case 'Hey!':
			var value:Int = 2;
			switch (value1.toLowerCase().trim())
			{
				case 'bf' | 'boyfriend' | '0':
					value = 0;
				case 'gf' | 'girlfriend' | '1':
					value = 1;
			}

			if (flValue2 == null || flValue2 <= 0)
				flValue2 = 0.6;

			if (value != 0)
			{
				if (dad.curCharacter.startsWith('gf'))
				{ // Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
					dad.playAnim('cheer', true);
					dad.specialAnim = true;
					dad.heyTimer = flValue2;
				}
				else if (gf != null)
				{
					gf.playAnim('cheer', true);
					gf.specialAnim = true;
					gf.heyTimer = flValue2;
				}
			}
			if (value != 1)
			{
				boyfriend.playAnim('hey', true);
				boyfriend.specialAnim = true;
				boyfriend.heyTimer = flValue2;
			}

		case 'Set GF Speed':
			if (flValue1 == null || flValue1 < 1)
				flValue1 = 1;
			gfSpeed = Math.round(flValue1);

		case 'Add Camera Zoom':
			if (ClientPrefs.data.camZooms && FlxG.camera.zoom < 1.35)
			{
				if (flValue1 == null)
					flValue1 = 0.015;
				if (flValue2 == null)
					flValue2 = 0.03;

				FlxG.camera.zoom += flValue1;
				camHUD.zoom += flValue2;
			}

		case 'Play Animation':
			// trace('Anim to play: ' + value1);
			var char:Character = dad;
			switch (value2.toLowerCase().trim())
			{
				case 'bf' | 'boyfriend':
					char = boyfriend;
				case 'gf' | 'girlfriend':
					char = gf;
				default:
					if (flValue2 == null)
						flValue2 = 0;
					switch (Math.round(flValue2))
					{
						case 1: char = boyfriend;
						case 2: char = gf;
					}
			}

			if (char != null)
			{
				char.playAnim(value1, true);
				char.specialAnim = true;
			}

		case 'Camera Follow Pos':
			if (camFollow != null)
			{
				isCameraOnForcedPos = false;
				if (flValue1 != null || flValue2 != null)
				{
					isCameraOnForcedPos = true;
					if (flValue1 == null)
						flValue1 = 0;
					if (flValue2 == null)
						flValue2 = 0;
					camFollow.x = flValue1;
					camFollow.y = flValue2;
				}
			}

		case 'Alt Idle Animation':
			var char:Character = dad;
			switch (value1.toLowerCase().trim())
			{
				case 'gf' | 'girlfriend':
					char = gf;
				case 'boyfriend' | 'bf':
					char = boyfriend;
				default:
					var val:Int = Std.parseInt(value1);
					if (Math.isNaN(val))
						val = 0;

					switch (val)
					{
						case 1: char = boyfriend;
						case 2: char = gf;
					}
			}

			if (char != null)
			{
				char.idleSuffix = value2;
				char.recalculateDanceIdle();
			}

		case 'Screen Shake':
			var valuesArray:Array<String> = [value1, value2];
			var targetsArray:Array<FlxCamera> = [camGame, camHUD];
			for (i in 0...targetsArray.length)
			{
				var split:Array<String> = valuesArray[i].split(',');
				var duration:Float = 0;
				var intensity:Float = 0;
				if (split[0] != null)
					duration = Std.parseFloat(split[0].trim());
				if (split[1] != null)
					intensity = Std.parseFloat(split[1].trim());
				if (Math.isNaN(duration))
					duration = 0;
				if (Math.isNaN(intensity))
					intensity = 0;

				if (duration > 0 && intensity != 0)
				{
					targetsArray[i].shake(intensity, duration);
				}
			}

		case 'Change Character':
			var charType:Int = 0;
			switch (value1.toLowerCase().trim())
			{
				case 'gf' | 'girlfriend':
					charType = 2;
				case 'dad' | 'opponent':
					charType = 1;
				default:
					charType = Std.parseInt(value1);
					if (Math.isNaN(charType)) charType = 0;
			}

			switch (charType)
			{
				case 0:
					if (boyfriend.curCharacter != value2)
					{
						if (!boyfriendMap.exists(value2))
						{
							addCharacterToList(value2, charType);
						}

						var lastAlpha:Float = boyfriend.alpha;
						var oldBoyfriend:Character = boyfriend;
						boyfriend.shader = null; // ? remove the shader
						boyfriend = boyfriendMap.get(value2);
						// Replace the active slot so future sections referencing it keep the new character.
						if (activePlayerIndex >= 0 && activePlayerIndex < playerCharacters.length)
							playerCharacters[activePlayerIndex] = boyfriend;
						if (activePlayerIndex >= 0 && activePlayerIndex < playerNames.length)
							playerNames[activePlayerIndex] = boyfriend.curCharacter;
						if (oldBoyfriend != null && oldBoyfriend != boyfriend)
						{
							oldBoyfriend.visible = false;
							oldBoyfriend.active = false;
						}
						boyfriend.alpha = lastAlpha;
						updateCharacterVisibility();
						iconP1.changeIcon(boyfriend.healthIcon);
					}
					setOnScripts('boyfriendName', boyfriend.curCharacter);

				case 1:
					if (dad.curCharacter != value2)
					{
						if (!dadMap.exists(value2))
						{
							addCharacterToList(value2, charType);
						}

						var lastAlpha:Float = dad.alpha;
						var oldDad:Character = dad;
						dad.shader = null; // ? remove the shader
						dad = dadMap.get(value2);
						if (activeOpponentIndex >= 0 && activeOpponentIndex < opponentCharacters.length)
							opponentCharacters[activeOpponentIndex] = dad;
						if (activeOpponentIndex >= 0 && activeOpponentIndex < opponentNames.length)
							opponentNames[activeOpponentIndex] = dad.curCharacter;
						if (oldDad != null && oldDad != dad)
						{
							oldDad.visible = false;
							oldDad.active = false;
						}
						dad.alpha = lastAlpha;
						updateCharacterVisibility();
						iconP2.changeIcon(dad.healthIcon);
					}
					setOnScripts('dadName', dad.curCharacter);

				case 2:
					if (gf != null)
					{
						if (gf.curCharacter != value2)
						{
							if (!gfMap.exists(value2))
							{
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = gf.alpha;
							gf.shader = null; // ? remove the shader
							gf.alpha = 0.00001;
							gf = gfMap.get(value2);
							gf.alpha = lastAlpha;
						}
						setOnScripts('gfName', gf.curCharacter);
					}
			}
			reloadHealthBarColors();

		case 'Change Scroll Speed':
			if (songSpeedType != "constant")
			{
				if (flValue1 == null)
					flValue1 = 1;
				if (flValue2 == null)
					flValue2 = 0;

				var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed') * flValue1;
				if (flValue2 <= 0)
					songSpeed = newValue;
				else
					songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {
						ease: FlxEase.linear,
						onComplete: function(twn:FlxTween)
						{
							songSpeedTween = null;
						}
					});
			}

		case 'Set Property':
			try
			{
				var trueValue:Dynamic = value2.trim();
				if (trueValue == 'true' || trueValue == 'false')
					trueValue = trueValue == 'true';
				else if (flValue2 != null)
					trueValue = flValue2;
				else
					trueValue = value2;

				var split:Array<String> = value1.split('.');
				if (split.length > 1)
				{
					LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1], trueValue);
				}
				else
				{
					LuaUtils.setVarInArray(this, value1, trueValue);
				}
			}
			catch (e:Dynamic)
			{
				var errorMsg = "";
				if (e.message != null)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if (len <= 0)
						len = e.message.length;
					errorMsg = e.message.substr(0, len);
				}
				#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
				addTextToDebug('ERROR ("Set Property" Event) - ' + errorMsg, FlxColor.RED);
				#else
				FlxG.log.warn('ERROR ("Set Property" Event) - ' + errorMsg);
				#end
			}

		case 'Play Sound':
			if (flValue2 == null)
				flValue2 = 1;
			FlxG.sound.play(Paths.sound(value1), flValue2);

		case Song.CHANGE_KEY_COUNT_EVENT:
			var newKeyCount:Int = Song.parseKeyCountValue(value1, -1);
			if (newKeyCount > 0 && !(_initialKeyStartTime > 0 && strumTime + 1 < _initialKeyStartTime))
				changeKeyCount(newKeyCount, true, strumTime);
	}

	stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
	callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
}

public function moveCameraSection(?sec:Null<Int>):Void
{
	if (sec == null)
		sec = curSection;
	if (sec < 0)
		sec = 0;

	if (SONG.notes[sec] == null)
		return;

	// Switch the active BF/opponent for this section before aiming the camera.
	applyActiveCharactersForSection(sec);

	if (gf != null && SONG.notes[sec].gfSection)
	{
		moveCameraToGirlfriend();
		callOnScripts('onMoveCamera', ['gf']);
		return;
	}

	var isDad:Bool = (SONG.notes[sec].mustHitSection != true);
	moveCamera(isDad);
	if (isDad)
		callOnScripts('onMoveCamera', ['dad']);
	else
		callOnScripts('onMoveCamera', ['boyfriend']);
}

public function moveCameraToGirlfriend()
{
	camFollow.setPosition(gf.getMidpoint().x, gf.getMidpoint().y);
	camFollow.x += gf.cameraPosition[0] + girlfriendCameraOffset[0];
	camFollow.y += gf.cameraPosition[1] + girlfriendCameraOffset[1];
	tweenCamIn();
}

var cameraTwn:FlxTween;

public function moveCamera(isDad:Bool)
{
	if (isDad)
	{
		if (dad == null)
			return;
		camFollow.setPosition(dad.getMidpoint().x + 150, dad.getMidpoint().y - 100);
		camFollow.x += dad.cameraPosition[0] + opponentCameraOffset[0];
		camFollow.y += dad.cameraPosition[1] + opponentCameraOffset[1];
		tweenCamIn();
	}
	else
	{
		if (boyfriend == null)
			return;
		camFollow.setPosition(boyfriend.getMidpoint().x - 100, boyfriend.getMidpoint().y - 100);
		camFollow.x -= boyfriend.cameraPosition[0] - boyfriendCameraOffset[0];
		camFollow.y += boyfriend.cameraPosition[1] + boyfriendCameraOffset[1];

		if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1)
		{
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {
				ease: FlxEase.elasticInOut,
				onComplete: function(twn:FlxTween)
				{
					cameraTwn = null;
				}
			});
		}
	}
}

public function tweenCamIn()
{
	if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1.3)
	{
		cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {
			ease: FlxEase.elasticInOut,
			onComplete: function(twn:FlxTween)
			{
				cameraTwn = null;
			}
		});
	}
}

public function finishSong(?ignoreNoteOffset:Bool = false):Void
{
	updateTime = false;
	FlxG.sound.music.volume = 0;

	vocals.volume = 0;
	vocals.pause();
	opponentVocals.volume = 0;
	opponentVocals.pause();

	if (ClientPrefs.data.noteOffset <= 0 || ignoreNoteOffset)
	{
		endCallback();
	}
	else
	{
		finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer)
		{
			endCallback();
		});
	}
}

public var transitioning = false;

public function endSong()
{
	#if TOUCH_CONTROLS_ALLOWED
	hitbox.visible = false;
	#if !android
	if (touchPad != null)
		touchPad.visible = false;
	#end
	#end
	// Should kill you if you tried to cheat
	if (!startingSong)
	{
		// PERF: plain loop instead of forEachAlive closure.
		var endNoteIdx:Int = notes.length - 1;
		while (endNoteIdx >= 0)
		{
			var noteToCheck:Note = notes.members[endNoteIdx--];
			if (noteToCheck != null && noteToCheck.exists && noteToCheck.alive && noteToCheck.strumTime < songLength - Conductor.safeZoneOffset)
				health -= 0.05 * healthLoss;
		}
		for (i in unspawnHead...unspawnNotes.length)
		{
			var daNote:Note = unspawnNotes[i];
			if (daNote != null && daNote.strumTime < songLength - Conductor.safeZoneOffset)
				health -= 0.05 * healthLoss;
		}

		if (health <= 0)
			deathReason = 'You die by leaving Notes without hitting them';
		if (doDeathCheck())
		{
			return false;
		}
	}

	timeBar.visible = false;
	timeTxt.visible = false;
	canPause = false;
	endingSong = true;
	setOnScripts('endedSong', true);
	camZooming = false;
	inCutscene = false;
	updateTime = false;

	deathCounter = 0;
	seenCutscene = false;

	#if ACHIEVEMENTS_ALLOWED
	var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
	checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie', 'debugger']);
	#end

	var ret:Dynamic = callOnScripts('onEndSong', null, true);
	var accPts = ratingPercent * totalPlayed;
	if (ret != LuaUtils.Function_Stop && !transitioning)
	{
		var tempActiveTallises = {
			score: songScore,
			accPoints: accPts,

			sick: ratingsData[0].hits + ratingsData[1].hits,
			good: ratingsData[2].hits,
			bad: ratingsData[3].hits,
			shit: ratingsData[4].hits,
			missed: songMisses,
			combo: combo,
			maxCombo: maxCombo,
			totalNotesHit: totalPlayed,
			totalNotes: 69,
		};

		playbackRate = 1;

		if (chartingMode)
		{
			openChartEditor();
			return false;
		}

		if (isStoryMode)
		{
			campaignScore += songScore;
			campaignMisses += songMisses;
			campaignSaveData = FunkinTools.combineTallies(campaignSaveData, tempActiveTallises);

			storyPlaylist.remove(storyPlaylist[0]);

			#if !switch
			// !! We have to save the score for current song BEFORE loading the next one
			if (!usedPauseHelp && !ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay'))
			{
				var percent:Float = ratingPercent;
				if (Math.isNaN(percent))
					percent = 0;
				Highscore.saveScore(SONG.song, songScore, storyDifficulty, percent, songMisses == 0);
			}
			#end

			if (storyPlaylist.length <= 0)
			{
				var prevScore = Highscore.getWeekScore(WeekData.weeksList[storyWeek], storyDifficulty);
				var wasFC = Highscore.getWeekFC(WeekData.weeksList[storyWeek], storyDifficulty);
				var prevAcc = Highscore.getWeekAccuracy(WeekData.weeksList[storyWeek], storyDifficulty);

				var prevRank = Scoring.calculateRankFromData(prevScore, prevAcc, wasFC);
				// FlxG.sound.playMusic(Paths.music('freakyMenu'));
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;

				// if ()
				if (!usedPauseHelp && !ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay'))
				{
					StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);

					var weekAccuracy = FlxMath.bound(campaignSaveData.accPoints / campaignSaveData.totalNotesHit, 0, 1);
					var comboBreakCount = campaignSaveData.missed+campaignSaveData.bad+campaignSaveData.shit;
					Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty, weekAccuracy, comboBreakCount == 0);

					FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
					FlxG.save.flush();
				}
				zoomIntoResultsScreen(prevScore < campaignSaveData.score, campaignSaveData, prevRank);
				campaignSaveData = FunkinTools.newTali();

				changedDifficulty = false;
				usedPauseHelp = false;
			}
			else
			{
				var difficulty:String = Difficulty.getFilePath();

				trace('LOADING NEXT SONG');
				trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

				FlxTransitionableState.skipNextTransIn = true;
				FlxTransitionableState.skipNextTransOut = true;
				prevCamFollow = camFollow;

				Song.loadFromJson(PlayState.storyPlaylist[0] + difficulty, PlayState.storyPlaylist[0]);
				FlxG.sound.music.stop();

				canResync = false;
				LoadingState.prepareToSong();
				LoadingState.loadAndSwitchState(new PlayState(), false);
			}
		}
		else
		{
			trace('WENT BACK TO FREEPLAY??');
			var wasFC = Highscore.getFCState(curSong, PlayState.storyDifficulty);
			var prevScore = Highscore.getScore(curSong, PlayState.storyDifficulty);
			var prevAcc = Highscore.getRating(curSong, PlayState.storyDifficulty);

			var prevRank = Scoring.calculateRankFromData(prevScore, prevAcc, wasFC);

			#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

			canResync = false;
			zoomIntoResultsScreen(prevScore < tempActiveTallises.score, tempActiveTallises, prevRank);
			changedDifficulty = false;

			#if !switch
			if (!usedPauseHelp && !ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay'))
			{
				var percent:Float = ratingPercent;
				if (Math.isNaN(percent))
					percent = 0;
				var comboBreakCount = tempActiveTallises.missed+tempActiveTallises.bad+tempActiveTallises.shit;
				Highscore.saveScore(SONG.song, songScore, storyDifficulty, percent, comboBreakCount == 0);
			}
			#end
		}

		transitioning = true;
	}
	return true;
}

/**
	 * Play the camera zoom animation and then move to the results screen once it's done.
	 */
function zoomIntoResultsScreen(isNewHighscore:Bool, scoreData:SaveScoreData, prevScoreRank:ScoringRank):Void
{
	var botplay = ClientPrefs.getGameplaySetting('botplay');
	if (!ClientPrefs.data.vsliceResults || botplay)
	{
		var resultingAccuracy = Math.min(1, scoreData.accPoints / scoreData.totalNotesHit);
		var comboBreakCount = scoreData.missed+scoreData.bad+scoreData.shit;
		var fpRank = Scoring.calculateRankFromData(scoreData.score, resultingAccuracy, comboBreakCount== 0) ?? SHIT;
		if (isNewHighscore && !isStoryMode && !backend.Cheats.active())
		{
			camOther.fade(FlxColor.BLACK, 0.6, false, () ->
			{
				FlxTransitionableState.skipNextTransOut = true;
				FlxG.switchState(() -> ClientPrefs.data.oldFreeplay ? FreeplayStateSelector.create() : FreeplayState.build({
					{
						fromResults: {
							oldRank: prevScoreRank,
							newRank: fpRank,
							songId: curSong,
							difficultyId: Difficulty.getString(),
							playRankAnim: !botplay
						}
					}
				}));
			});
		}
		else if (!isStoryMode)
		{
			openSubState(new StickerSubState(null, (sticker) -> ClientPrefs.data.oldFreeplay ? FreeplayStateSelector.create() : FreeplayState.build({
				{
					fromResults: {
						oldRank: null,
						playRankAnim: false,
						newRank: fpRank,
						songId: curSong,
						difficultyId: Difficulty.getString()
					}
				}
			}, sticker)));
		}
		else
		{
			openSubState(new StickerSubState(null, (sticker) -> new StoryMenuState(sticker)));
		}
		return;
	}
	trace('WENT TO RESULTS SCREEN!');

	// If the opponent is GF, zoom in on the opponent.
	// Else, if there is no GF, zoom in on BF.
	// Else, zoom in on GF.
	var targetDad:Bool = dad != null && dad.curCharacter == 'gf';
	var targetBF:Bool = gf == null && !targetDad;

	if (targetBF)
	{
		FlxG.camera.follow(boyfriend, null, 0.05);
	}
	else if (targetDad)
	{
		FlxG.camera.follow(dad, null, 0.05);
	}
	else
	{
		FlxG.camera.follow(gf, null, 0.05);
	}

	// TODO: Make target offset configurable.
	// In the meantime, we have to replace the zoom animation with a fade out.
	FlxG.camera.targetOffset.y -= 350;
	FlxG.camera.targetOffset.x += 20;

	// Replace zoom animation with a fade out for now.
	FlxG.camera.fade(FlxColor.BLACK, 0.6);

	FlxTween.tween(camHUD, {alpha: 0}, 0.6, {
		onComplete: function(_)
		{
			moveToResultsScreen(isNewHighscore, scoreData, prevScoreRank);
		}
	});

	// Zoom in on Girlfriend (or BF if no GF)
	new FlxTimer().start(0.8, function(_)
	{
		if (targetBF)
		{
			boyfriend.animation.play('hey');
		}
		else if (targetDad)
		{
			dad.animation.play('cheer');
		}
		else
		{
			gf.animation.play('cheer');
		}

		// Zoom over to the Results screen.
		// TODO: Re-enable this.
		/*
						  FlxTween.tween(FlxG.camera, {zoom: 1200}, 1.1,
				{
				  ease: FlxEase.expoIn,
				});
			 */
	});
}

/**
	 * Move to the results screen right goddamn now.
	 */
function moveToResultsScreen(isNewHighscore:Bool, scoreData:SaveScoreData, prevScoreRank:ScoringRank):Void
{
	persistentUpdate = false;

	var modManifest = Mods.getPack();
	var fpText = modManifest != null ? '${curSong} from ${modManifest.name}' : curSong;
	// Mods.loadTopMod();

	vocals.stop();
	camHUD.alpha = 1;

	var res:ResultState = new ResultState({
		storyMode: isStoryMode,
		songId: curSong,
		difficultyId: Difficulty.getString(),
		title: isStoryMode ? ('${storyCampaignTitle}') : fpText,
		scoreData: scoreData,
		prevScoreRank: prevScoreRank,
		isNewHighscore: isNewHighscore,
		characterId: SONG.player1
	});
	this.persistentDraw = false;
	openSubState(res);
}

////////////////////////////////////////
public function KillNotes()
{
	while (notes.length > 0)
	{
		var daNote:Note = notes.members[0];
		daNote.active = false;
		daNote.visible = false;
		invalidateNote(daNote);
	}
	unspawnNotes = [];
	unspawnHead = 0;
	eventNotes = [];
	eventHead = 0;
}

public var totalPlayed:Int = 0;
public var totalNotesHit:Float = 0.0;

public var showCombo:Bool = false;
public var showComboNum:Bool = true;
public var showRating:Bool = true;

// Stores Ratings and Combo Sprites in a group
public var comboGroup:FlxSpriteGroup;
// Ratings personalizados (objects/CustomRating.hx)
var customRating:objects.CustomRating;

// Medidor de ms: un solo texto reutilizado en cada nota
var msText:FlxText;
var msTween:FlxTween;
var lastTimeShown:Int = -1;
// Stores HUD Objects in a Group
public var uiGroup:FlxSpriteGroup;
// Stores Note Objects in a Group
public var noteGroup:FlxTypedGroup<FlxBasic>;

private function cachePopUpScore()
{
	var uiPrefix:String = '';
	var uiPostfix:String = '';
	if (stageUI != "normal")
	{
		uiPrefix = '${stageUI}UI/';
		if (PlayState.isPixelStage)
			uiPostfix = '-pixel';
	}

	if (ClientPrefs.data.popUpRating)
	{
		for (rating in ratingsData)
			Paths.image(uiPrefix + rating.image + uiPostfix);
		for (i in 0...10)
			Paths.image(uiPrefix + 'num' + i + uiPostfix);
	}
}

// Negativo = temprano, positivo = tarde
private function showNoteMs(ms:Float):Void
{
	var value:Float = Math.round(ms * 10) / 10;
	msText.text = (value > 0 ? '+' : '') + value + ' ms';
	msText.color = Math.abs(ms) <= ClientPrefs.data.epicWindow ? FlxColor.CYAN : (value < 0 ? FlxColor.ORANGE : FlxColor.YELLOW);
	if (msTween != null)
		msTween.cancel();
	msText.alpha = 1;
	msTween = FlxTween.tween(msText, {alpha: 0}, 0.2, {startDelay: 0.5});
}

// Los carteles de rating, combo y números se reutilizan: crear sprites nuevos en cada nota daba tirones
var popupPool:Array<FlxSprite> = [];

// PERF: caché de gráficos de los carteles por canción. Paths.image hace varias
// concatenaciones de string y búsquedas en mapas por llamada, y popUpScore corre
// con cada nota acertada; así cada gráfico se resuelve una sola vez.
var popupUiKey:String = null;
var popupPrefix:String = '';
var popupPostfix:String = '';
var popupRatingGfx:Map<String, FlxGraphic> = new Map();
var popupComboGfx:FlxGraphic = null;
var popupNumGfx:Array<FlxGraphic> = [for (i in 0...10) null];
var popupDigitBuf:Array<Int> = [0, 0, 0, 0];

function popupRating(image:String):FlxGraphic
{
	var gfx:FlxGraphic = popupRatingGfx.get(image);
	if (gfx == null)
	{
		gfx = Paths.image(popupPrefix + image + popupPostfix);
		popupRatingGfx.set(image, gfx);
	}
	return gfx;
}

function popupNum(digit:Int):FlxGraphic
{
	var gfx:FlxGraphic = popupNumGfx[digit];
	if (gfx == null)
	{
		gfx = Paths.image(popupPrefix + 'num' + digit + popupPostfix);
		popupNumGfx[digit] = gfx;
	}
	return gfx;
}

function getPopup():FlxSprite
{
	for (spr in popupPool)
		if (!spr.exists)
		{
			spr.revive();
			spr.setPosition();
			spr.velocity.set();
			spr.acceleration.set();
			spr.scale.set(1, 1);
			spr.alpha = 1;
			spr.visible = true;
			return spr;
		}
	var spr:FlxSprite = new FlxSprite();
	popupPool.push(spr);
	return spr;
}

function releasePopup(spr:FlxSprite):Void
{
	FlxTween.cancelTweensOf(spr);
	comboGroup.remove(spr, true);
	spr.kill();
}

private function popUpScore(note:Note = null):Void
{
	var noteDiff:Float = Math.abs(note.strumTime - Conductor.songPosition + ClientPrefs.data.ratingOffset);
	vocals.volume = 1;

	if ((!ClientPrefs.data.comboStacking || ClientPrefs.data.centerRatings) && comboGroup.members.length > 0)
	{
		for (spr in comboGroup.members.copy())
			if (spr != null)
				releasePopup(spr);
	}

	var placement:Float = FlxG.width * 0.35;
	var score:Int = 350;

	// tryna do MS based judgment due to popular demand
	var daRating:Rating = Conductor.judgeNote(ratingsData, noteDiff / playbackRate);

	if (msText != null && !cpuControlled && !ClientPrefs.data.hideHud)
		showNoteMs((Conductor.songPosition - note.strumTime - ClientPrefs.data.ratingOffset) / playbackRate);

	if (!ClientPrefs.data.keepComboOnBad && (daRating.name == "bad" || daRating.name == "shit")) combo = 0; //V-Slice combo thingy

	totalNotesHit += daRating.ratingMod;
	note.ratingMod = daRating.ratingMod;
	if (!note.ratingDisabled)
		daRating.hits++;
	note.rating = daRating.name;
	score = daRating.score;

	if (daRating.noteSplash && !note.noteSplashData.disabled)
		spawnNoteSplashOnNote(note);

	if (!practiceMode && !cpuControlled)
	{
		songScore += score;
		if (!note.ratingDisabled)
		{
			songHits++;
			totalPlayed++;
			RecalculateRating(false);
		}
	}

	var uiPrefix:String = "";
	var uiPostfix:String = '';
	var antialias:Bool = ClientPrefs.data.antialiasing;

	if (stageUI != "normal")
	{
		uiPrefix = '${stageUI}UI/';
		if (PlayState.isPixelStage)
			uiPostfix = '-pixel';
		antialias = !isPixelStage;
	}

	// PERF: resetea la caché solo cuando cambia el skin del HUD (una vez por canción)
	var uiKey:String = uiPrefix + uiPostfix;
	if (uiKey != popupUiKey)
	{
		popupUiKey = uiKey;
		popupPrefix = uiPrefix;
		popupPostfix = uiPostfix;
		popupRatingGfx.clear();
		popupComboGfx = null;
		for (i in 0...popupNumGfx.length)
			popupNumGfx[i] = null;
	}

	// Si los tres están ocultos (CustomRating), no crea sprites ni tweens en cada nota
	if (ClientPrefs.data.popUpRating && (showRating || showCombo || showComboNum))
	{
		var rating:FlxSprite = getPopup();
		rating.loadGraphic(popupRating(daRating.image));
		rating.screenCenter();
		rating.x = placement - 40;
		rating.y -= 60;
		rating.acceleration.y = 550 * playbackRate * playbackRate;
		rating.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
		rating.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
		rating.visible = (!ClientPrefs.data.hideHud && showRating);
		rating.x += ClientPrefs.data.comboOffset[0];
		rating.y -= ClientPrefs.data.comboOffset[1];
		rating.antialiasing = antialias;

		if (popupComboGfx == null)
			popupComboGfx = Paths.image(popupPrefix + 'combo' + popupPostfix);
		var comboSpr:FlxSprite = getPopup().loadGraphic(popupComboGfx);
		comboSpr.screenCenter();
		comboSpr.x = placement;
		comboSpr.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
		comboSpr.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
		comboSpr.visible = (!ClientPrefs.data.hideHud && showCombo);
		comboSpr.x += ClientPrefs.data.comboOffset[0];
		comboSpr.y -= ClientPrefs.data.comboOffset[1];
		comboSpr.antialiasing = antialias;
		comboSpr.y += 60;
		comboSpr.velocity.x += FlxG.random.int(1, 10) * playbackRate;
		comboGroup.add(rating);

		if (!PlayState.isPixelStage)
		{
			rating.setGraphicSize(Std.int(rating.width * 0.7));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.7));
		}
		else
		{
			rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.85));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.85));
		}

		comboSpr.updateHitbox();
		rating.updateHitbox();

		// Rating siempre en el centro de la pantalla (los offsets de combo se siguen respetando)
		var centered:Bool = ClientPrefs.data.centerRatings;
		if (centered)
		{
			rating.screenCenter();
			rating.x += ClientPrefs.data.comboOffset[0];
			rating.y -= ClientPrefs.data.comboOffset[1];
			// Quieto: sin salto ni caída
			rating.velocity.set(0, 0);
			rating.acceleration.set(0, 0);
			comboSpr.velocity.set(0, 0);
			comboSpr.acceleration.set(0, 0);
		}

		// X inicial de los números; centrado, centra también el conjunto números + "combo"
		var numBaseX:Float = placement - 90;
		if (centered)
			numBaseX = (FlxG.width - (showCombo ? 136 + comboSpr.width : 129)) / 2;

		var daLoop:Int = 0;
		var xThing:Float = 0;
		if (showCombo)
			comboGroup.add(comboSpr);

		// PERF: dígitos con aritmética entera (sin Std.string/lpad/charAt/parseInt por número)
		var comboVal:Int = combo > 9999 ? 9999 : combo;
		var digitCount:Int = comboVal >= 1000 ? 4 : 3;
		popupDigitBuf[0] = Std.int(comboVal / 1000) % 10;
		popupDigitBuf[1] = Std.int(comboVal / 100) % 10;
		popupDigitBuf[2] = Std.int(comboVal / 10) % 10;
		popupDigitBuf[3] = comboVal % 10;
		for (i in 0...digitCount)
		{
			var numScore:FlxSprite = getPopup().loadGraphic(popupNum(popupDigitBuf[i]));
			numScore.screenCenter();
			numScore.x = numBaseX + (43 * daLoop) + ClientPrefs.data.comboOffset[2];
			numScore.y += 80 - ClientPrefs.data.comboOffset[3];

			if (!PlayState.isPixelStage)
				numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			else
				numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			if (centered)
			{
				numScore.velocity.set(0, 0);
				numScore.acceleration.set(0, 0);
			}
			numScore.visible = !ClientPrefs.data.hideHud;
			numScore.antialiasing = antialias;

			// if (combo >= 10 || combo == 0)
			if (showComboNum)
				comboGroup.add(numScore);

			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					releasePopup(numScore);
				},
				startDelay: Conductor.crochet * 0.002 / playbackRate
			});

			daLoop++;
			if (numScore.x > xThing)
				xThing = numScore.x;
		}
		comboSpr.x = xThing + 50;
		FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(_) releasePopup(rating),
			startDelay: Conductor.crochet * 0.001 / playbackRate
		});

		FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(tween:FlxTween)
			{
				releasePopup(comboSpr);
			},
			startDelay: Conductor.crochet * 0.002 / playbackRate
		});
	}
}

public var strumsBlocked:Array<Bool> = [];

private function onKeyPress(event:KeyboardEvent):Void
{
	var eventKey:FlxKey = event.keyCode;
	var key:Int = getKeyFromEvent(keysArray, eventKey);

	if (!controls.controllerMode)
	{
		#if debug
		// Prevents crash specifically on debug without needing to try catch shit
		@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey))
			return;
		#end

		if (FlxG.keys.checkStatus(eventKey, JUST_PRESSED))
			keyPressed(key);
	}
}

private function keyPressed(key:Int)
{
	if (cpuControlled || paused || inCutscene || key < 0 || key >= playerStrums.length || !generatedMusic || endingSong || boyfriend.stunned)
		return;

	#if MOBILE_CONTROLS_ALLOWED
	if (touchPad?.buttonP.justPressed)
		return;
	#end
	var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
	if (ret == LuaUtils.Function_Stop)
		return;

	// more accurate hit time for the ratings?
	var lastTime:Float = Conductor.songPosition;
	// En movil el reloj del audio avanza a saltos: se juzga con el tiempo suavizado del juego
	#if !mobile
	if (Conductor.songPosition >= 0)
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;
	#end

	// obtain the two best notes the player can hit (single pass, no array/closure allocation)
	var funnyNote:Note = null; // front note
	var funnyIndex:Int = -1;
	var doubleNote:Note = null; // second best
	var doubleIndex:Int = -1;
	var noteCount:Int = notes.length;
	for (i in 0...noteCount)
	{
		var n:Note = notes.members[i];
		if (n == null || n.isSustainNote || n.noteData != key || !n.mustPress || !n.canBeHit || n.tooLate || n.wasGoodHit || n.blockHit
			|| strumsBlocked[n.noteData])
			continue;

		if (funnyNote == null || sortHitNotes(n, funnyNote) < 0)
		{
			doubleNote = funnyNote;
			doubleIndex = funnyIndex;
			funnyNote = n;
			funnyIndex = i;
		}
		else if (doubleNote == null || sortHitNotes(n, doubleNote) < 0)
		{
			doubleNote = n;
			doubleIndex = i;
		}
	}

	if (funnyNote != null)
	{
		if (doubleNote != null && doubleNote.noteData == funnyNote.noteData)
		{
			// if the note has a 0ms distance (is on top of the current note), kill it
			if (Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
			{
				invalidateNote(doubleNote);
				if (doubleIndex >= 0 && doubleIndex < funnyIndex)
					funnyIndex--;
			}
			else if (doubleNote.strumTime < funnyNote.strumTime)
			{
				// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
				funnyNote = doubleNote;
				funnyIndex = doubleIndex;
			}
		}
		goodNoteHit(funnyNote, funnyIndex);
	}
	else
	{
		if (ClientPrefs.data.ghostTapping)
			callOnScripts('onGhostTap', [key]);
		else
			noteMissPress(key);
	}

	// Needed for the  "Just the Two of Us" achievement.
	//									- Shadow Mario
	if (!keysPressed.contains(key))
		keysPressed.push(key);

	// more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
	Conductor.songPosition = lastTime;

	var spr:StrumNote = playerStrums.members[key];
	if (strumsBlocked[key] != true && spr != null && spr.animation.curAnim.name != 'confirm')
	{
		spr.playAnim('pressed');
		spr.resetAnim = 0;
	}
	callOnScripts('onKeyPress', [key]);
}

public static function sortHitNotes(a:Note, b:Note):Int
{
	if (a.lowPriority && !b.lowPriority)
		return 1;
	else if (!a.lowPriority && b.lowPriority)
		return -1;

	return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
}

private function onKeyRelease(event:KeyboardEvent):Void
{
	var eventKey:FlxKey = event.keyCode;
	var key:Int = getKeyFromEvent(keysArray, eventKey);
	if (!controls.controllerMode && key > -1)
		keyReleased(key);
}

private function keyReleased(key:Int)
{
	if (cpuControlled || !startedCountdown || paused || key < 0 || key >= playerStrums.length)
		return;

	var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
	if (ret == LuaUtils.Function_Stop)
		return;

	var spr:StrumNote = playerStrums.members[key];
	if (spr != null)
	{
		spr.playAnim('static');
		spr.resetAnim = 0;
	}
	callOnScripts('onKeyRelease', [key]);
}

public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
{
	if (key != NONE)
	{
		for (i in 0...arr.length)
		{
			var note:Array<FlxKey> = Controls.instance.keyboardBinds[arr[i]];
			for (noteKey in note)
				if (key == noteKey)
					return i;
		}
	}
	return -1;
}

#if TOUCH_CONTROLS_ALLOWED
private function getMobileButtonLane(button:TouchButton):Int
{
	if (button == null || button.IDs == null || button.IDs.length < 1)
		return -1;
	var inputId:MobileInputID = button.IDs[0];
	if (inputId.toString().startsWith('HITBOX') && button.IDs.length > 1)
		inputId = button.IDs[1];
	// NOTE_LEFT..NOTE_RIGHT / NOTE_5..NOTE_18 map to playable lane indices 0..17.
	var lane:Int = MobileInputID.toNoteLane(inputId);
	if (lane >= 0)
		return lane;
	var raw:Int = inputId;
	return raw;
}

private function onHintPress(button:TouchButton):Void
{
	var buttonCode:Int = getMobileButtonLane(button);
	if (buttonCode < 0)
		return;
	callOnScripts('onHintPressPre', [buttonCode]);
	if (button.justPressed)
		keyPressed(buttonCode);
	callOnScripts('onHintPress', [buttonCode]);
}

private function onHintRelease(button:TouchButton):Void
{
	var buttonCode:Int = getMobileButtonLane(button);
	if (buttonCode < 0)
		return;
	callOnScripts('onHintReleasePre', [buttonCode]);
	if (buttonCode > -1)
		keyReleased(buttonCode);
	callOnScripts('onHintRelease', [buttonCode]);
}
#end

// Hold notes
var holdArray:Array<Bool> = [];
var pressArray:Array<Bool> = [];
var releaseArray:Array<Bool> = [];

private function keysCheck():Void
{
	// HOLDING
	holdArray.resize(0);
	pressArray.resize(0);
	releaseArray.resize(0);
	for (key in keysArray)
	{
		holdArray.push(controls.pressed(key));
		pressArray.push(controls.justPressed(key));
		releaseArray.push(controls.justReleased(key));
	}

	// TO DO: Find a better way to handle controller inputs, this should work for now
	if (controls.controllerMode && pressArray.contains(true))
		for (i in 0...pressArray.length)
			if (pressArray[i] && strumsBlocked[i] != true)
				keyPressed(i);

	if (startedCountdown && !inCutscene && !boyfriend.stunned && generatedMusic)
	{
		if (notes.length > 0)
		{
			var holdIdx:Int = 0;
			while (holdIdx < notes.length)
			{
				var currentNoteIdx:Int = holdIdx;
				var n:Note = notes.members[holdIdx++];
				// I can't do a filter here, that's kinda awesome
				if (n == null)
					continue;
				var canHit:Bool = (n.noteData >= 0 && n.noteData < keysArray.length && !strumsBlocked[n.noteData] && n.canBeHit && n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit);

				if (guitarHeroSustains)
					canHit = canHit && n.parent != null && n.parent.wasGoodHit;

				if (canHit && n.isSustainNote)
				{
					var released:Bool = n.noteData < 0 || n.noteData >= holdArray.length || !holdArray[n.noteData];
					// Basta con haber pulsado el inicio de la nota
					if (autoHold && n.parent != null && n.parent.wasGoodHit)
						released = false;

					if (!released)
						goodNoteHit(n, currentNoteIdx);
				}
			}
		}

		if (!holdArray.contains(true) || endingSong)
			playerDance();

		#if ACHIEVEMENTS_ALLOWED
		else
			checkForAchievement(['oversinging']);
		#end
	}

	// TO DO: Find a better way to handle controller inputs, this should work for now
	if ((controls.controllerMode || strumsBlocked.contains(true)) && releaseArray.contains(true))
		for (i in 0...releaseArray.length)
			if (releaseArray[i] || strumsBlocked[i] == true)
				keyReleased(i);
}

/** Usa el índice conocido si sigue siendo válido; solo recurre a indexOf si la nota se movió. */
function resolveNoteIndex(note:Note, hint:Int = -1):Int
{
	if (hint >= 0 && hint < notes.length && notes.members[hint] == note)
		return hint;
	return notes.members.indexOf(note);
}

function noteMiss(daNote:Note, noteIndex:Int = -1):Void
{ // You didn't hit the key and let it go offscreen, also used by Hurt Notes
	// Dupe note remove (plain reverse loop: same order as forEachAlive, no closure allocation)
	var dupeIdx:Int = notes.length - 1;
	while (dupeIdx >= 0)
	{
		var note:Note = notes.members[dupeIdx--];
		if (note != null && note.exists && note.alive
			&& daNote != note
			&& daNote.mustPress
			&& daNote.noteData == note.noteData
			&& daNote.isSustainNote == note.isSustainNote
			&& Math.abs(daNote.strumTime - note.strumTime) < 1)
			invalidateNote(note);
	}

	final end:Note = daNote.isSustainNote ? daNote.parent.tail[daNote.parent.tail.length - 1] : daNote.tail[daNote.tail.length - 1];
	if (end != null && end.extraData['holdSplash'] != null)
	{
		end.extraData['holdSplash'].visible = false;
	}

	noteMissCommon(daNote.noteData, daNote);
	// PERF: bucle directo en vez de stagesFunc (la closure se aloca en cada fallo)
	for (stage in stages)
		if (stage != null && stage.exists && stage.active)
			stage.noteMiss(daNote);
	var result:Dynamic = LuaUtils.Function_Continue;
	#if LUA_ALLOWED
	if (luaArray != null && luaArray.length > 0)
		result = callOnLuas('noteMiss', [
			resolveNoteIndex(daNote, noteIndex),
			daNote.noteData,
			daNote.noteType,
			daNote.isSustainNote
		]);
	#end
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		callOnHScript('noteMiss', [daNote]);
}

function noteMissPress(direction:Int = 1):Void // You pressed a key when there was no notes to press for this key
{
	if (ClientPrefs.data.ghostTapping)
		return; // fuck it

	noteMissCommon(direction);
	FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
	stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
	callOnScripts('noteMissPress', [direction]);
}

function missReason(note:Note):String
{
	if (note == null)
		return 'You die by pressing the wrong key';
	if (note.noteType == 'Hurt Note')
		return "You die by a Hurt Note (Don't press it)";
	var type:String = note.noteType != null && note.noteType.length > 0 ? note.noteType : null;
	if (note.hitCausesMiss)
		return 'You die by a ' + (type != null ? type : 'harmful Note');
	return type != null ? 'You die by missing a ' + type : 'You die by missing Notes';
}

function noteMissCommon(direction:Int, note:Note = null)
{
	// score and data
	var subtract:Float = pressMissDamage;
	if (note != null)
		subtract = note.missHealth;

	// GUITAR HERO SUSTAIN CHECK LOL!!!!
	if (note != null && guitarHeroSustains && note.parent == null)
	{
		if (note.tail.length > 0)
		{
			note.alpha = 0.35;
			for (childNote in note.tail)
			{
				childNote.alpha = note.alpha;
				childNote.missed = true;
				childNote.canBeHit = false;
				childNote.ignoreNote = true;
				childNote.tooLate = true;
			}
			note.missed = true;
			note.canBeHit = false;

			// subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
			// i mean its fair :p -Crow
			subtract *= note.tail.length + 1;
			// i think it would be fair if damage multiplied based on how long the sustain is -Tahir
		}

		if (note.missed)
			return;
	}
	if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote)
	{
		if (note.missed)
			return;

		var parentNote:Note = note.parent;
		if (parentNote.wasGoodHit && parentNote.tail.length > 0)
		{
			for (child in parentNote.tail)
				if (child != note)
				{
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
		}
	}

	if (instakillOnMiss)
	{
		vocals.volume = 0;
		opponentVocals.volume = 0;
		deathReason = missReason(note) + ' (Instakill on Miss)';
		doDeathCheck(true);
	}

	var lastCombo:Int = combo;
	combo = 0;

	health -= subtract * healthLoss;
	deathReason = missReason(note);
	if (!practiceMode)
		songScore -= 10;
	if (!endingSong)
		songMisses++;
	totalPlayed++;
	RecalculateRating(true);

	// play character anims (use the character assigned to the missed note/section)
	var char:Character;
	if ((note != null && note.gfNote) || (SONG.notes[curSection] != null && SONG.notes[curSection].gfSection))
		char = gf;
	else if (note != null)
		char = getPlayerCharacterForIndex(note.charIndex);
	else
		char = boyfriend;

	if (char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
	{
		var postfix:String = '';
		if (note != null)
			postfix = note.animSuffix;

		var visualDir:Int = Note.getVisualIndex(direction);
		var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, visualDir)))] + 'miss' + postfix;
		char.playAnim(animToPlay, true);

		if (char != gf && lastCombo > 5 && gf != null && gf.hasAnimation('sad'))
		{
			gf.playAnim('sad');
			gf.specialAnim = true;
		}
	}
	vocals.volume = 0;
	if (customRating != null)
		customRating.miss();
}

function opponentNoteHit(note:Note, noteIndex:Int = -1):Void
{
	var result:Dynamic = LuaUtils.Function_Continue;
	#if LUA_ALLOWED
	if (luaArray != null && luaArray.length > 0)
		result = callOnLuas('opponentNoteHitPre', [
			resolveNoteIndex(note, noteIndex),
			Math.abs(note.noteData),
			note.noteType,
			note.isSustainNote
		]);
	#end
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		result = callOnHScript('opponentNoteHitPre', [note]);

	if (result == LuaUtils.Function_Stop)
		return;

	if (!isTutorialSong)
		camZooming = true;

	var noteChar:Character = note.gfNote ? gf : getOpponentCharacterForIndex(note.charIndex);
	if (note.noteType == 'Hey!' && noteChar != null && noteChar.hasAnimation('hey'))
	{
		noteChar.playAnim('hey', true);
		noteChar.specialAnim = true;
		noteChar.heyTimer = 0.6;
	}
	else if (!note.noAnimation)
	{
		var char:Character = noteChar;
		var visualDir:Int = Note.getVisualIndex(note.noteData);
		// PERF: sin concatenar strings cuando el sufijo está vacío (lo normal)
		var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, visualDir)))];
		if (note.animSuffix != null && note.animSuffix.length > 0)
			animToPlay += note.animSuffix;

		if (char != null)
		{
			var canPlay:Bool = true;
			if (note.isSustainNote)
			{
				var holdAnim:String = animToPlay + '-hold';
				if (char.animation.exists(holdAnim))
					animToPlay = holdAnim;
				if (char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop')
					canPlay = false;
			}

			if (canPlay)
				char.playAnim(animToPlay, true);
			char.holdTimer = 0;
		}
	}

	if (opponentVocals.length <= 0)
		vocals.volume = 1;
	strumPlayAnim(true, note.noteData, Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
	note.hitByOpponent = true;

	// PERF: bucle directo en vez de stagesFunc (la closure se aloca en cada nota del rival)
	for (stage in stages)
		if (stage != null && stage.exists && stage.active)
			stage.opponentNoteHit(note);
	var result:Dynamic = LuaUtils.Function_Continue;
	#if LUA_ALLOWED
	if (luaArray != null && luaArray.length > 0)
		result = callOnLuas('opponentNoteHit', [
			resolveNoteIndex(note, noteIndex),
			Math.abs(note.noteData),
			note.noteType,
			note.isSustainNote
		]);
	#end
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		callOnHScript('opponentNoteHit', [note]);

	spawnHoldSplashOnNote(note);

	if (!note.isSustainNote)
		invalidateNote(note);
}

public function goodNoteHit(note:Note, noteIndex:Int = -1):Void
{
	if (note.wasGoodHit)
		return;
	if (cpuControlled && note.ignoreNote)
		return;

	var isSus:Bool = note.isSustainNote; // GET OUT OF MY HEAD, GET OUT OF MY HEAD, GET OUT OF MY HEAD
	var leData:Int = Math.round(Math.abs(note.noteData));
	var leType:String = note.noteType;

	var result:Dynamic = LuaUtils.Function_Continue;
	#if LUA_ALLOWED
	if (luaArray != null && luaArray.length > 0)
		result = callOnLuas('goodNoteHitPre', [resolveNoteIndex(note, noteIndex), leData, leType, isSus]);
	#end
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		result = callOnHScript('goodNoteHitPre', [note]);

	if (result == LuaUtils.Function_Stop)
		return;

	note.wasGoodHit = true;

	if (note.hitsoundVolume > 0 && !note.hitsoundDisabled)
		FlxG.sound.play(Paths.sound(note.hitsound), note.hitsoundVolume);

	if (!note.hitCausesMiss) // Common notes
	{
		if (!note.noAnimation)
		{
			var visualDir:Int = Note.getVisualIndex(note.noteData);
			// PERF: sin concatenar strings cuando el sufijo está vacío (lo normal)
			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, visualDir)))];
			if (note.animSuffix != null && note.animSuffix.length > 0)
				animToPlay += note.animSuffix;

			var char:Character = note.gfNote ? gf : getPlayerCharacterForIndex(note.charIndex);
			var animCheck:String = 'hey';
			if (note.gfNote)
				animCheck = 'cheer';

			// Las notas no pisan el esquive, aunque aparezcan después de empezarlo
			var kbBusy:Bool = !note.gfNote && ((kbDodge != null && kbDodge.dodging) || (kbDodge2 != null && kbDodge2.dodging));

			if (char != null && !kbBusy)
			{
				var canPlay:Bool = true;
				if (note.isSustainNote)
				{
					var holdAnim:String = animToPlay + '-hold';
					if (char.animation.exists(holdAnim))
						animToPlay = holdAnim;
					if (char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop')
						canPlay = false;
				}

				if (canPlay)
					char.playAnim(animToPlay, true);
				char.holdTimer = 0;

				if (note.noteType == 'Hey!')
				{
					if (char.hasAnimation(animCheck))
					{
						char.playAnim(animCheck, true);
						char.specialAnim = true;
						char.heyTimer = 0.6;
					}
				}
			}
		}

		if (!cpuControlled)
		{
			var spr = playerStrums.members[note.noteData];
			if (spr != null)
			{
				spr.playAnim('confirm', true);
				if (autoHold && note.isSustainNote && !controls.pressed(keysArray[note.noteData]))
					spr.resetAnim = Conductor.stepCrochet * 1.25 / 1000 / playbackRate;
			}
		}
		else
			strumPlayAnim(false, note.noteData, Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
		vocals.volume = 1;

		if (!note.isSustainNote)
		{
			combo++;
			maxCombo = FlxMath.maxInt(maxCombo, combo);
			if (combo > 9999)
				combo = 9999;
			popUpScore(note);
			if (customRating != null)
				customRating.hit(note.rating);
		}
		else if (!guitarHeroSustains)
		{ // ? Legacy scoring for sustains
			songScore += 125;
			updateScoreText();
		}
		var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
		if (guitarHeroSustains && note.isSustainNote)
			gainHealth = false;
		if (gainHealth)
			health += note.hitHealth * healthGain;
	}
	else // Notes that count as a miss if you hit them (Hurt notes for example)
	{
		if (!note.noMissAnimation)
		{
			switch (note.noteType)
			{
				case 'Hurt Note':
					var hurtChar:Character = getPlayerCharacterForIndex(note.charIndex);
					if (hurtChar != null && hurtChar.hasAnimation('hurt'))
					{
						hurtChar.playAnim('hurt', true);
						hurtChar.specialAnim = true;
					}
			}
		}

		noteMiss(note, noteIndex);
		if (!note.noteSplashData.disabled && !note.isSustainNote)
			spawnNoteSplashOnNote(note);
	}

	// PERF: bucle directo en vez de stagesFunc (la closure se aloca en cada acierto)
	for (stage in stages)
		if (stage != null && stage.exists && stage.active)
			stage.goodNoteHit(note);
	var result:Dynamic = LuaUtils.Function_Continue;
	#if LUA_ALLOWED
	if (luaArray != null && luaArray.length > 0)
		result = callOnLuas('goodNoteHit', [resolveNoteIndex(note, noteIndex), leData, leType, isSus]);
	#end
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		callOnHScript('goodNoteHit', [note]);
	spawnHoldSplashOnNote(note);
	if (!note.isSustainNote)
		invalidateNote(note);
}

public function invalidateNote(note:Note):Void
{
	// if(!ClientPrefs.data.lowQuality || !ClientPrefs.data.popUpRating || !cpuControlled) note.kill();
	notes.remove(note, true);
	note.destroy();
}

public function spawnHoldSplashOnNote(note:Note)
{
	if (ClientPrefs.data.holdSplashAlpha <= 0)
		return;

	if (note != null)
	{
		var strum:StrumNote = (note.mustPress ? playerStrums : opponentStrums).members[note.noteData];
		if (strum != null && note.tail.length > 1)
			spawnHoldSplash(note);
	}
}

public function spawnHoldSplash(note:Note)
{
	if (ClientPrefs.data.extremeOptimization)
		return;

	var end:Note = note.isSustainNote ? note.parent.tail[note.parent.tail.length - 1] : note.tail[note.tail.length - 1];
	var splash:SustainSplash = grpHoldSplashes.recycle(SustainSplash);
	splash.setupSusSplash((note.mustPress ? playerStrums : opponentStrums).members[note.noteData], note, playbackRate);
	grpHoldSplashes.add(end.noteHoldSplash = splash);
}

public function spawnNoteSplashOnNote(note:Note)
{
	if (note != null)
	{
		var strum:StrumNote = playerStrums.members[note.noteData];
		if (strum != null)
			spawnNoteSplash(note, strum);
	}
}

public function spawnNoteSplash(note:Note, strum:StrumNote)
{
	if (ClientPrefs.data.extremeOptimization || !ClientPrefs.data.noteSplashes || (note != null && note.noteSplashData.disabled))
		return;

	var splash:NoteSplash = ClientPrefs.data.optSplashRecycle ? grpNoteSplashes.recycle(NoteSplash) : new NoteSplash();
	splash.babyArrow = strum;
	splash.spawnSplashNote(note);
	if (grpNoteSplashes.members.indexOf(splash) < 0)
		grpNoteSplashes.add(splash);
}

override function destroy()
{
		// Seguridad: cancela los tweens de los carteles reutilizados para que
		// ningun onComplete toque el grupo ya destruido tras cambiar de estado
		for (spr in popupPool)
			if (spr != null)
				FlxTween.cancelTweensOf(spr);

		objects.FakeWindow.close();
	if (psychlua.CustomSubstate.instance != null)
	{
		closeSubState();
		resetSubState();
	}

	#if LUA_ALLOWED
	for (lua in luaArray)
	{
		lua.call('onDestroy', []);
		lua.stop();
	}
	luaArray = null;
	FunkinLua.customFunctions.clear();
	#end

	#if HSCRIPT_ALLOWED
	for (script in hscriptArray)
		if (script != null)
		{
			script.call('onDestroy');
			script.destroy();
		}

	hscriptArray = null;
	#end
	stagesFunc(function(stage:BaseStage) stage.destroy());

	FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
	FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

	FlxG.camera.filters = [];

	#if FLX_PITCH FlxG.sound.music.pitch = 1; #end
	FlxG.animationTimeScale = 1;

	Note.globalRgbShaders = [];
	Note.resetMetrics();
	backend.NoteTypesConfig.clearNoteTypesData();

	NoteSplash.configs.clear();
	instance = null;
	super.destroy();
}

var lastStepHit:Int = -1;

override function stepHit()
{
	super.stepHit();

	if (curStep == lastStepHit)
	{
		return;
	}

	lastStepHit = curStep;
	setOnScripts('curStep', curStep);
	callOnScripts('onStepHit');
}

var lastBeatHit:Int = -1;

override function beatHit()
{
	if (lastBeatHit >= curBeat)
	{
		// trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
		return;
	}
	// ? Camera zoom - V-Slice condition (based on zoom freq)
	if (camZooming && FlxG.camera.zoom < 1.35 && ClientPrefs.data.camZooms && (curBeat % camZoomingFrequency) == 0)
	{
		FlxG.camera.zoom += 0.015 * camZoomingMult;
		camHUD.zoom += 0.03 * camZoomingMult;
	}

	// PERF: sort every 2nd beat and only if there is something to sort
	if (generatedMusic && notes.length > 1 && (curBeat % 2) == 0)
		notes.sort(FlxSort.byY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

	iconP1.scale.set(1.2, 1.2);
	iconP2.scale.set(1.2, 1.2);

	iconP1.updateHitbox();
	iconP2.updateHitbox();

	characterBopper(curBeat);

	super.beatHit();
	lastBeatHit = curBeat;

	setOnScripts('curBeat', curBeat);
	callOnScripts('onBeatHit');
}

public function characterBopper(beat:Int):Void
{
	if (gf != null
		&& beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0
		&& !gf.getAnimationName().startsWith('sing')
		&& !gf.stunned)
		gf.dance();

	// Every character in the chart idles independently (hidden ones skip to save work).
	for (i in 0...playerCharacters.length)
	{
		var char:Character = playerCharacters[i];
		if (char == null || !char.visible || !char.exists || char == gf) continue;
		if (i > 0 && playerCharacters.indexOf(char) != i) continue;
		if (beat % char.danceEveryNumBeats == 0 && !char.getAnimationName().startsWith('sing') && !char.stunned)
			char.dance();
	}
	for (i in 0...opponentCharacters.length)
	{
		var char:Character = opponentCharacters[i];
		if (char == null || !char.visible || !char.exists || char == gf) continue;
		if (i > 0 && opponentCharacters.indexOf(char) != i) continue;
		if (beat % char.danceEveryNumBeats == 0 && !char.getAnimationName().startsWith('sing') && !char.stunned)
			char.dance();
	}
}

public function playerDance():Void
{
	var holdThreshold:Float = Conductor.stepCrochet * (0.0011 #if FLX_PITCH / FlxG.sound.music.pitch #end);
	for (i in 0...playerCharacters.length)
	{
		var char:Character = playerCharacters[i];
		if (char == null || !char.visible || !char.exists) continue;
		if (i > 0 && playerCharacters.indexOf(char) != i) continue;
		var anim:String = char.getAnimationName();
		if (char.holdTimer > holdThreshold * char.singDuration && anim.startsWith('sing') && !anim.endsWith('miss'))
			char.dance();
	}
}

override function sectionHit()
{
	if (SONG.notes[curSection] != null)
	{
		applyActiveCharactersForSection(curSection);
		if (generatedMusic && !endingSong && !isCameraOnForcedPos)
			moveCameraSection();

		// ? Camera zoom - Psych condition (based on section length)
		var vsliceCondition = (curBeat % camZoomingFrequency) == 0;
		if (camZooming && FlxG.camera.zoom < 1.35 && ClientPrefs.data.camZooms && !vsliceCondition)
		{
			FlxG.camera.zoom += 0.015 * camZoomingMult;
			camHUD.zoom += 0.03 * camZoomingMult;
		}

		if (SONG.notes[curSection].changeBPM)
		{
			Conductor.bpm = SONG.notes[curSection].bpm;
			setOnScripts('curBpm', Conductor.bpm);
			setOnScripts('crochet', Conductor.crochet);
			setOnScripts('stepCrochet', Conductor.stepCrochet);
		}
		setOnScripts('mustHitSection', SONG.notes[curSection].mustHitSection);
		setOnScripts('altAnim', SONG.notes[curSection].altAnim);
		setOnScripts('gfSection', SONG.notes[curSection].gfSection);
	}
	super.sectionHit();

	setOnScripts('curSection', curSection);
	callOnScripts('onSectionHit');
}

#if LUA_ALLOWED
public function startLuasNamed(luaFile:String)
{
	#if MODS_ALLOWED
	var luaToLoad:String = Paths.modFolders(luaFile);
	if (!NativeFileSystem.exists(luaToLoad))
		luaToLoad = Paths.getSharedPath(luaFile);

	if (NativeFileSystem.exists(luaToLoad))
	#elseif sys
	var luaToLoad:String = Paths.getSharedPath(luaFile);
	if (NativeFileSystem.exists(luaToLoad))
	#end
	{
		for (script in luaArray)
			if (script.scriptName == luaToLoad)
				return false;

		new FunkinLua(luaToLoad);
		return true;
	}
	return false;
}
#end

#if HSCRIPT_ALLOWED
public function startHScriptsNamed(scriptFile:String)
{
	#if MODS_ALLOWED
	var scriptToLoad:String = Paths.modFolders(scriptFile);
	if (!NativeFileSystem.exists(scriptToLoad))
		scriptToLoad = Paths.getSharedPath(scriptFile);
	#else
	var scriptToLoad:String = Paths.getSharedPath(scriptFile);
	#end

	if (NativeFileSystem.exists(scriptToLoad))
	{
		if (Iris.instances.exists(scriptToLoad))
			return false;

		initHScript(scriptToLoad);
		return true;
	}
	return false;
}

public function initHScript(file:String)
{
	var newScript:HScript = null;
	try
	{
		newScript = new HScript(null, file);
		if(newScript.exists("onCreate"))
			newScript.call('onCreate');
		trace('initialized hscript interp successfully: $file');
		hscriptArray.push(newScript);
	}
	catch (e:Dynamic)
	{
		addTextToDebug('ERROR ON LOADING ($file) - $e', FlxColor.RED);
		var newScript:HScript = cast(Iris.instances.get(file), HScript);
		if (newScript != null)
			newScript.destroy();
	}
}
#end

public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null,
		excludeValues:Array<Dynamic> = null):Dynamic
{
	var returnVal:String = LuaUtils.Function_Continue;
	if (!hasScripts())
		return returnVal;
	if (args == null)
		args = [];
	if (exclusions == null)
		exclusions = [];
	if (excludeValues == null)
		excludeValues = [LuaUtils.Function_Continue];

	var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
	if (result == null || excludeValues.contains(result))
		result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
	return result;
}

public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null,
		excludeValues:Array<Dynamic> = null):Dynamic
{
	var returnVal:String = LuaUtils.Function_Continue;
	#if LUA_ALLOWED
	if (luaArray == null || luaArray.length == 0)
		return returnVal;
	if (args == null)
		args = [];
	if (exclusions == null)
		exclusions = [];
	if (excludeValues == null)
		excludeValues = [LuaUtils.Function_Continue];

	var arr:Array<FunkinLua> = null; // solo se crea si hay scripts cerrados
	for (script in luaArray)
	{
		if (script.closed)
		{
			if (arr == null)
				arr = [];
			arr.push(script);
			continue;
		}

		if (exclusions.contains(script.scriptName))
			continue;

		var started:Float = backend.ScriptOptimizer.start();
		var myValue:Dynamic = script.call(funcToCall, args);
		backend.ScriptOptimizer.add(script.scriptName, started);
		if ((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll)
			&& !excludeValues.contains(myValue)
			&& !ignoreStops)
		{
			returnVal = myValue;
			break;
		}

		if (myValue != null && !excludeValues.contains(myValue))
			returnVal = myValue;

		if (script.closed)
		{
			if (arr == null)
				arr = [];
			arr.push(script);
		}
	}

	if (arr != null)
		for (script in arr)
			luaArray.remove(script);
	#end
	return returnVal;
}

public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null,
		excludeValues:Array<Dynamic> = null):Dynamic
{
	var returnVal:String = LuaUtils.Function_Continue;

	#if HSCRIPT_ALLOWED
	if (hscriptArray == null || hscriptArray.length == 0)
		return returnVal;
	if (exclusions == null)
		exclusions = new Array();
	if (excludeValues == null)
		excludeValues = new Array();
	excludeValues.push(LuaUtils.Function_Continue);

	for (script in hscriptArray)
	{
		@:privateAccess
		if (script == null || !script.exists(funcToCall) || exclusions.contains(script.origin))
			continue;

		var guardKey:String = backend.ScriptGuard.hasErrors ? '${script.origin}:$funcToCall' : null;
		if (guardKey != null && backend.ScriptGuard.blocked(guardKey))
			continue;

		try
		{
			var started:Float = backend.ScriptOptimizer.start();
			var callValue = script.call(funcToCall, args);
			backend.ScriptOptimizer.add(script.origin, started);
			if (callValue == null) // Iris ya mostró el error
			{
				if (backend.ScriptGuard.fail('${script.origin}:$funcToCall', 'runtime error'))
					addTextToDebug('Safe Mode: $funcToCall disabled in ${script.origin}', FlxColor.YELLOW);
				continue;
			}
			if (guardKey != null) backend.ScriptGuard.success(guardKey);
			var myValue:Dynamic = callValue.returnValue;

			if ((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll)
				&& !excludeValues.contains(myValue)
				&& !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if (myValue != null && !excludeValues.contains(myValue))
				returnVal = myValue;
		}
		catch (e:Dynamic)
		{
			addTextToDebug('ERROR (${script.origin}: $funcToCall) - $e', FlxColor.RED);
			if (backend.ScriptGuard.fail('${script.origin}:$funcToCall', Std.string(e)))
				addTextToDebug('Safe Mode: $funcToCall disabled in ${script.origin}', FlxColor.YELLOW);
		}
	}
	#end

	return returnVal;
}

public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null)
{
	if (!hasScripts())
		return;
	setOnLuas(variable, arg, exclusions);
	setOnHScript(variable, arg, exclusions);
}

public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null)
{
	#if LUA_ALLOWED
	if (luaArray.length == 0)
		return;
	for (script in luaArray)
	{
		if (exclusions != null && exclusions.contains(script.scriptName))
			continue;

		script.set(variable, arg);
	}
	#end
}

public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null)
{
	#if HSCRIPT_ALLOWED
	if (hscriptArray.length == 0)
		return;
	for (script in hscriptArray)
	{
		if (exclusions != null && exclusions.contains(script.origin))
			continue;

		script.set(variable, arg);
	}
	#end
}

function strumPlayAnim(isDad:Bool, id:Int, time:Float)
{
	var spr:StrumNote = null;
	if (isDad)
	{
		spr = opponentStrums.members[id];
	}
	else
	{
		spr = playerStrums.members[id];
	}

	if (spr != null)
	{
		spr.playAnim('confirm', true);
		spr.resetAnim = time;
	}
}

public var ratingName:String = '?';
public var ratingPercent:Float;
public var ratingFC:String;
// PERF: cache de songName == 'tutorial' (se compara en cada nota del rival)
var isTutorialSong:Bool = false;

public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true)
{
	setOnScripts('score', songScore);
	setOnScripts('misses', songMisses);
	setOnScripts('hits', songHits);
	setOnScripts('combo', combo);

	var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
	if (ret != LuaUtils.Function_Stop)
	{
		ratingName = '?';
		if (totalPlayed != 0) // Prevent divide by 0
		{
			// Rating Percent
			ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));
			// trace((totalNotesHit / totalPlayed) + ', Total: ' + totalPlayed + ', notes hit: ' + totalNotesHit);

			// Rating Name
			ratingName = ratingStuff[ratingStuff.length - 1][0]; // Uses last string
			if (ratingPercent < 1)
				for (i in 0...ratingStuff.length - 1)
					if (ratingPercent < ratingStuff[i][1])
					{
						ratingName = ratingStuff[i][0];
						break;
					}
		}
		fullComboFunction();
	}
	setOnScripts('rating', ratingPercent);
	setOnScripts('ratingName', ratingName);
	setOnScripts('ratingFC', ratingFC);
	setOnScripts('totalPlayed', totalPlayed);
	setOnScripts('totalNotesHit', totalNotesHit);
	updateScore(badHit, scoreBop); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
}

#if ACHIEVEMENTS_ALLOWED
private function checkForAchievement(achievesToCheck:Array<String> = null)
{
	if (chartingMode)
		return;

	var usedPractice:Bool = (usedPauseHelp || ClientPrefs.getGameplaySetting('practice') || ClientPrefs.getGameplaySetting('botplay'));
	if (cpuControlled)
		return;

	for (name in achievesToCheck)
	{
		if (!Achievements.exists(name))
			continue;

		var unlock:Bool = false;
		if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
		{
			switch (name)
			{
				case 'ur_bad':
					unlock = (ratingPercent < 0.2 && !practiceMode);

				case 'ur_good':
					unlock = (ratingPercent >= 1 && !usedPractice);

				case 'oversinging':
					unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

				case 'hype':
					unlock = (!boyfriendIdled && !usedPractice);

				case 'two_keys':
					unlock = (!usedPractice && keysPressed.length <= 2);

				case 'toastie':
					unlock = (!ClientPrefs.data.cacheOnGPU && !ClientPrefs.data.shaders && ClientPrefs.data.lowQuality && !ClientPrefs.data.antialiasing);

				case 'debugger':
					unlock = (songName == 'test' && !usedPractice);
			}
		}
		else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
		{
			if (isStoryMode
				&& campaignMisses + songMisses < 1
				&& Difficulty.getString().toUpperCase() == 'HARD'
				&& storyPlaylist.length <= 1
				&& !changedDifficulty
				&& !usedPractice)
				unlock = true;
		}

		if (unlock)
			Achievements.unlock(name);
	}
}
#end

#if (!flash && sys)
public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();

public function createRuntimeShader(shaderName:String):ErrorHandledRuntimeShader
{
	if (!ClientPrefs.data.shaders)
		return new ErrorHandledRuntimeShader(shaderName);

	#if (!flash && sys)
	if (!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
	{
		FlxG.log.warn('Shader $shaderName is missing!');
		return new ErrorHandledRuntimeShader(shaderName);
	}

	var arr:Array<String> = runtimeShaders.get(shaderName);
	return shaders.ShaderLoader.build(shaderName, arr);
	#else
	FlxG.log.warn("Platform unsupported for Runtime Shaders!");
	return null;
	#end
}

public function initLuaShader(name:String, ?glslVersion:Int = 120)
{
	if (!ClientPrefs.data.shaders)
		return false;

	#if (!flash && sys)
	if (runtimeShaders.exists(name))
	{
		FlxG.log.warn('Shader $name was already initialized!');
		return true;
	}

	for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/'))
	{
		var frag:String = folder + name + '.frag';
		var vert:String = folder + name + '.vert';
		var found:Bool = false;
		if (NativeFileSystem.exists(frag))
		{
			frag = NativeFileSystem.getContent(frag);
			found = true;
		}
		else
			frag = null;

		if (NativeFileSystem.exists(vert))
		{
			vert = NativeFileSystem.getContent(vert);
			found = true;
		}
		else
			vert = null;

		var hxc:String = folder + name + '.hxc';
		if (NativeFileSystem.exists(hxc))
			found = true;
		else
			hxc = null;

		if (found)
		{
			runtimeShaders.set(name, [frag, vert, hxc]);
			// trace('Found shader $name!');
			return true;
		}
	}
	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	addTextToDebug('Missing shader $name (.frag, .vert or .hxc)!', FlxColor.RED);
	#else
	FlxG.log.warn('Missing shader $name (.frag, .vert or .hxc)!');
	#end
	#else
	FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
	#end
	return false;
}
#end

#if TOUCH_CONTROLS_ALLOWED
public function makeLuaTouchPad(DPadMode:String, ActionMode:String)
{
	if (members.contains(luaTouchPad))
		return;

	if (!variables.exists("luaTouchPad"))
		variables.set("luaTouchPad", luaTouchPad);

	luaTouchPad = new TouchPad(DPadMode, ActionMode);
	luaTouchPad.alpha = ClientPrefs.data.controlsAlpha;
}

public function addLuaTouchPad()
{
	if (luaTouchPad == null || members.contains(luaTouchPad))
		return;

	var target = LuaUtils.getTargetInstance();
	target.insert(target.members.length + 1, luaTouchPad);
}

public function addLuaTouchPadCamera()
{
	if (luaTouchPad != null)
		luaTouchPad.cameras = [luaTpadCam];
}

public function removeLuaTouchPad()
{
	if (luaTouchPad != null)
	{
		luaTouchPad.kill();
		luaTouchPad.destroy();
		remove(luaTouchPad);
		luaTouchPad = null;
	}
}

public function luaTouchPadPressed(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonPressed(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button; // haxe said "You Can't Iterate On A Dyanmic Value Please Specificy Iterator or Iterable *insert nerd emoji*" so that's the only i foud to fix
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyPressed(idArray);
		}
		else
			return false;
	}
	return false;
}

public function luaTouchPadJustPressed(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonJustPressed(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button;
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyJustPressed(idArray);
		}
		else
			return false;
	}
	return false;
}

public function luaTouchPadJustReleased(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button;
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyJustReleased(idArray);
		}
		else
			return false;
	}
	return false;
}

public function luaTouchPadReleased(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button;
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyReleased(idArray);
		}
		else
			return false;
	}
	return false;
}
#end
}
