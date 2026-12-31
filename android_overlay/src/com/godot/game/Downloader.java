package com.godot.game;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/** Downloads the update APK with Android's own network stack on a background thread. */
public class Downloader {
	private static volatile long done = 0;
	private static volatile long total = 0;
	private static volatile String state = "idle";
	private static volatile String message = "";
	private static volatile boolean cancelled = false;

	public static synchronized void start(final String url, final String path) {
		if ("running".equals(state)) {
			cancelled = true;
			try { Thread.sleep(300); } catch (InterruptedException e) { }
		}
		done = 0;
		total = 0;
		message = "";
		cancelled = false;
		state = "running";
		Thread t = new Thread(new Runnable() {
			@Override
			public void run() {
				work(url, path);
			}
		});
		t.setDaemon(true);
		t.start();
	}

	private static void work(String url, String path) {
		HttpURLConnection c = null;
		try {
			c = (HttpURLConnection) new URL(url).openConnection();
			c.setInstanceFollowRedirects(true);
			c.setConnectTimeout(15000);
			c.setReadTimeout(20000);
			c.setRequestProperty("User-Agent", "MineMilitia");
			c.setRequestProperty("Accept-Encoding", "identity");
			int code = c.getResponseCode();
			if (code != 200) {
				state = "error";
				message = "The download server answered " + code + ".";
				return;
			}
			total = c.getContentLengthLong();
			InputStream in = c.getInputStream();
			FileOutputStream out = new FileOutputStream(new File(path));
			byte[] buf = new byte[65536];
			int n;
			while ((n = in.read(buf)) > 0) {
				if (cancelled) {
					out.close();
					in.close();
					state = "cancelled";
					return;
				}
				out.write(buf, 0, n);
				done += n;
			}
			out.flush();
			out.close();
			in.close();
			if (total > 0 && done != total) {
				state = "error";
				message = "The connection dropped at " + (100 * done / total) + "%.";
				return;
			}
			state = "done";
		} catch (Throwable e) {
			state = "error";
			message = String.valueOf(e);
		} finally {
			if (c != null) {
				c.disconnect();
			}
		}
	}

	public static void cancel() {
		cancelled = true;
	}

	/** state|bytes|total|message */
	public static String info() {
		return state + "|" + done + "|" + total + "|" + message;
	}
}
