package com.tom.peripherals;

import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayNetworking;
import net.fabricmc.fabric.api.client.rendering.v1.BlockEntityRendererRegistry;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.screens.MenuScreens;

import com.tom.peripherals.client.KeyboardScreen;
import com.tom.peripherals.client.MonitorBlockEntityRenderer;
import com.tom.peripherals.network.DataPacket;
import com.tom.peripherals.util.IDataReceiver;
import com.tom.peripherals.util.ImageIO;
import com.tom.peripherals.util.NativeImageIO;

public class PeripheralsModClient implements ClientModInitializer {

	@Override
	public void onInitializeClient() {
		BlockEntityRendererRegistry.register(Content.monitorBE.get(), MonitorBlockEntityRenderer::new);
		MenuScreens.register(Content.keyboardMenu.get(), KeyboardScreen::new);
		ImageIO.handler = new NativeImageIO();

		ClientPlayNetworking.registerGlobalReceiver(DataPacket.ID, (p, c) -> {
			if(Minecraft.getInstance().gui.screen() instanceof IDataReceiver d) {
				d.receive(p.tag());
			}
		});


	}

}
