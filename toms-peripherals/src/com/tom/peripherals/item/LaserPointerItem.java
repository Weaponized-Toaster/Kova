package com.tom.peripherals.item;

import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.Item;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.phys.BlockHitResult;

import com.tom.peripherals.block.entity.MonitorBlockEntity;

import dan200.computercraft.shared.peripheral.monitor.MonitorBlock;

public class LaserPointerItem extends Item {

	public LaserPointerItem(Item.Properties properties) {
		super(properties.stacksTo(1));
	}

	@Override
	public InteractionResult use(Level world, Player player, InteractionHand hand) {
		if (!world.isClientSide()) {
			BlockHitResult lookingAt = (BlockHitResult) player.pick(32, 0f, true);
			BlockState state = world.getBlockState(lookingAt.getBlockPos());
			if (state.getBlock() instanceof MonitorBlock || world.getBlockEntity(lookingAt.getBlockPos()) instanceof MonitorBlockEntity) {
				state.useWithoutItem(world, player, lookingAt);
			}
		}
		return InteractionResult.CONSUME;
	}
}
