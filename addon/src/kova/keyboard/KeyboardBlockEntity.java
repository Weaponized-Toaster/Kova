package kova.keyboard;

import net.fabricmc.fabric.api.networking.v1.ServerPlayNetworking;
import net.minecraft.core.BlockPos;
import net.minecraft.network.chat.Component;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.world.level.block.entity.BlockEntity;
import net.minecraft.world.level.block.state.BlockState;

import java.util.HashSet;
import java.util.Set;

/** Tracks who is typing and which keys are down, so keys never get stuck. */
public final class KeyboardBlockEntity extends BlockEntity {
    private static final int LAST_KEY = 348; // Highest code in CC:T's keys API.

    final KeyboardPeripheral peripheral = new KeyboardPeripheral(this);
    private final Set<Integer> held = new HashSet<>();
    private volatile ServerPlayer user;

    public KeyboardBlockEntity(BlockPos pos, BlockState state) {
        super(KovaKeyboard.blockEntity, pos, state);
    }

    boolean inUse() { return user != null; }

    void open(ServerPlayer player) {
        if (user != null && user != player) {
            player.sendOverlayMessage(Component.translatable("kova.keyboard.in_use"));
            return;
        }
        user = player;
        ServerPlayNetworking.send(player, new OpenPayload(getBlockPos()));
    }

    void receive(ServerPlayer player, KeyPayload payload) {
        if (player != user) return;
        int code = payload.code();
        switch (payload.action()) {
            case KeyPayload.DOWN, KeyPayload.REPEAT -> {
                if (code <= 0 || code > LAST_KEY) return;
                boolean repeat = !held.add(code);
                peripheral.queue("keyboard_key", code, repeat);
            }
            case KeyPayload.UP -> {
                if (held.remove(code)) peripheral.queue("keyboard_key_up", code);
            }
            case KeyPayload.CHAR -> {
                // The characters ComputerCraft can display.
                if (code >= 32 && code <= 126 || code >= 160 && code <= 255) {
                    peripheral.queue("keyboard_char", String.valueOf((char) code));
                }
            }
            case KeyPayload.CLOSE -> release();
            default -> { }
        }
    }

    void tick() {
        var player = user;
        if (player != null && (player.isRemoved() || !player.isAlive() || player.hasDisconnected() || player.level() != level
            || !player.isWithinBlockInteractionRange(getBlockPos(), KovaKeyboard.LEASH))) {
            release();
        }
    }

    private void release() {
        user = null;
        for (int key : held) peripheral.queue("keyboard_key_up", key);
        held.clear();
    }

    @Override
    public void setRemoved() {
        super.setRemoved();
        release();
    }
}
