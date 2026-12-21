package com.tom.peripherals.util;

import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.IntBuffer;

import org.lwjgl.stb.STBImage;
import org.lwjgl.system.MemoryStack;
import org.lwjgl.system.MemoryUtil;

import com.mojang.blaze3d.platform.NativeImage;
import com.mojang.blaze3d.platform.TextureUtil;

import com.tom.peripherals.math.Vec2i;

/** Reads with the game's own decoder. Writing uses the shared Java encoder: 26.3 can only write images to files. */
public class NativeImageIO extends AWTImageIO {

	@Override
	public Image read(InputStream f) throws IOException {
		try(NativeImage ni = NativeImage.read(f)) {
			Image i = new Image(ni.getWidth(), ni.getHeight());
			for(int y = 0;y<ni.getHeight();y++) {
				for(int x = 0;x<ni.getWidth();x++) {
					i.setRGB(x, y, ni.getPixel(x, y));
				}
			}
			return i;
		}
	}

	@Override
	public Vec2i getSize(InputStream din) throws IOException {
		ByteBuffer byteBufferIn = null;
		try (MemoryStack memorystack = MemoryStack.stackPush()) {
			byteBufferIn = TextureUtil.readResource(din);
			byteBufferIn.rewind();
			IntBuffer w = memorystack.mallocInt(1);
			IntBuffer h = memorystack.mallocInt(1);
			IntBuffer channels = memorystack.mallocInt(1);
			if(!STBImage.stbi_info_from_memory(byteBufferIn, w, h, channels)) {
				throw new IOException("Could not load image: " + STBImage.stbi_failure_reason());
			}
			return new Vec2i(w.get(0), h.get(0));
		} finally {
			MemoryUtil.memFree(byteBufferIn);
		}
	}
}
