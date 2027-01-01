package states.editors.content;

import backend.Song;
import backend.Rating;

import objects.Note;
import objects.NoteSplash;
import objects.StrumNote;
import objects.SustainSplash;

import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.animation.FlxAnimationController;
import flixel.input.keyboard.FlxKey;
import flixel.graphics.FlxGraphic;
import openfl.events.KeyboardEvent;

class EditorPlayState extends MusicBeatSubstate
{
	// Borrowed from original PlayState
	var finishTimer:FlxTimer = null;
	var noteKillOffset:Float = 350;
	var spawnTime:Float = 2000;
	var startingSong:Bool = true;

	var playbackRate:Float = 1;
	/** Último valor del reloj de audio visto en update; detecta congelamientos del reloj en móvil. */
	var lastAudioClock:Float = -1;
	var inst:FlxSound = new FlxSound();
	var vocals:FlxSound;
	var opponentVocals:FlxSound;
	
	var notes:FlxTypedGroup<Note>;
	var unspawnNotes:Array<Note> = [];
	/** Head index for unspawnNotes: avoids O(n) indexOf/splice for every spawned note. */
	var unspawnHead:Int = 0;
	var ratingsData:Array<Rating> = Rating.loadDefault();
	
	var comboGroup:FlxSpriteGroup;
	var strumLineNotes:FlxTypedGroup<StrumNote>;
	var opponentStrums:FlxTypedGroup<StrumNote>;
	var playerStrums:FlxTypedGroup<StrumNote>;
	var grpNoteSplashes:FlxTypedGroup<NoteSplash>;
	var grpHoldSplashes:FlxTypedGroup<SustainSplash>;
	
	var combo:Int = 0;
	var lastRating:FlxSprite;
	var lastCombo:FlxSprite;
	var lastScore:Array<FlxSprite> = [];
	var keysArray:Array<String> = [];
	var totalColumns:Int = 4;
	var keyCountChanges:Array<Song.KeyCountChange> = [];
	var nextKeyCountChange:Int = 0;
	var _previewStartTime:Float = 0;
	
	var songHits:Int = 0;
	var songMisses:Int = 0;
	var songLength:Float = 0;
	var songSpeed:Float = 1;
	
	var showCombo:Bool = false;
	var showComboNum:Bool = true;
	var showRating:Bool = true;

	// Originals
	var startOffset:Float = 0;
	var startPos:Float = 0;
	var timerToStart:Float = 0;

	var scoreTxt:FlxText;
	var dataTxt:FlxText;
	var guitarHeroSustains:Bool = false;

	var _noteList:Array<Note>;
	var holdArray:Array<Bool> = [];
	var pressArray:Array<Bool> = [];
	var releaseArray:Array<Bool> = [];
	public function new(noteList:Array<Note>, allVocals:Array<FlxSound>)
	{
		super();
		
		/* setting up some important data */
		this.vocals = allVocals[0];
		this.opponentVocals = allVocals[1];
		this._noteList = noteList;
		this.startPos = Conductor.songPosition;
		Conductor.songPosition = startPos;

		#if FLX_PITCH
		playbackRate = FlxG.sound.music.pitch;
		#end
	}

