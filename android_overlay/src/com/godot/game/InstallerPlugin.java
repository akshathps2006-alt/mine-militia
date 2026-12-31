package com.godot.game;

import android.app.Activity;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Godot plugin singleton "MineInstaller": lets GDScript start the Android package installer. */
public class InstallerPlugin extends GodotPlugin {
	public InstallerPlugin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "MineInstaller";
	}

	@UsedByGodot
	public boolean canInstall() {
		Activity a = getActivity();
		return a != null && Installer.canInstall(a);
	}

	@UsedByGodot
	public String install(String path) {
		Activity a = getActivity();
		if (a == null) {
			return "ERROR no activity";
		}
		return Installer.install(a, path);
	}

	@UsedByGodot
	public void downloadStart(String url, String path) {
		Downloader.start(url, path);
	}

	@UsedByGodot
	public String downloadInfo() {
		return Downloader.info();
	}

	@UsedByGodot
	public void downloadCancel() {
		Downloader.cancel();
	}
}
