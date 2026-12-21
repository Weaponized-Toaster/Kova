package kova.keyboard;

import net.minecraft.core.BlockPos;
import net.minecraft.network.RegistryFriendlyByteBuf;
import net.minecraft.network.codec.StreamCodec;
import net.minecraft.network.protocol.common.custom.CustomPacketPayload;
import net.minecraft.resources.Identifier;

/** Client to server: something happened on the keyboard. {@code code} is a CC:T key code or a character. */
public record KeyPayload(BlockPos pos, int action, int code) implements CustomPacketPayload {
    // The first three are the game's own numbers for key events. REPEAT is -1 since 26.3.
    public static final int UP = 0, DOWN = 1, REPEAT = -1, CHAR = 3, CLOSE = 4;

    public static final Type<KeyPayload> TYPE = new Type<>(Identifier.fromNamespaceAndPath("kova", "keyboard_key"));
    public static final StreamCodec<RegistryFriendlyByteBuf, KeyPayload> CODEC = CustomPacketPayload.codec((p, buf) -> {
        buf.writeBlockPos(p.pos);
        buf.writeByte(p.action);
        buf.writeVarInt(p.code);
    }, buf -> new KeyPayload(buf.readBlockPos(), buf.readByte(), buf.readVarInt()));

    @Override
    public Type<KeyPayload> type() { return TYPE; }
}
