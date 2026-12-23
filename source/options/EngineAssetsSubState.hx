package options;

import backend.AssetToggles;
import options.Option;

/** Activa o desactiva carpetas de assets del engine. */
class EngineAssetsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('engine_assets_menu', 'Engine Assets');
		rpcTitle = 'Engine Assets Menu';

		var groups:Array<String> = AssetToggles.groups();

		toggle('All Assets', 'Turns every folder below on or off.\nRestart the game after changing this.', groups);
		toggle('All Images', 'Unchecked = hides only the engine images (sounds and data stay).\nRestart the game after changing this.', [AssetToggles.IMAGES]);
		for (group in groups)
		{
			var name:String = group.replace('shared/', '').replace('_', ' ');
			toggle(name.replace('/', ' - '), 'assets/$group\nUnchecked = hidden. Restart the game after changing this.', [group]);
		}

		super();
	}

	function toggle(name:String, description:String, groups:Array<String>):Void
	{
		var option:Option = new Option(name, description, 'assetToggle', BOOL);
		option.defaultValue = true;
		option.getValue = function():Dynamic
		{
			for (group in groups)
				if (!AssetToggles.isEnabled(group))
					return false;
			return true;
		};
		option.setValue = function(value:Dynamic):Dynamic
		{
			AssetToggles.set(groups, value == true);
			return value;
		};
		// Actualiza las demás casillas (la de "All Assets" incluida)
		option.onChange = function() reloadCheckboxes();
		addOption(option);
	}
}
