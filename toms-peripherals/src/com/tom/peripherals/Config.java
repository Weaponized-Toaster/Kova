package com.tom.peripherals;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Properties;

import net.fabricmc.loader.api.FabricLoader;

/** 26.3 port: a plain properties file, so the mod does not need a config library. */
public class Config {
	public static int maxScreenSize = 16, maxVRAMSize = 16 * 1024 * 1024;

	public static void load() {
		Path file = FabricLoader.getInstance().getConfigDir().resolve("toms_peripherals.properties");
		Properties p = new Properties();
		try {
			if (Files.exists(file)) {
				try (var in = Files.newBufferedReader(file)) {
					p.load(in);
				}
			}
			maxScreenSize = read(p, "maxScreenSize", maxScreenSize, 1, 64);
			maxVRAMSize = read(p, "maxVRAMSize", maxVRAMSize, 16384, Integer.MAX_VALUE);
			if (!Files.exists(file)) {
				Files.createDirectories(file.getParent());
				try (var out = Files.newBufferedWriter(file)) {
					p.store(out, "maxScreenSize: monitor blocks per side (1-64). maxVRAMSize: bytes per GPU.");
				}
			}
		} catch (IOException | IllegalArgumentException e) {
			PeripheralsMod.LOGGER.error("Could not load {}", file, e);
		}
	}

	private static int read(Properties p, String key, int def, int min, int max) {
		int v = Integer.parseInt(p.getProperty(key, Integer.toString(def)).trim());
		p.setProperty(key, Integer.toString(v));
		return Math.clamp(v, min, max);
	}
}
