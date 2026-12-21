package com.tom.peripherals.item;

import java.util.function.Consumer;

import net.minecraft.network.chat.Component;
import net.minecraft.world.item.BlockItem;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.TooltipFlag;
import net.minecraft.world.item.component.TooltipDisplay;
import net.minecraft.world.level.block.Block;

import com.tom.peripherals.client.ClientUtil;

/** 26.3 port: blocks no longer add tooltips themselves, so their items do. */
public class InfoBlockItem extends BlockItem {
	private final String key;

	public InfoBlockItem(Block block, Properties properties, String key) {
		super(block, properties);
		this.key = key;
	}

	@Override
	public void appendHoverText(ItemStack stack, TooltipContext context, TooltipDisplay display, Consumer<Component> tooltip, TooltipFlag flag) {
		ClientUtil.tooltip(key, tooltip);
	}
}
