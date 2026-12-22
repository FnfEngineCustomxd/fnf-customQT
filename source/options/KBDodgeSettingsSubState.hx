package options;

import options.Option;

class KBDodgeSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('kbdodge_menu', 'KB Dodge Settings');
		rpcTitle = 'KB Dodge Settings Menu';

		var option:Option = new Option('KB Dodge Mechanic',
			"If checked, songs with KB events get the saw attacks.\nPress SPACE or the extra button to dodge them. Uncheck to play those songs normally.",
			'kbDodge',
			BOOL);
		option.onChange = onChangeKBDodge;
		addOption(option);

		var option:Option = new Option('KB Dodge Mechanic 2',
			"Alternative version of the KB Dodge (glitch overlay, dodge events).\nCan't be enabled together with KB Dodge Mechanic. Press SPACE or the extra button to dodge.",
			'kbDodge2',
			BOOL);
		option.onChange = onChangeKBDodge2;
		addOption(option);

		var option:Option = new Option('Alert Volume',
			'Volume of the KB alert sounds.',
			'kbAlertVolume',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		var option:Option = new Option('Sawblade Volume',
			'Volume of the sawblade attack and hit sounds.',
			'kbSawVolume',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		var option:Option = new Option('Show Alerts',
			'If unchecked, the alert images are hidden (you still hear them).',
			'kbAlertVisible',
			BOOL);
		addOption(option);

		var option:Option = new Option('Show Sawblades',
			'If unchecked, the sawblade images are hidden (they still hit you).',
			'kbSawVisible',
			BOOL);
		addOption(option);

		var option:Option = new Option('Dodge Sound',
			'Plays a sound when you dodge.',
			'kbDodgeSound',
			BOOL);
		addOption(option);

		super();

		positionButton = new flixel.FlxSprite(FlxG.width - 400, 30).makeGraphic(370, 70, 0xFF2040A0);
		add(positionButton);
		var label = new flixel.text.FlxText(positionButton.x, positionButton.y + 20, 370, 'MOVE ALERTS / SAWS', 26);
		label.setFormat(Paths.font('vcr.ttf'), 26, flixel.util.FlxColor.WHITE, CENTER);
		add(label);
	}

	var positionButton:flixel.FlxSprite;

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		var open:Bool = FlxG.keys.justPressed.P;
		if (FlxG.mouse.justPressed && FlxG.mouse.overlaps(positionButton, camera))
			open = true;
		#if FLX_TOUCH
		for (touch in FlxG.touches.list)
			if (touch.justPressed && touch.overlaps(positionButton, camera))
				open = true;
		#end

		if (open)
			openSubState(new substates.KBPositionSubState());
	}

	// Las dos versiones de KB Dodge son excluyentes: al activar una se apaga la otra.
	function onChangeKBDodge()
	{
		if (ClientPrefs.data.kbDodge)
			ClientPrefs.data.kbDodge2 = false;
	}

	function onChangeKBDodge2()
	{
		if (ClientPrefs.data.kbDodge2)
			ClientPrefs.data.kbDodge = false;
	}
}
