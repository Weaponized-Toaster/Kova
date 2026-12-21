package kova.keyboard;

import dan200.computercraft.api.peripheral.PeripheralLookup;
import dan200.computercraft.shared.ModRegistry;
import net.fabricmc.api.ModInitializer;
import net.fabricmc.fabric.api.creativetab.v1.CreativeModeTabEvents;
import net.fabricmc.fabric.api.event.player.UseBlockCallback;
import net.fabricmc.fabric.api.networking.v1.PayloadTypeRegistry;
import net.fabricmc.fabric.api.networking.v1.ServerPlayNetworking;
import net.fabricmc.fabric.api.object.builder.v1.block.entity.FabricBlockEntityTypeBuilder;
import net.minecraft.core.Direction;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.Identifier;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.BlockItem;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.context.UseOnContext;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.SoundType;
import net.minecraft.world.level.block.entity.BlockEntityType;
import net.minecraft.world.level.block.state.BlockBehaviour;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.Vec3;

public final class KovaKeyboard implements ModInitializer {
    public static final Identifier ID = Identifier.fromNamespaceAndPath("kova", "keyboard");
    /** Extra blocks of reach beyond normal interaction range before the keyboard lets go. */
    public static final double LEASH = 4;

    public static KeyboardBlock block;
    public static BlockEntityType<KeyboardBlockEntity> blockEntity;

    @Override
    public void onInitialize() {
        block = Registry.register(BuiltInRegistries.BLOCK, ID, new KeyboardBlock(BlockBehaviour.Properties.of()
            .setId(ResourceKey.create(Registries.BLOCK, ID)).strength(1).sound(SoundType.STONE).noOcclusion()));
        var item = Registry.register(BuiltInRegistries.ITEM, ID, new BlockItem(block, new Item.Properties()
            .setId(ResourceKey.create(Registries.ITEM, ID)).useBlockDescriptionPrefix()));
        blockEntity = Registry.register(BuiltInRegistries.BLOCK_ENTITY_TYPE, ID,
            FabricBlockEntityTypeBuilder.create(KeyboardBlockEntity::new, block).build());
        PeripheralLookup.get().registerForBlockEntity((keyboard, side) -> keyboard.peripheral, blockEntity);

        UseBlockCallback.EVENT.register(KovaKeyboard::attachModem);

        var tab = ResourceKey.create(Registries.CREATIVE_MODE_TAB, Identifier.fromNamespaceAndPath("computercraft", "tab"));
        CreativeModeTabEvents.modifyOutputEvent(tab).register(output -> output.accept(item));

        PayloadTypeRegistry.clientboundPlay().register(OpenPayload.TYPE, OpenPayload.CODEC);
        PayloadTypeRegistry.serverboundPlay().register(KeyPayload.TYPE, KeyPayload.CODEC);
        ServerPlayNetworking.registerGlobalReceiver(KeyPayload.TYPE, (payload, context) -> {
            var player = context.player();
            if (player.isWithinBlockInteractionRange(payload.pos(), LEASH)
                && player.level().getBlockEntity(payload.pos()) instanceof KeyboardBlockEntity keyboard) {
                keyboard.receive(player, payload);
            }
        });
    }

    /** Sneak and use a wired modem anywhere on a keyboard to put it underneath, where there is a face to reach. */
    private static InteractionResult attachModem(Player player, Level level, InteractionHand hand, BlockHitResult hit) {
        var stack = player.getItemInHand(hand);
        if (player.isSpectator() || !player.isSecondaryUseActive() || !stack.is(ModRegistry.Items.WIRED_MODEM.get())
            || !level.getBlockState(hit.getBlockPos()).is(block)) return InteractionResult.PASS;
        int count = stack.getCount();
        var below = new BlockHitResult(Vec3.atBottomCenterOf(hit.getBlockPos()), Direction.DOWN, hit.getBlockPos(), false);
        var result = stack.useOn(new UseOnContext(player, hand, below));
        if (player.hasInfiniteMaterials()) stack.setCount(count);
        return result.consumesAction() ? result : InteractionResult.PASS;
    }
}
