package kova.keyboard.client;

import com.mojang.blaze3d.platform.InputConstants;
import dan200.computercraft.client.gui.SDLInput;
import kova.keyboard.KeyPayload;
import kova.keyboard.KeyboardBlockEntity;
import kova.keyboard.KovaKeyboard;
import kova.keyboard.OpenPayload;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayNetworking;
import net.fabricmc.fabric.api.client.rendering.v1.hud.HudElementRegistry;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.Minecraft;
import net.minecraft.client.input.KeyEvent;
import net.minecraft.core.BlockPos;
import net.minecraft.network.chat.Component;

/** Sends the player's keys to a keyboard block instead of the game. The mixins ask this class what to block. */
public final class Capture implements ClientModInitializer {
    // CC:T key codes.
    private static final int F1 = 290, F12 = 301, LEFT_ALT = 342, RIGHT_ALT = 346;
    private static final Object TEXT_INPUT = new Object();

    private static BlockPos pos;
    private static boolean looking;

    @Override
    public void onInitializeClient() {
        ClientPlayNetworking.registerGlobalReceiver(OpenPayload.TYPE, (payload, context) -> start(payload.pos()));
        ClientTickEvents.END_CLIENT_TICK.register(Capture::tick);
        HudElementRegistry.addLast(KovaKeyboard.ID, (graphics, delta) -> {
            if (!active()) return;
            graphics.textWithBackdrop(Minecraft.getInstance().font, Component.translatable("kova.keyboard.hint"), 6, 6,
                Minecraft.getInstance().font.width(Component.translatable("kova.keyboard.hint")), 0xFFFFFFFF);
        });
    }

    public static boolean active() {
        return pos != null && Minecraft.getInstance().gui.screen() == null;
    }

    /** The view stays still unless Alt is held. */
    public static boolean blocksLooking() { return active() && !looking; }

    private static void start(BlockPos keyboard) {
        pos = keyboard;
        looking = false;
        KeyMapping.releaseAll(); // Otherwise a held W would keep walking.
        Minecraft.getInstance().textInputManager().startTextInput(TEXT_INPUT);
    }

    private static void stop() {
        if (Minecraft.getInstance().getConnection() != null) send(KeyPayload.CLOSE, 0);
        pos = null;
        Minecraft.getInstance().textInputManager().stopTextInput(TEXT_INPUT);
    }

    private static void send(int action, int code) {
        ClientPlayNetworking.send(new KeyPayload(pos, action, code));
    }

    private static void tick(Minecraft minecraft) {
        if (pos == null) return;
        var player = minecraft.player;
        if (player == null || !player.isAlive() || minecraft.gui.screen() != null || !minecraft.isWindowActive()
            || !player.isWithinBlockInteractionRange(pos, KovaKeyboard.LEASH)
            || !(player.level().getBlockEntity(pos) instanceof KeyboardBlockEntity)) {
            stop();
        }
    }

    /** Returns true if the game should not see this key. */
    public static boolean key(int action, KeyEvent event) {
        if (!active()) return false;
        // CC:T has no code for Esc, so check the raw key.
        if (event.key() == InputConstants.KEY_ESCAPE) {
            if (action == KeyPayload.DOWN) stop();
            return true;
        }
        int key = SDLInput.getKey(event);
        if (key >= F1 && key <= F12) return false; // Screenshots, fullscreen and so on still work.
        if (key == LEFT_ALT || key == RIGHT_ALT) {
            looking = action != KeyPayload.UP;
        } else if (key > 0) {
            send(action, key);
        }
        return true;
    }

    public static boolean character(int codepoint) {
        if (!active()) return false;
        send(KeyPayload.CHAR, codepoint);
        return true;
    }
}
