package kb.wallpaper;

import android.app.WallpaperManager;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Environment;
import android.provider.Settings;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Rect;
import android.graphics.drawable.BitmapDrawable;
import android.graphics.drawable.Drawable;
import android.os.Build;
import android.util.DisplayMetrics;

import org.haxe.extension.Extension;

import java.io.File;
import java.io.FileOutputStream;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Cambia el fondo de inicio guardando antes el original. Si no puede guardarlo, no cambia nada. */
public class KBWallpaper extends Extension
{
	// Un solo hilo: cambiar y restaurar nunca se pisan
	private static final ExecutorService worker = Executors.newSingleThreadExecutor();

	private static File backup()
	{
		return new File(Extension.mainContext.getFilesDir(), "wallpaper_backup.png");
	}

	/** Pide el permiso necesario para poder leer (y así guardar) el fondo actual. */
	public static void request()
	{
		Extension.mainActivity.runOnUiThread(new Runnable()
		{
			public void run()
			{
				try
				{
					if (Build.VERSION.SDK_INT >= 30)
					{
						if (!Environment.isExternalStorageManager())
							Extension.mainActivity.startActivity(new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
								Uri.parse("package:" + Extension.mainContext.getPackageName())));
					}
					else if (Build.VERSION.SDK_INT >= 23
						&& Extension.mainActivity.checkSelfPermission("android.permission.READ_EXTERNAL_STORAGE") != PackageManager.PERMISSION_GRANTED)
						Extension.mainActivity.requestPermissions(new String[] {"android.permission.READ_EXTERNAL_STORAGE"}, 0x4B57);
				}
				catch (Exception e)
				{
					android.util.Log.w("KBWallpaper", e);
				}
			}
		});
	}

	public static void set(final String path)
	{
		worker.execute(new Runnable()
		{
			public void run()
			{
				try
				{
					WallpaperManager manager = WallpaperManager.getInstance(Extension.mainContext);
					// Un fondo animado no se puede volver a poner: se respeta
					if (manager.getWallpaperInfo() != null)
						return;
					if (!backup().exists())
					{
						Drawable current = manager.getDrawable();
						if (!(current instanceof BitmapDrawable))
							return;
						File temp = new File(backup().getPath() + ".tmp");
						FileOutputStream out = new FileOutputStream(temp);
						boolean saved;
						try
						{
							saved = ((BitmapDrawable) current).getBitmap().compress(Bitmap.CompressFormat.PNG, 100, out);
						}
						finally
						{
							out.close();
						}
						// Sin una copia completa del original no se cambia nada
						if (!saved || !temp.renameTo(backup()))
							return;
					}
					Bitmap image = BitmapFactory.decodeFile(path);
					if (image != null)
						apply(manager, cover(image));
				}
				catch (Exception e)
				{
					android.util.Log.w("KBWallpaper", e);
				}
			}
		});
	}

	public static void restore()
	{
		worker.execute(new Runnable()
		{
			public void run()
			{
				try
				{
					if (!backup().exists())
						return;
					Bitmap old = BitmapFactory.decodeFile(backup().getAbsolutePath());
					// La copia solo se borra si el original quedó puesto; si falla, se reintenta al abrir
					if (old == null)
						return;
					apply(WallpaperManager.getInstance(Extension.mainContext), old);
					backup().delete();
				}
				catch (Exception e)
				{
					android.util.Log.w("KBWallpaper", e);
				}
			}
		});
	}

	/** Recorta al centro para llenar la pantalla en vertical sin deformar. */
	private static Bitmap cover(Bitmap image)
	{
		DisplayMetrics metrics = new DisplayMetrics();
		Extension.mainActivity.getWindowManager().getDefaultDisplay().getRealMetrics(metrics);
		int width = Math.min(metrics.widthPixels, metrics.heightPixels);
		int height = Math.max(metrics.widthPixels, metrics.heightPixels);
		float scale = Math.max((float) width / image.getWidth(), (float) height / image.getHeight());
		int cropW = Math.round(width / scale);
		int cropH = Math.round(height / scale);
		int left = (image.getWidth() - cropW) / 2;
		int top = (image.getHeight() - cropH) / 2;
		Bitmap result = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
		new Canvas(result).drawBitmap(image, new Rect(left, top, left + cropW, top + cropH),
			new Rect(0, 0, width, height), new Paint(Paint.FILTER_BITMAP_FLAG));
		return result;
	}

	private static void apply(WallpaperManager manager, Bitmap bitmap) throws Exception
	{
		if (Build.VERSION.SDK_INT >= 24)
			manager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_SYSTEM);
		else
			manager.setBitmap(bitmap);
	}
}
