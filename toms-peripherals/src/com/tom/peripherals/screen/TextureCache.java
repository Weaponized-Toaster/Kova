package com.tom.peripherals.screen;

import net.minecraft.resources.Identifier;

public interface TextureCache {
	void invalidate();
	void cleanup();
	Identifier getTexture();
}
