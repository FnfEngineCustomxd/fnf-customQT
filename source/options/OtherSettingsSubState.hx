package options;

import options.Option;

class OtherSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('others_menu', 'Others');
		rpcTitle = 'Other Settings Menu';

		var option:Option = new Option('Script Safe Mode',
			'Fixes curly quotes and invisible characters in memory,\nand disables functions that keep crashing.',
			'safeScripts',
			BOOL);
		addOption(option);

		addOption(new Option('Script & Shader Helper',
			'Warns about slow scripts and prepares song shaders\nat the start to reduce stutters.',
			'scriptHelper',
			BOOL));

		addOption(new Option('Old Chart Editor',
			'Uses the previous Chart Editor interface.\nOff: new mobile toolbar and record mode.',
			'oldChartEditor',
			BOOL));

		super();
	}
}
