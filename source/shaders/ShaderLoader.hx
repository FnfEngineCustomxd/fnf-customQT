package shaders;

#if (!flash && sys)
import shaders.ErrorHandlerShader.ErrorHandledRuntimeShader;

/** Punto único para crear shaders: [frag, vert, rutaHxc]. */
class ShaderLoader
{
	public static function build(name:String, data:Array<String>):ErrorHandledRuntimeShader
	{
		#if HSCRIPT_ALLOWED
		if (data.length > 2 && data[2] != null)
			return HxcShader.load(name, data[2], data[0], data[1]);
		#end

		var shader = new ErrorHandledRuntimeShader(name, ShaderCompat.fixFragment(name, data[0]), ShaderCompat.fixVertex(data[1]));
		if (ShaderCompat.isShadertoy(name))
			ShaderCompat.track(shader);
		return shader;
	}
}
#end
