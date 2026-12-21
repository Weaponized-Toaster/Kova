package com.tom.peripherals.screen;

import java.nio.ByteOrder;
import java.util.concurrent.atomic.AtomicInteger;

import net.minecraft.client.Minecraft;
import net.minecraft.client.renderer.texture.DynamicTexture;
import net.minecraft.resources.Identifier;

import com.tom.peripherals.PeripheralsMod;
import com.tom.peripherals.block.entity.MonitorBlockEntity;

public class TextureCacheImpl implements TextureCache {
	private static final AtomicInteger NEXT_ID = new AtomicInteger();
	private final Identifier loc = Identifier.fromNamespaceAndPath(PeripheralsMod.ID, "dynamic/monitor_" + NEXT_ID.getAndIncrement());
	private DynamicTexture dynTex;
	private MonitorBlockEntity be;
	private boolean needsUpdate;

	public TextureCacheImpl(MonitorBlockEntity be) {
		this.be = be;
		this.needsUpdate = true;
	}

	@Override
	public void invalidate() {
		needsUpdate = true;
	}

	@Override
	public void cleanup() {
		be = null;
		if (dynTex != null)Minecraft.getInstance().getTextureManager().release(loc);
		dynTex = null;
	}

	@Override
	public Identifier getTexture() {
		if (be == null || be.screen.length == 0)return null;
		if (needsUpdate) {
			load(be.width, be.screen);
			needsUpdate = false;
		}
		return dynTex == null ? null : loc;
	}

	private void load(int w, int[] img) {
		int h = w > 0 ? img.length / w : 0;
		if (h == 0 || img.length != w * h) {
			PeripheralsMod.LOGGER.warn("Ignoring a monitor image with an invalid size");
			return;
		}
		if (dynTex == null || dynTex.getPixels().getWidth() != w || dynTex.getPixels().getHeight() != h) {
			dynTex = new DynamicTexture(loc::toString, w, h, false);
			// Registering also closes the previous texture.
			Minecraft.getInstance().getTextureManager().register(loc, dynTex);
		}
		// The GPU already stores pixels as ABGR, which is the image's own layout.
		dynTex.getPixels().getPixelBytes().order(ByteOrder.nativeOrder()).asIntBuffer().put(img);
		dynTex.upload();
	}
}
