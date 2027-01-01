package options;

import options.Option;
import objects.KBSkins;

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

		var option:Option = new Option('Dodge Buff (Mobile)',
			'Easier dodging: longer window, late presses are forgiven and lag spikes do not count.\nMade for phones, also works on PC.',
			'kbDodgeBuff',
			BOOL);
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

		for (i in 1...7)
		{
			var size:Option = new Option('Alert $i Size', 'Size of alert level $i. 100% is the original size.', 'kbAlertSize$i', PERCENT);
			size.scrollSpeed = 1.6;
			size.minValue = 0.5;
			size.maxValue = 2;
			size.changeValue = 0.1;
			size.decimals = 1;
			addOption(size);
		}

		addOption(new Option('Separate Alert Positions', 'Each alert level gets its own position.\nSet them in Move Alerts.', 'kbAlertSeparate', BOOL));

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

		alertSkin = skinOption('Alert Skin', 'kbAlertSkin', KBSkins.ALERT);
		sawSkin = skinOption('Sawblade Skin', 'kbSawSkin', KBSkins.SAW);

		moveAlerts = actionOption('Move Alerts', 'Choose where the alerts appear.');
		moveSaws = actionOption('Move Sawblades', 'Choose where the sawblades appear.');

		addOption(new Option('Dodge Timing',
			'How forgiving the dodge is.\nEasy lasts longer, Hard needs precision.',
			'kbDodgeTiming',
			STRING, ['Easy', 'Normal', 'Hard']));

		addOption(new Option('KB Shader V1',
			'The first alert and sawblade shader.\nNeeds Shaders and Flashing Lights.',
			'kbShaderV1',
			BOOL));

		addOption(new Option('KB Shader V2',
			'Shockwave and scanlines shader.\nNeeds Shaders and Flashing Lights.',
			'kbShaderV2',
			BOOL));

		addOption(new Option('KB Vignettes',
			'Turns the alert vignettes on or off.',
			'kbVignette',
			BOOL));

		addOption(new Option('Vignette Alert Color',
			'The vignette takes the color of the alert.\nTurn it off if you get lag.',
			'kbVignetteColor',
			BOOL));

		super();
	}

	var moveAlerts:Option;
	var moveSaws:Option;
	var alertSkin:Option;
	var sawSkin:Option;

	function skinOption(name:String, variable:String, kind:String):Option
	{
		var option:Option = new Option(name, 'LEFT/RIGHT changes the skin.\nACCEPT or tap to import (PNG + XML) or delete.',
			variable, STRING, skinList(kind));
		return addOption(option);
	}

	/** Entrada de menú que solo abre una pantalla (no guarda ningún valor). */
	function actionOption(name:String, description:String):Option
	{
		var option:Option = new Option(name, description, 'kbMenuAction', STRING, ['OPEN']);
		option.getValue = function():Dynamic return 'OPEN';
		option.setValue = function(value:Dynamic):Dynamic return value;
		return addOption(option);
	}

	function skinList(kind:String):Array<String>
	{
		var list:Array<String> = [KBSkins.DEFAULT].concat(KBSkins.list(kind));
		if (list.indexOf(KBSkins.selected(kind)) == -1)
			KBSkins.select(kind, KBSkins.DEFAULT);
		return list;
	}

	override function onAcceptPress()
	{
		if (curOption == alertSkin)
			openSubState(new substates.KBSkinSubState(KBSkins.ALERT));
		else if (curOption == sawSkin)
			openSubState(new substates.KBSkinSubState(KBSkins.SAW));
		else if (curOption == moveAlerts)
			openSubState(new substates.KBPositionSubState(false));
		else if (curOption == moveSaws)
			openSubState(new substates.KBPositionSubState(true));
		else
			super.onAcceptPress();
	}

	override function closeSubState()
	{
		super.closeSubState();
		// La subpantalla se queda como "instancia actual": sin esto el pad táctil deja de responder
		MusicBeatSubstate.instance = this;
		nextAccept = 5;
		for (option in [alertSkin, sawSkin])
		{
			option.options = skinList(option == alertSkin ? KBSkins.ALERT : KBSkins.SAW);
			option.curOption = option.options.indexOf(option.getValue());
			updateTextFrom(option);
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (nextAccept <= 0 && subState == null && (curOption == alertSkin || curOption == sawSkin || curOption == moveAlerts || curOption == moveSaws)
			&& controls.ACCEPT)
		{
			onAcceptPress();
			return;
		}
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
