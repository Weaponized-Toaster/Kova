package com.tom.peripherals.client;

import java.util.function.Consumer;

import net.minecraft.ChatFormatting;
import net.minecraft.client.Minecraft;
import net.minecraft.client.resources.language.I18n;
import net.minecraft.network.chat.Component;

public class ClientUtil {

	public static void tooltip(String key, Consumer<Component> tooltip, Object... args) {
		tooltip(key, true, tooltip, args);
	}

	public static void tooltip(String key, boolean addShift, Consumer<Component> tooltip, Object... args) {
		if(Minecraft.getInstance().hasShiftDown()) {
			String[] sp = I18n.get("tooltip.toms_peripherals." + key, args).split("\\\\");
			for (int i = 0; i < sp.length; i++) {
				tooltip.accept(Component.literal(sp[i]));
			}
		} else if(addShift) {
			tooltip.accept(Component.translatable("tooltip.toms_peripherals.hold_shift_for_info").withStyle(ChatFormatting.ITALIC, ChatFormatting.GRAY));
		}
	}
}
