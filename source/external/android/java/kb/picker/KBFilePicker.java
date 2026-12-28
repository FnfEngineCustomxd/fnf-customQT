package kb.picker;

import android.app.Activity;
import android.content.ClipData;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.provider.OpenableColumns;

import org.haxe.extension.Extension;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.List;

/** Abre "Archivos" de Android y copia el PNG y el XML elegidos a la carpeta de importación. */
public class KBFilePicker extends Extension
{
	private static final int REQUEST = 0x4B42;
	private static String target;
	private static volatile String result;
	private static boolean json;

	/** Elige un solo .json y lo copia como import.json; poll() devuelve su nombre original. */
	public static void pickJson(String folder)
	{
		pick(folder);
		json = true;
	}

	public static void pick(final String folder)
	{
		target = folder;
		json = false;
		result = null;
		Extension.mainActivity.runOnUiThread(new Runnable()
		{
			public void run()
			{
				try
				{
					Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
					intent.addCategory(Intent.CATEGORY_OPENABLE);
					intent.setType("*/*");
					intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
					Extension.mainActivity.startActivityForResult(intent, REQUEST);
				}
				catch (Exception e)
				{
					result = "!No se pudo abrir Archivos.";
				}
			}
		});
	}

	/** "" = sigue esperando, "-" = cancelado, "!..." = error, otro = nombre de la skin. */
	public static String poll()
	{
		if (result == null)
			return "";
		String value = result;
		result = null;
		return value;
	}

	@Override
	public boolean onActivityResult(int requestCode, int resultCode, Intent data)
	{
		if (requestCode != REQUEST)
			return true;
		if (resultCode != Activity.RESULT_OK || data == null)
		{
			result = "-";
			return false;
		}
		try
		{
			List<Uri> uris = new ArrayList<Uri>();
			ClipData clip = data.getClipData();
			if (clip != null)
				for (int i = 0; i < clip.getItemCount(); i++)
					uris.add(clip.getItemAt(i).getUri());
			else if (data.getData() != null)
				uris.add(data.getData());

			if (json)
			{
				String file = uris.isEmpty() ? "" : fileName(uris.get(0));
				if (!file.toLowerCase().endsWith(".json"))
				{
					result = "!Ese archivo no es un .json";
					return false;
				}
				new File(target).mkdirs();
				copy(uris.get(0), new File(target, "import.json"));
				result = file;
				return false;
			}

			Uri png = null;
			Uri xml = null;
			String name = null;
			for (Uri uri : uris)
			{
				String file = fileName(uri);
				String lower = file.toLowerCase();
				if (lower.endsWith(".png"))
				{
					png = uri;
					name = file.substring(0, file.length() - 4);
				}
				else if (lower.endsWith(".xml"))
					xml = uri;
			}
			if (uris.size() != 2 || png == null || xml == null)
			{
				result = "!Elige 2 archivos: un PNG y su XML (deja pulsado para marcar varios).";
				return false;
			}
			name = name.replaceAll("[^A-Za-z0-9 _-]", "");
			if (name.length() == 0)
				name = "skin";
			new File(target).mkdirs();
			copy(png, new File(target, name + ".png"));
			copy(xml, new File(target, name + ".xml"));
			result = name;
		}
		catch (Exception e)
		{
			result = "!No se pudieron copiar los archivos.";
		}
		return false;
	}

	private static String fileName(Uri uri)
	{
		Cursor cursor = Extension.mainActivity.getContentResolver().query(uri, new String[] {OpenableColumns.DISPLAY_NAME}, null, null, null);
		if (cursor != null)
		{
			try
			{
				if (cursor.moveToFirst() && cursor.getString(0) != null)
					return cursor.getString(0);
			}
			finally
			{
				cursor.close();
			}
		}
		String last = uri.getLastPathSegment();
		return last == null ? "" : last;
	}

	private static void copy(Uri from, File to) throws Exception
	{
		InputStream in = Extension.mainActivity.getContentResolver().openInputStream(from);
		try
		{
			OutputStream out = new FileOutputStream(to);
			try
			{
				byte[] buffer = new byte[65536];
				int count;
				while ((count = in.read(buffer)) > 0)
					out.write(buffer, 0, count);
			}
			finally
			{
				out.close();
			}
		}
		finally
		{
			in.close();
		}
	}
}
