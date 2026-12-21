package kova.keyboard;

import net.minecraft.core.BlockPos;
import net.minecraft.network.RegistryFriendlyByteBuf;
import net.minecraft.network.codec.StreamCodec;
import net.minecraft.network.protocol.common.custom.CustomPacketPayload;
import net.minecraft.resources.Identifier;

/** Server to client: you now have this keyboard. */
public record OpenPayload(BlockPos pos) implements CustomPacketPayload {
    public static final Type<OpenPayload> TYPE = new Type<>(Identifier.fromNamespaceAndPath("kova", "keyboard_open"));
    public static final StreamCodec<RegistryFriendlyByteBuf, OpenPayload> CODEC =
        CustomPacketPayload.codec((p, buf) -> buf.writeBlockPos(p.pos), buf -> new OpenPayload(buf.readBlockPos()));

    @Override
    public Type<OpenPayload> type() { return TYPE; }
}
