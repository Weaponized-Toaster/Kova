package com.tom.peripherals;

import org.slf4j.Logger;

import net.fabricmc.api.ModInitializer;

import com.mojang.logging.LogUtils;

import com.tom.peripherals.gpu.font.FontManager;
import com.tom.peripherals.network.Network;
import com.tom.peripherals.platform.AbstractPeripheralBlockEntity;
import com.tom.peripherals.platform.Platform;

import dan200.computercraft.api.peripheral.PeripheralLookup;


public class PeripheralsMod implements ModInitializer {
	public static final String ID = "toms_peripherals";
	public static final Logger LOGGER = LogUtils.getLogger();

	@Override
	public void onInitialize() {
		Content.init();
		Platform.register();

		Config.load();

		PeripheralLookup.get().registerForBlockEntities((b, side) -> {
			if (b instanceof AbstractPeripheralBlockEntity be)
				return be.getCCPeripheral();
			return null;
		}, Content.gpuBE.get(), Content.redstonePortBE.get(), Content.wdtBE.get(), Content.keyboardBE.get());
		Network.initCommon();
		FontManager.init();
	}

}