	override function create()
	{
		// Multi-key: preview uses the same key count / key binds as the chart.
		Song.ensureMultiData(PlayState.SONG);
		_previewStartTime = Math.max(0, startPos);
		keyCountChanges = Song.getKeyCountChanges(PlayState.SONG);
		nextKeyCountChange = 0;
		while(nextKeyCountChange < keyCountChanges.length && keyCountChanges[nextKeyCountChange].time <= _previewStartTime + 0.0001)
			nextKeyCountChange++;
		totalColumns = Song.getKeyCountAtTime(PlayState.SONG, _previewStartTime, keyCountChanges);
		keysArray = ClientPrefs.getNoteKeys(totalColumns);
		Note.configureMetrics(totalColumns, 0.7);

		Conductor.safeZoneOffset = (ClientPrefs.data.safeFrames / 60) * 1000 * playbackRate;
		Conductor.songPosition -= startOffset;
		startOffset = Conductor.crochet;
		timerToStart = startOffset;

		cachePopUpScore();
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;
		if(ClientPrefs.data.hitsoundVolume > 0) Paths.sound('hitsound');

		/* setting up Editor PlayState stuff */
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.setGraphicSize(FlxG.width,FlxG.height);
		bg.screenCenter();
		bg.scrollFactor.set();
		bg.color = 0xFF101010;
		bg.alpha = 0.9;
		add(bg);
		
		/**** NOTES ****/
		comboGroup = new FlxSpriteGroup();
		add(comboGroup);
		strumLineNotes = new FlxTypedGroup<StrumNote>();
		add(strumLineNotes);
		grpNoteSplashes = new FlxTypedGroup<NoteSplash>();
		add(grpNoteSplashes);
		grpHoldSplashes = new FlxTypedGroup<SustainSplash>();
		add(grpHoldSplashes);
		
		var splash:NoteSplash = new NoteSplash();
		grpNoteSplashes.add(splash);
		splash.alpha = 0.000001; //cant make it invisible or it won't allow precaching

		SustainSplash.startCrochet = Conductor.stepCrochet;
		SustainSplash.frameRate = Math.floor(24 / 100 * PlayState.SONG.bpm);
		var holdSplash:SustainSplash = new SustainSplash();
		holdSplash.alpha = 0.0001;

		opponentStrums = new FlxTypedGroup<StrumNote>();
		playerStrums = new FlxTypedGroup<StrumNote>();
		
		generateStaticArrows(0);
		generateStaticArrows(1);
		/***************/
		
		scoreTxt = new FlxText(10, FlxG.height - 50, FlxG.width - 20, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		add(scoreTxt);
		
		dataTxt = new FlxText(10, 580, FlxG.width - 20, "Section: 0", 20);
		dataTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		dataTxt.scrollFactor.set();
		dataTxt.borderSize = 1.25;
		add(dataTxt);

		var tipText:FlxText = new FlxText(10, FlxG.height - 24, 0, 'Press ${(controls.mobileC) ? #if android 'BACK' #else 'X' #end : 'ESC'} to Go Back to Chart Editor', 16);
		tipText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		tipText.borderSize = 2;
		tipText.scrollFactor.set();
		add(tipText);
		FlxG.mouse.visible = false;
		
		generateSong();
		_noteList = null;

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);
		
		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		DiscordClient.changePresence('Playtesting on Chart Editor', PlayState.SONG.song, null, true, songLength);
		#end
		updateScore();
		cachePopUpScore();

		#if TOUCH_CONTROLS_ALLOWED
		#if !android
		addTouchPad('NONE', 'P');
		addTouchPadCamera(false);
		#end

		addHitbox(false, totalColumns);
		hitbox.visible = true;
		hitbox.onButtonDown.add(onHintPress);
		hitbox.onButtonUp.add(onHintRelease);
		#end
		
		super.create();

		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
	}

