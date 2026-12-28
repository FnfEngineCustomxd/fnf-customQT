package options;

import options.Option;

class CheatsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Cheats';
		rpcTitle = 'Cheats Menu';

		addOption(new Option('Auto Dodge', 'Las sierras KB se esquivan solas.\nCon cheats no se guardan récords.', 'cheatAutoDodge', BOOL));
		addOption(new Option('Vida Infinita', 'No puedes morir.\nCon cheats no se guardan récords.', 'cheatInfiniteHealth', BOOL));
		addOption(new Option('Botplay', 'El juego toca solo.\nCon cheats no se guardan récords.', 'cheatBotplay', BOOL));

		var speed:Option = new Option('Velocidad', 'Velocidad de la canción (100% = normal).\nDistinta de 100% no guarda récords.', 'cheatSpeed', PERCENT);
		speed.scrollSpeed = 1;
		speed.minValue = 0.5;
		speed.maxValue = 2;
		speed.changeValue = 0.05;
		speed.decimals = 2;
		addOption(speed);

		super();
	}
}
