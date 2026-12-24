package mikolka.vslice.ui.disclaimer;

import flixel.FlxState;

class OutdatedState extends WarningState
{

	public function new(newVersion:String,nextState:FlxState) {
		final escape:String = (controls.mobileC) ? 'B' : 'ESCAPE';

		var guh = "Oye, estás usando una versión\n
		desactualizada de P-Slice Engine (" + MainMenuState.pSliceVersion + ").\n
		¡Actualiza a la " + newVersion + "!\n
		Pulsa "+escape+" para continuar de todos modos.\n
		\n
		¡Gracias por usar el Engine!";
		super(guh,() ->{
			CoolUtil.browserLoad("https://github.com/Psych-Slice/P-Slice/releases");
			if(onExit != null) onExit();
		},onExit,nextState);
	}
}
class FlashingState extends WarningState{
	public function new(nextState:FlxState) {

		final enter:String = controls.mobileC ? 'A' : 'ENTER';
		final escape:String = controls.mobileC ? 'B' : 'ESCAPE';
		var text = "¡Cuidado!\n
			¡Este mod tiene luces parpadeantes!\n
			Pulsa " + enter + " para desactivarlas ahora o ve al menú de Opciones.\n
			Pulsa " + escape + " para ignorar este mensaje.\n
			¡Quedas advertido!";
		super(text,() ->{
			#if LEGACY_PSYCH
			ClientPrefs.flashing = false;
			#else
			ClientPrefs.data.flashing = false;
			#end
			ClientPrefs.saveSettings();
		},() ->{},nextState);
	}
}