	override function update(elapsed:Float)
	{	#if TOUCH_CONTROLS_ALLOWED
		if(#if android FlxG.android.justReleased.BACK #else touchPad.buttonP.justPressed #end || controls.BACK || FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.F12)
		#else
		if(#if android FlxG.android.justReleased.BACK || #end controls.BACK || FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.F12)
		#end
		{
			#if TOUCH_CONTROLS_ALLOWED
			hitbox.visible = false;
			#end
			endSong();
			super.update(elapsed);
			return;
		}
		
		if (startingSong)
		{
			timerToStart -= elapsed * 1000;
			Conductor.songPosition = startPos - timerToStart;
			if(timerToStart < 0) startSong();
		}
		else
		{
			// FIX DESYNC: igual que en PlayState, el tiempo avanza con el frame
			// y el reloj de audio solo corrige poco a poco (en móvil se congela
			// unos frames y luego salta, frenando/acelerando las notas).
			var deltaMs:Float = elapsed * 1000 * playbackRate;
			Conductor.songPosition += deltaMs;
			if (Conductor.songPosition >= 0 && inst.playing)
			{
				var target:Float = inst.time + Conductor.offset;
				if (target > lastAudioClock)
				{
					lastAudioClock = target;
					var lerped:Float = target + (Conductor.songPosition - target) * Math.exp(-elapsed * 2.5);
					var maxBack:Float = Conductor.songPosition - deltaMs * 0.25;
					var maxFwd:Float = Conductor.songPosition + deltaMs * 0.5;
					Conductor.songPosition = FlxMath.bound(lerped, maxBack, maxFwd);
				}

				var timeDiff:Float = Math.abs(target - Conductor.songPosition);
				if (timeDiff > 1000 * playbackRate)
				{
					Conductor.songPosition = Conductor.songPosition + 1000 * FlxMath.signOf(timeDiff);
					lastAudioClock = target;
				}
			}
		}

		if (!startingSong)
		{
			while (nextKeyCountChange < keyCountChanges.length && Conductor.songPosition >= keyCountChanges[nextKeyCountChange].time - 0.0001)
			{
				var newCount:Int = keyCountChanges[nextKeyCountChange].keyCount;
				nextKeyCountChange++;
				if(newCount != totalColumns)
					applyDynamicKeyCount(newCount, Conductor.songPosition);
			}
		}

		if (unspawnHead < unspawnNotes.length)
		{
			var nextNote:Note = unspawnNotes[unspawnHead];
			var time:Float = spawnTime * playbackRate;
			if(songSpeed < 1) time /= songSpeed;
			if(nextNote.multSpeed < 1) time /= nextNote.multSpeed;

			// PERF: index head instead of indexOf+splice for every spawned note.
			while (unspawnHead < unspawnNotes.length && unspawnNotes[unspawnHead].strumTime - Conductor.songPosition < time)
			{
				var dunceNote:Note = unspawnNotes[unspawnHead++];
				notes.insert(0, dunceNote);
				dunceNote.spawned = true;
			}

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

		keysCheck();
		if(notes.length > 0)
		{
			var fakeCrochet:Float = (60 / PlayState.SONG.bpm) * 1000;
			// PERF: reverse loop (same order as forEachAlive) without closure and safe when a note is removed.
			var noteIdx:Int = notes.length - 1;
			while(noteIdx >= 0)
			{
				var daNote:Note = notes.members[noteIdx--];
				if(daNote == null || !daNote.exists || !daNote.alive) continue;

				var strumGroup:FlxTypedGroup<StrumNote> = playerStrums;
				if(!daNote.mustPress) strumGroup = opponentStrums;

				var laneIndex:Int = daNote.noteData;
				if (strumGroup.length > 0 && laneIndex >= strumGroup.length) laneIndex = strumGroup.length - 1;
				var strum:StrumNote = strumGroup.members[laneIndex];
				if(strum == null) continue;
				daNote.followStrumNote(strum, fakeCrochet, songSpeed / playbackRate);

				if(!daNote.mustPress && daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
					opponentNoteHit(daNote);

				if(daNote.isSustainNote && strum.sustainReduce) daNote.clipToStrumNote(strum);

				// Kill extremely late notes and cause misses
				if (Conductor.songPosition - daNote.strumTime > noteKillOffset)
				{
					if (daNote.mustPress && !daNote.ignoreNote && (daNote.tooLate || !daNote.wasGoodHit))
						noteMiss(daNote);

					daNote.active = daNote.visible = false;
					invalidateNote(daNote);
				}
			}
		}
		
		var time:Float = CoolUtil.floorDecimal((Conductor.songPosition - ClientPrefs.data.noteOffset) / 1000, 1);
		var songLen:Float = CoolUtil.floorDecimal(songLength / 1000, 1);
		dataTxt.text = 'Time: $time / $songLen' +
						'\n\nSection: $curSection' +
						'\nBeat: $curBeat' +
						'\nStep: $curStep';
		super.update(elapsed);
	}

	var lastBeatHit:Int = -1;
	override function beatHit()
	{
		if(lastBeatHit >= curBeat) {
			//trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
			return;
		}
		notes.sort(FlxSort.byY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

		super.beatHit();
		lastBeatHit = curBeat;
	}
	
	override function sectionHit()
	{
		if (PlayState.SONG.notes[curSection] != null)
		{
			if (PlayState.SONG.notes[curSection].changeBPM)
				Conductor.bpm = PlayState.SONG.notes[curSection].bpm;
		}
		super.sectionHit();
	}

	override function destroy()
	{
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);
		FlxG.mouse.visible = true;
		// Seguridad: cancela los tweens de los carteles que sigan vivos
		for (spr in popupPool)
			if (spr != null)
				FlxTween.cancelTweensOf(spr);
		Note.resetMetrics();
		NoteSplash.configs.clear();
		FlxG.sound.list.remove(inst);
		flixel.util.FlxDestroyUtil.destroy(inst);
		super.destroy();
	}
	
	function startSong():Void
	{
		startingSong = false;
		@:privateAccess inst.loadEmbedded(FlxG.sound.music._sound);
		inst.looped = false;
		inst.onComplete = finishSong;
		inst.volume = vocals.volume = opponentVocals.volume = 1;
		FlxG.sound.list.add(inst);

		FlxG.sound.music.pause();
		inst.play();
		vocals.play();
		opponentVocals.play();
		inst.time = vocals.time = opponentVocals.time = startPos - Conductor.offset;
		// Tras el seek el reloj de audio parte limpio
		lastAudioClock = inst.time + Conductor.offset;

		// Song duration in a float, useful for the time left feature
		songLength = inst.length;
	}

	// Borrowed from PlayState
	function generateSong()
	{
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		var songSpeedType:String = ClientPrefs.getGameplaySetting('scrolltype');
		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = PlayState.SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);

		var songData = PlayState.SONG;
		Conductor.bpm = songData.bpm;

		inst.volume = vocals.volume = opponentVocals.volume = 0;

		notes = new FlxTypedGroup<Note>();
		add(notes);

		unspawnNotes = [];
		unspawnHead = 0;
		var daBpm:Float = (PlayState.SONG.notes[0].changeBPM == true) ? PlayState.SONG.notes[0].bpm : PlayState.SONG.bpm;
		var oldNote:Note = null;
		var middleLaneSplit:Int = Std.int(totalColumns / 2);
		if (middleLaneSplit < 1) middleLaneSplit = 1;

		// Section start times (index 0 = 0), accounting for BPM changes in every section.
		var noteSec:Int = 0;
		var cachedSectionTimes:Array<Float> = [];
		if(PlayState.SONG != null)
		{
			var tempBpm:Float = PlayState.SONG.bpm;
			var secTime:Float = 0;
			for (secNum => section in PlayState.SONG.notes)
			{
				if(section.changeBPM == true && section.bpm > 0)
					tempBpm = section.bpm;
				var secBeats:Null<Float> = cast section.sectionBeats;
				if(secBeats == null || Math.isNaN(secBeats) || secBeats <= 0) secBeats = 4;
				cachedSectionTimes.push(secTime);
				secTime += Conductor.calculateCrochet(tempBpm) * (Math.round(4 * secBeats) / 4);
			}
		}

		// Load Notes
		for (noteIdx in 0..._noteList.length)
		{
			var note:Note = _noteList[noteIdx];
			if(note == null || note.strumTime < startPos) continue;
			
			while(cachedSectionTimes.length > noteSec + 1 && cachedSectionTimes[noteSec + 1] <= note.strumTime)
			{
				noteSec++;
				if(PlayState.SONG.notes[noteSec].changeBPM == true)
					daBpm = PlayState.SONG.notes[noteSec].bpm;
			}

			// PERF: loop index instead of _noteList.indexOf(note) (O(n^2) on big charts)
			var idx: Int = noteIdx;
			if (idx != 0) {
				// CLEAR ANY POSSIBLE GHOST NOTES (reverse loop is safe while splicing)
				var evilIdx:Int = unspawnNotes.length - 1;
				while (evilIdx >= 0) {
					var evilNote:Note = unspawnNotes[evilIdx];
					var matches: Bool = note.noteData == evilNote.noteData && note.mustPress == evilNote.mustPress;
					if (matches && Math.abs(note.strumTime - evilNote.strumTime) == 0.0) {
						evilNote.destroy();
						unspawnNotes.splice(evilIdx, 1);
						//continue;
					}
					evilIdx--;
				}
			}

			var swagNote:Note = new Note(note.strumTime, note.noteData, oldNote, false, false, this);
			swagNote.mustPress = note.mustPress;
			swagNote.sustainLength = note.sustainLength;
			swagNote.gfNote = note.gfNote;
			swagNote.noteType = note.noteType;

			swagNote.scrollFactor.set();
			unspawnNotes.push(swagNote);

			var curStepCrochet:Float = 60 / daBpm * 1000 / 4.0;
			final roundSus:Int = Math.round(swagNote.sustainLength / curStepCrochet);
			if(roundSus > 0)
			{
				for (susNote in 0...roundSus)
				{
					oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

					var sustainNote:Note = new Note(swagNote.strumTime + (curStepCrochet * susNote), note.noteData, oldNote, true, false, this);
					sustainNote.mustPress = swagNote.mustPress;
					sustainNote.gfNote = swagNote.gfNote;
					sustainNote.noteType = swagNote.noteType;
					sustainNote.scrollFactor.set();
					sustainNote.parent = swagNote;
					unspawnNotes.push(sustainNote);
					swagNote.tail.push(sustainNote);

					sustainNote.correctionOffset = swagNote.height / 2;
					if(!PlayState.isPixelStage)
					{
						if(oldNote.isSustainNote)
						{
							oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
						}

						if(ClientPrefs.data.downScroll)
							sustainNote.correctionOffset = 0;
					}
					else if(oldNote.isSustainNote)
					{
						oldNote.scale.y /= playbackRate;
						oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
					}

					if(ClientPrefs.data.middleScroll && totalColumns > 4)
						sustainNote.x = sustainNote.mustPress ? PlayState.getMiddleScrollPlayerX(note.noteData, totalColumns) : PlayState.getMiddleScrollOpponentX(note.noteData, totalColumns);
					else if (sustainNote.mustPress) sustainNote.x += FlxG.width / 2; // general offset
					else if(ClientPrefs.data.middleScroll)
					{
						sustainNote.x += 310;
						if(sustainNote.noteData >= middleLaneSplit) // Right half of the lane group
							sustainNote.x += FlxG.width / 2 + 25;
					}
				}
			}

			if(ClientPrefs.data.middleScroll && totalColumns > 4)
				swagNote.x = swagNote.mustPress ? PlayState.getMiddleScrollPlayerX(note.noteData, totalColumns) : PlayState.getMiddleScrollOpponentX(note.noteData, totalColumns);
			else if (swagNote.mustPress)
			{
				swagNote.x += FlxG.width / 2; // general offset
			}
			else if(ClientPrefs.data.middleScroll)
			{
				swagNote.x += 310;
				if(swagNote.noteData >= middleLaneSplit) // Right half of the lane group
				{
					swagNote.x += FlxG.width / 2 + 25;
				}
			}
			oldNote = swagNote;
		}
		unspawnNotes.sort(PlayState.sortByTime);
	}
	
	private function applyDynamicKeyCount(newCount:Int, boundaryTime:Float):Void
	{
		if(newCount < Song.MIN_KEY_COUNT || newCount > Song.MAX_KEY_COUNT) return;
		totalColumns = newCount;
		keysArray = ClientPrefs.getNoteKeys(totalColumns);
		Note.configureMetrics(totalColumns, 0.7);

		// Only old-era active notes are remapped; future notes already use the key count at their own time.
		var maxLane:Int = totalColumns - 1;
		if(notes != null)
		{
			for (n in notes.members)
			{
				if(n == null) continue;
				var fromOldEra:Bool = n.strumTime <= boundaryTime + 0.001;
				if(!fromOldEra && n.isSustainNote && n.parent != null && n.parent.strumTime <= boundaryTime + 0.001)
					fromOldEra = true;
				if(fromOldEra && n.noteData > maxLane)
					n.setLaneData(maxLane);
			}
		}

		var oldStrums:Array<StrumNote> = [];
		if(strumLineNotes != null)
			for (s in strumLineNotes.members)
				if(s != null) oldStrums.push(s);
		for (s in oldStrums)
		{
			playerStrums.remove(s, true);
			opponentStrums.remove(s, true);
			strumLineNotes.remove(s, true);
			s.destroy();
		}
		playerStrums.clear();
		opponentStrums.clear();
		strumLineNotes.clear();
		generateStaticArrows(0);
		generateStaticArrows(1);

		#if TOUCH_CONTROLS_ALLOWED
		if(hitbox != null)
		{
			var wasVisible:Bool = hitbox.visible;
			removeHitbox();
			addHitbox(false, totalColumns);
			hitbox.visible = wasVisible;
			hitbox.onButtonDown.add(onHintPress);
			hitbox.onButtonUp.add(onHintRelease);
		}
		#end
	}

	private function generateStaticArrows(player:Int):Void
	{
		var strumLineX:Float = ClientPrefs.data.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X;
		var strumLineY:Float = ClientPrefs.data.downScroll ? (FlxG.height - 150) : 50;
		final middleLaneSplit:Int = Std.int(totalColumns / 2);
		for (i in 0...totalColumns)
		{
			// FlxG.log.add(i);
			var targetAlpha:Float = 1;
			if (player < 1)
			{
				if(!ClientPrefs.data.opponentStrums) targetAlpha = 0;
				else if(ClientPrefs.data.middleScroll) targetAlpha = 0.35;
			}

			var babyArrow:StrumNote = new StrumNote(strumLineX, strumLineY, i, player);
			babyArrow.downScroll = ClientPrefs.data.downScroll;
			babyArrow.alpha = targetAlpha;

			if (player == 1)
				playerStrums.add(babyArrow);
			else
			{
				if(ClientPrefs.data.middleScroll)
				{
					babyArrow.x += 310;
					if(i >= middleLaneSplit) // Right half of the lane group
						babyArrow.x += FlxG.width / 2 + 25;
				}
				opponentStrums.add(babyArrow);
			}

			strumLineNotes.add(babyArrow);
			babyArrow.playerPosition();
			if(ClientPrefs.data.middleScroll && totalColumns > 4)
			{
				if(player == 1)
					babyArrow.x = PlayState.getMiddleScrollPlayerX(i, totalColumns);
				else
					babyArrow.x = PlayState.getMiddleScrollOpponentX(i, totalColumns);
			}
		}
	}

	public function finishSong():Void
	{
		if(ClientPrefs.data.noteOffset <= 0) {
			endSong();
		} else {
			finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer) {
				endSong();
			});
		}
	}

	public function endSong()
	{
		// PERF: reverse plain loop (safe with notes.remove) instead of forEachAlive closure.
		var noteIdx:Int = notes.length - 1;
		while (noteIdx >= 0)
		{
			var noteToClear:Note = notes.members[noteIdx--];
			if (noteToClear != null && noteToClear.exists && noteToClear.alive)
				invalidateNote(noteToClear);
		}
		for (i in unspawnHead...unspawnNotes.length)
		{
			var note:Note = unspawnNotes[i];
			if(note != null) invalidateNote(note);
		}
		unspawnNotes = [];
		unspawnHead = 0;

		// Los carteles en pantalla se devuelven al pool: cancela sus tweens para
		// que ningun onComplete suelte sobre el grupo ya cerrado
		for (spr in popupPool)
			if (spr != null && spr.exists)
				releasePopup(spr);

		inst.pause();
		vocals.pause();
		opponentVocals.pause();

		if(finishTimer != null)
			finishTimer.destroy();

		Conductor.songPosition = FlxG.sound.music.time = vocals.time = opponentVocals.time = startPos - Conductor.offset;
		close();
	}
	
	// PERF: caché de gráficos de los carteles del playtest (igual que PlayState):
	// Paths.image concatena strings y busca en mapas en cada llamada.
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

	private function cachePopUpScore()
	{
		var uiPrefix:String = '';
		var uiPostfix:String = '';
		if (PlayState.stageUI != "normal")
		{
			uiPrefix = '${PlayState.stageUI}UI/';
			if (PlayState.isPixelStage) uiPostfix = '-pixel';
		}

		for (rating in ratingsData)
			Paths.image(uiPrefix + rating.image + uiPostfix);
		for (i in 0...10)
			Paths.image(uiPrefix + 'num' + i + uiPostfix);
	}

	// PERF: los carteles se reutilizan (igual que PlayState); crear sprites nuevos
	// en cada acierto y dejarlos en comboGroup hacia crecer el grupo sin limite.
	var popupPool:Array<FlxSprite> = [];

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

		if (!ClientPrefs.data.comboStacking && comboGroup.members.length > 0)
		{
			// PERF/seguridad: releasePopup quita elementos de comboGroup, asi que
			// se itera una copia (igual que PlayState) para no saltarse carteles.
			for (spr in comboGroup.members.copy())
			{
				if(spr == null) continue;

				releasePopup(spr);
			}
		}

		var placement:Float = FlxG.width * 0.35;
		var rating:FlxSprite = getPopup();
		var score:Int = 350;

		//tryna do MS based judgment due to popular demand
		var daRating:Rating = Conductor.judgeNote(ratingsData, noteDiff / playbackRate);

		note.ratingMod = daRating.ratingMod;
		if(!note.ratingDisabled) daRating.hits++;
		note.rating = daRating.name;
		score = daRating.score;

		if(daRating.noteSplash && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note);

		if(!note.ratingDisabled)
			songHits++;

		var uiPrefix:String = "";
		var uiPostfix:String = '';
		var antialias:Bool = ClientPrefs.data.antialiasing;

		if (PlayState.stageUI != "normal")
		{
			uiPrefix = '${PlayState.stageUI}UI/';
			if (PlayState.isPixelStage) uiPostfix = '-pixel';
			antialias = !PlayState.isPixelStage;
		}

		// PERF: resetea la caché solo cuando cambia el skin del HUD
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
			rating.setGraphicSize(Std.int(rating.width * PlayState.daPixelZoom * 0.85));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * PlayState.daPixelZoom * 0.85));
		}

		comboSpr.updateHitbox();
		rating.updateHitbox();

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
			numScore.x = placement + (43 * daLoop) - 90 + ClientPrefs.data.comboOffset[2];
			numScore.y += 80 - ClientPrefs.data.comboOffset[3];

			if (!PlayState.isPixelStage) numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			else numScore.setGraphicSize(Std.int(numScore.width * PlayState.daPixelZoom));
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			numScore.visible = !ClientPrefs.data.hideHud;
			numScore.antialiasing = antialias;

			//if (combo >= 10 || combo == 0)
			if(showComboNum)
				comboGroup.add(numScore);

			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					releasePopup(numScore);
				},
				startDelay: Conductor.crochet * 0.002 / playbackRate
			});

			daLoop++;
			if(numScore.x > xThing) xThing = numScore.x;
		}
		comboSpr.x = xThing + 50;
		FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(tween:FlxTween)
			{
				releasePopup(rating);
			},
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

	private function onKeyPress(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = PlayState.getKeyFromEvent(keysArray, eventKey);
		//trace('Pressed: ' + eventKey);

		if (!controls.controllerMode)
		{
			#if debug
			//Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey)) return;
			#end
	
			if(FlxG.keys.checkStatus(eventKey, JUST_PRESSED)) keyPressed(key);
		}
	}

	private function keyPressed(key:Int)
	{
		if(key < 0 || key >= keysArray.length) return;

		// more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if(Conductor.songPosition >= 0) Conductor.songPosition = inst.time + Conductor.offset;

		// obtain the two best notes the player can hit (single pass, no filter/sort allocation)
		var funnyNote:Note = null;
		var doubleNote:Note = null;
		for (n in notes.members)
		{
			if (n == null || n.isSustainNote || n.noteData != key || !n.mustPress || !n.canBeHit || n.tooLate || n.wasGoodHit || n.blockHit)
				continue;
			if (funnyNote == null || PlayState.sortHitNotes(n, funnyNote) < 0)
			{
				doubleNote = funnyNote;
				funnyNote = n;
			}
			else if (doubleNote == null || PlayState.sortHitNotes(n, doubleNote) < 0)
				doubleNote = n;
		}

		var shouldMiss:Bool = !ClientPrefs.data.ghostTapping;

		if (funnyNote != null) {
			if (doubleNote != null && doubleNote.noteData == funnyNote.noteData) {
				// if the note has a 0ms distance (is on top of the current note), kill it
				if (Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
					invalidateNote(doubleNote);
				else if (doubleNote.strumTime < funnyNote.strumTime)
				{
					// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
					funnyNote = doubleNote;
				}
			}

			goodNoteHit(funnyNote);
		}

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = playerStrums.members[key];
		if(spr != null && spr.animation.curAnim.name != 'confirm')
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = PlayState.getKeyFromEvent(keysArray, eventKey);
		//trace('Pressed: ' + eventKey);

		if(!controls.controllerMode && key > -1) keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		if(key < 0 || key >= keysArray.length) return;
		var spr:StrumNote = playerStrums.members[key];
		if(spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
		}
	}

	#if TOUCH_CONTROLS_ALLOWED
	private function getMobileButtonLane(button:TouchButton):Int
	{
		if (button == null || button.IDs == null || button.IDs.length < 1)
			return -1;
		var inputId:MobileInputID = button.IDs[0];
		if (inputId.toString().startsWith('HITBOX') && button.IDs.length > 1)
			inputId = button.IDs[1];
		var lane:Int = MobileInputID.toNoteLane(inputId);
		if (lane >= 0)
			return lane;
		return cast inputId;
	}

	private function onHintPress(button:TouchButton):Void
	{
		var buttonCode:Int = getMobileButtonLane(button);
		if (buttonCode < 0)
			return;
		if (button.justPressed) keyPressed(buttonCode);
	}

	private function onHintRelease(button:TouchButton):Void
	{
		var buttonCode:Int = getMobileButtonLane(button);
		if (buttonCode > -1) keyReleased(buttonCode);
	}
	#end
	
	// Hold notes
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
		if(controls.controllerMode && pressArray.contains(true))
			for (i in 0...pressArray.length)
				if(pressArray[i])
					keyPressed(i);

		// rewritten inputs???
		if (notes.length > 0) {
			for (n in notes) { // I can't do a filter here, that's kinda awesome
				var canHit:Bool = (n != null && n.noteData >= 0 && n.noteData < keysArray.length && n.canBeHit && n.mustPress &&
					!n.tooLate && !n.wasGoodHit && !n.blockHit);

				if (guitarHeroSustains)
					canHit = canHit && n.parent != null && n.parent.wasGoodHit;

				if (canHit && n.isSustainNote) {
					var released:Bool = n.noteData >= holdArray.length || !holdArray[n.noteData];
					
					if (!released)
						goodNoteHit(n);
				}
			}
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(controls.controllerMode && releaseArray.contains(true))
			for (i in 0...releaseArray.length)
				if(releaseArray[i])
					keyReleased(i);
	}

	
	function opponentNoteHit(note:Note):Void
	{
		if (PlayState.SONG.needsVoices && opponentVocals.length <= 0)
			vocals.volume = 1;

		var strum:StrumNote = opponentStrums.members[Std.int(Math.abs(note.noteData))];
		if(strum != null) {
			strum.playAnim('confirm', true);
			strum.resetAnim = Conductor.stepCrochet * 1.25 / 1000 / playbackRate;
		}
		note.hitByOpponent = true;

		spawnHoldSplashOnNote(note);

		if (!note.isSustainNote)
			invalidateNote(note);
	}

	function goodNoteHit(note:Note):Void
	{
		if(note.wasGoodHit) return;

		note.wasGoodHit = true;
		if (note.hitsoundVolume > 0 && !note.hitsoundDisabled)
			FlxG.sound.play(Paths.sound(note.hitsound), note.hitsoundVolume);

		if(note.hitCausesMiss) {
			noteMiss(note);
			if(!note.noteSplashData.disabled && !note.isSustainNote)
				spawnNoteSplashOnNote(note);

			if (!note.isSustainNote)
				invalidateNote(note);
			return;
		}

		if (!note.isSustainNote)
		{
			combo++;
			if(combo > 9999) combo = 9999;
			popUpScore(note);
		}

		var spr:StrumNote = playerStrums.members[note.noteData];
		if(spr != null) spr.playAnim('confirm', true);
		vocals.volume = 1;

		spawnHoldSplashOnNote(note);

		if (!note.isSustainNote)
			invalidateNote(note);
		updateScore();
	}
	
	function noteMiss(daNote:Note):Void { //You didn't hit the key and let it go offscreen, also used by Hurt Notes
		//Dupe note remove (plain reverse loop instead of forEachAlive closure)
		var hasDupe:Bool = false;
		var dupeIdx:Int = notes.length - 1;
		while (dupeIdx >= 0)
		{
			var note:Note = notes.members[dupeIdx--];
			if (note != null && note.exists && note.alive
				&& daNote != note && daNote.mustPress && daNote.noteData == note.noteData && daNote.isSustainNote == note.isSustainNote
				&& Math.abs(daNote.strumTime - note.strumTime) < 1)
			{
				hasDupe = true;
				break;
			}
		}
		if (hasDupe)
			invalidateNote(daNote);

		if (daNote != null && guitarHeroSustains && daNote.parent == null) {
			if(daNote.tail.length > 0) {
				daNote.alpha = 0.35;
				for(childNote in daNote.tail) {
					childNote.alpha = daNote.alpha;
					childNote.missed = true;
					childNote.canBeHit = false;
					childNote.ignoreNote = true;
					childNote.tooLate = true;
				}
				daNote.missed = true;
				daNote.canBeHit = false;
			}

			if (daNote.missed)
				return;
		}

		if (daNote != null && guitarHeroSustains && daNote.parent != null && daNote.isSustainNote) {
			if (daNote.missed)
				return; 
			
			var parentNote:Note = daNote.parent;
			if (parentNote.wasGoodHit && parentNote.tail.length > 0) {
				for (child in parentNote.tail) if (child != daNote) {
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
			}
		}

		// score and data
		songMisses++;
		updateScore();
		vocals.volume = 0;
		combo = 0;
	}

	public function invalidateNote(note:Note):Void {
		notes.remove(note, true);
		note.destroy();
	}

	public function spawnHoldSplashOnNote(note:Note) {
		if (ClientPrefs.data.holdSplashAlpha <= 0)
			return;

		if (note != null) {
			var group:FlxTypedGroup<StrumNote> = note.mustPress ? playerStrums : opponentStrums;
			var strum:StrumNote = note.noteData >= 0 && note.noteData < group.length ? group.members[note.noteData] : null;

			if(strum != null && note.tail.length != 0)
				spawnHoldSplash(note);
		}
	}

	public function spawnHoldSplash(note:Note) {
		var group:FlxTypedGroup<StrumNote> = note.mustPress ? playerStrums : opponentStrums;
		var strum:StrumNote = note.noteData >= 0 && note.noteData < group.length ? group.members[note.noteData] : null;
		if(strum == null) return;
		var end:Note = note.isSustainNote ? note.parent.tail[note.parent.tail.length - 1] : note.tail[note.tail.length - 1];
		var splash:SustainSplash = grpHoldSplashes.recycle(SustainSplash);
		splash.setupSusSplash(strum, note, playbackRate);
		grpHoldSplashes.add(end.noteHoldSplash = splash);
	}

	function spawnNoteSplashOnNote(note:Note) {
		if(note != null) {
			var strum:StrumNote = playerStrums.members[note.noteData];
			if(strum != null)
				spawnNoteSplash(strum.x, strum.y, note.noteData, note, strum);
		}
	}

	function spawnNoteSplash(x:Float, y:Float, data:Int, ?note:Note = null, strum:StrumNote) {
		var splash:NoteSplash = new NoteSplash();
		splash.babyArrow = strum;
		splash.spawnSplashNote(note);
		grpNoteSplashes.add(splash);
	}

	function updateScore()
		scoreTxt.text = 'Hits: $songHits | Misses: $songMisses';
}
