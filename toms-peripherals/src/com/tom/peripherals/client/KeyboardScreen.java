package com.tom.peripherals.client;

import com.mojang.blaze3d.platform.InputConstants;
import net.minecraft.client.input.KeyEvent;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

import net.minecraft.client.KeyMapping;
import net.minecraft.client.gui.Font;
import net.minecraft.client.gui.GuiGraphicsExtractor;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.client.gui.screens.inventory.MenuAccess;
import net.minecraft.network.chat.Component;
import net.minecraft.util.FormattedCharSequence;
import net.minecraft.world.entity.player.Inventory;

import com.tom.peripherals.menu.KeyboardMenu;

public class KeyboardScreen extends Screen implements MenuAccess<KeyboardMenu> {
	private final KeyboardMenu menu;
	private KeyboardWidget keyHandler;

	public KeyboardScreen(KeyboardMenu menu, Inventory inv, Component p_96550_) {
		super(p_96550_);
		this.menu = menu;
	}

	@Override
	public KeyboardMenu getMenu() {
		return menu;
	}

	@Override
	protected void init() {
		this.minecraft.mouseHandler.grabMouse();
		this.minecraft.gui.screen = this;
		KeyMapping.releaseAll();
		super.init();
		this.keyHandler = this.addRenderableWidget(new KeyboardWidget());
		this.setFocused(this.keyHandler);
	}

	@Override
	public final void tick() {
		super.tick();
		this.keyHandler.update();
	}

	@Override
	public boolean mouseScrolled(double d, double e, double f, double g) {
		return super.mouseScrolled(d, e, f, g);
	}

	@Override
	public void onClose() {
		this.keyHandler.release();
		this.minecraft.player.closeContainer();
		super.onClose();
	}

	@Override
	public boolean isPauseScreen() {
		return false;
	}

	@Override
	public final boolean keyPressed(KeyEvent event) {
		return event.key() == InputConstants.KEY_TAB && this.getFocused() != null && this.getFocused() == this.keyHandler
				? this.getFocused().keyPressed(event)
						: super.keyPressed(event);
	}

	@Override
	public void extractRenderState(GuiGraphicsExtractor transform, int mouseX, int mouseY, float partialTicks) {
		super.extractRenderState(transform, mouseX, mouseY, partialTicks);
		Font font = this.minecraft.font;
		List<FormattedCharSequence> lines = new ArrayList<>();
		int w = (int) (this.width * 0.8D);
		lines.addAll(font.split(Component.translatable("label.toms_peripherals.keyboard.open"), w));
		lines.addAll(font.split(keyHandler.getInfo(), w));
		int y = 10;

		for (Iterator<FormattedCharSequence> var8 = lines.iterator(); var8.hasNext(); y += 9) {
			FormattedCharSequence line = var8.next();
			transform.text(font, line, this.width / 2 - this.minecraft.font.width(line) / 2, y, 0xFFFFFFFF, true);
		}
	}

	@Override
	public void extractBackground(GuiGraphicsExtractor p_283688_, int p_296369_, int p_296477_, float p_294317_) {
	}
}
