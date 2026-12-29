package com.godot.game;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;

import androidx.core.content.FileProvider;

import java.io.File;

/** Installs a downloaded APK from inside the game. Called from GDScript through JavaClassWrapper. */
public class Installer {
	public static boolean canInstall(Activity a) {
		if (Build.VERSION.SDK_INT < 26) {
			return true;
		}
		return a.getPackageManager().canRequestPackageInstalls();
	}

	/** Returns OK, NEED_PERMISSION or ERROR text. */
	public static String install(Activity a, String path) {
		try {
			if (!canInstall(a)) {
				Intent s = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + a.getPackageName()));
				s.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
				a.startActivity(s);
				return "NEED_PERMISSION";
			}
			File f = new File(path);
			Uri uri = FileProvider.getUriForFile(a, a.getPackageName() + ".fileprovider", f);
			Intent i = new Intent(Intent.ACTION_VIEW);
			i.setDataAndType(uri, "application/vnd.android.package-archive");
			i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
			a.startActivity(i);
			return "OK";
		} catch (Throwable t) {
			return "ERROR " + t;
		}
	}
}
