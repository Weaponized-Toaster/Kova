package tomtest;

import com.tom.peripherals.Content;
import com.tom.peripherals.client.KeyboardScreen;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.client.Screenshot;
import net.minecraft.client.input.CharacterEvent;
import net.minecraft.client.input.KeyEvent;
import net.minecraft.client.input.MouseButtonInfo;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.Identifier;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.RedstoneLampBlock;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.Vec3;

/** Uses the ported blocks in a copy of the dev world, then quits. Results go to stdout as TOMTEST lines. */
public final class AutoTest implements ClientModInitializer {
    // The computer faces west, towards the player. The GPU sits on it, with 3x2 monitors in front.
    static final BlockPos COMPUTER = new BlockPos(-90, 103, 15), GPU = COMPUTER.above(), MONITOR = GPU.west(), KEYBOARD = COMPUTER.west();
    static final BlockPos PORT = COMPUTER.east(), WDT = COMPUTER.below();
    static final int W = 26, ESC = 41;
    final Minecraft mc = Minecraft.getInstance();
    int tick = -1;

    @Override
    public void onInitializeClient() {
        ClientTickEvents.END_CLIENT_TICK.register(m -> {
            if (m.player == null || m.level == null) return;
            tick++;
            try { step(); } catch (Throwable t) { t.printStackTrace(); check("no exception: " + t, false); m.stop(); }
        });
    }

    static void check(String what, boolean ok) { System.out.println("TOMTEST " + (ok ? "ok " : "FAIL ") + what); }
    void key(int key, int action) { mc.keyboardHandler.keyPress(mc.getWindow().handle(), action, new KeyEvent(key, 0, 0)); }
    void button(int button, int action) { mc.mouseHandler.onButton(mc.getWindow().handle(), new MouseButtonInfo(button, 0), action); }
    void use(BlockPos pos, Direction side, Vec3 at) {
        mc.gameMode.useItemOn(mc.player, InteractionHand.MAIN_HAND, new BlockHitResult(at, side, pos, false));
    }
    void shot(String name) { Screenshot.grab(mc.gameDirectory, name + ".png", mc.gameRenderer.mainRenderTarget(), 1, c -> { }); }
    void server(java.util.function.Consumer<net.minecraft.server.level.ServerPlayer> action) {
        var server = mc.getSingleplayerServer();
        server.execute(() -> {
            try { action.accept(server.getPlayerList().getPlayers().getFirst()); }
            catch (Throwable t) { t.printStackTrace(); check("no server exception: " + t, false); }
        });
    }

    void step() {
        switch (tick) {
            case 20 -> server(p -> {
                var level = p.level();
                p.setGameMode(net.minecraft.world.level.GameType.CREATIVE);
                p.getAbilities().flying = true;
                p.onUpdateAbilities();
                var facing = BlockStateProperties.FACING;
                // Screens built in the world would be in the way. This is only a copy of it.
                for (var pos : BlockPos.betweenClosed(COMPUTER.offset(-10, -2, -10), COMPUTER.offset(10, 10, 16))) {
                    var id = net.minecraft.core.registries.BuiltInRegistries.BLOCK.getKey(level.getBlockState(pos).getBlock());
                    if (id.getNamespace().equals("toms_peripherals")) level.setBlockAndUpdate(pos, Blocks.AIR.defaultBlockState());
                }
                for (int x = 0; x < 3; x++) for (int y = 0; y < 2; y++) {
                    level.setBlockAndUpdate(MONITOR.offset(0, y, x), Content.monitor.get().defaultBlockState().setValue(facing, Direction.WEST));
                }
                level.setBlockAndUpdate(GPU, Content.gpu.get().defaultBlockState());
                level.setBlockAndUpdate(KEYBOARD, Content.keyboard.get().defaultBlockState()
                    .setValue(BlockStateProperties.HORIZONTAL_FACING, Direction.WEST).setValue(BlockStateProperties.WATERLOGGED, false));
                level.setBlockAndUpdate(WDT, Content.wdt.get().defaultBlockState().setValue(facing, Direction.UP));
                level.setBlockAndUpdate(PORT.below(), Blocks.REDSTONE_BLOCK.defaultBlockState());
                level.setBlockAndUpdate(PORT.above(), Blocks.REDSTONE_LAMP.defaultBlockState());
                level.setBlockAndUpdate(PORT, Content.redstonePort.get().defaultBlockState());
                p.teleportTo(level, -93.2, 103.6, 17.0, java.util.Set.of(), -90, -10, true);

                var recipes = level.getServer().getRecipeManager();
                int loaded = 0;
                for (String name : "gpu gpu_chip gpu_chip_raw keyboard keyboard_dongle laser_pointer monitor portable_keyboard redstone_port redstone_relay wdt".split(" ")) {
                    var id = ResourceKey.create(Registries.RECIPE, Identifier.fromNamespaceAndPath("toms_peripherals", name));
                    if (recipes.byKey(id).isPresent()) loaded++; else check("recipe " + name, false);
                }
                check("all 11 recipes load", loaded == 11);
                for (var block : java.util.List.of(Content.gpu, Content.monitor, Content.wdt, Content.redstonePort, Content.keyboard, Content.keyboard_dongle)) {
                    var drops = net.minecraft.world.level.block.Block.getDrops(block.get().defaultBlockState(), level, COMPUTER, null);
                    check(block.getId() + " drops itself", drops.size() == 1 && drops.getFirst().is(block.get().asItem()));
                }
            });
            case 200 -> { shot("1_monitors"); }
            case 205 -> server(p -> check("redstone port lights a lamp", p.level().getBlockState(PORT.above()).getValue(RedstoneLampBlock.LIT)));
            case 210 -> use(MONITOR.above(), Direction.WEST, Vec3.atLowerCornerOf(MONITOR.above()).add(0, 0.75, 0.25));
            case 220 -> use(KEYBOARD, Direction.UP, Vec3.atCenterOf(KEYBOARD));
            case 230 -> {
                check("right-click opens the keyboard", mc.gui.screen() instanceof KeyboardScreen);
                float yaw = mc.player.getYRot();
                for (int i = 1; i <= 5; i++) mc.mouseHandler.onMove(mc.getWindow().handle(), 200 + i * 4, 200, 4, 0);
                key(W, 1);
                mc.keyboardHandler.charTyped(mc.getWindow().handle(), new CharacterEvent('w'));
                System.out.println("TOMTEST note mouse grabbed " + mc.mouseHandler.isMouseGrabbed() + ", yaw before " + yaw);
            }
            case 233 -> key(W, -1);
            case 236 -> key(W, 0);
            case 240 -> { System.out.println("TOMTEST note yaw after " + mc.player.getYRot()); button(1, 1); }
            case 243 -> button(1, 0);
            case 246 -> { button(3, 1); mc.mouseHandler.onScroll(mc.getWindow().handle(), 0, 1); }
            case 249 -> button(3, 0);
            case 252 -> { shot("2_keyboard_open"); key(W, 1); }
            case 256 -> key(ESC, 1);
            case 257 -> key(ESC, 0);
            case 262 -> { check("Esc closes the keyboard", mc.gui.screen() == null); use(KEYBOARD, Direction.UP, Vec3.atCenterOf(KEYBOARD)); }
            case 270 -> key(W, 1);
            case 274 -> server(p -> p.teleportTo(p.level(), -93.2, 103.6, 60, java.util.Set.of(), -90, -10, true));
            case 290 -> { check("walking away closes the keyboard", mc.gui.screen() == null); key(W, 0); }
            case 292 -> server(p -> {
                var level = p.level();
                // Every ported item in the hotbar, and a dongle for the portable keyboard.
                level.setBlockAndUpdate(COMPUTER.offset(-3, 0, 3), Content.keyboard_dongle.get().defaultBlockState()
                    .setValue(BlockStateProperties.FACING, Direction.DOWN).setValue(BlockStateProperties.WATERLOGGED, false));
                var portable = new ItemStack(Content.portableKeyboard.get());
                portable.set(Content.boundPosComponent.get(), COMPUTER.offset(-3, 0, 3));
                var items = java.util.List.of(portable, new ItemStack(Content.gpu.get()), new ItemStack(Content.monitor.get()), new ItemStack(Content.wdt.get()),
                    new ItemStack(Content.redstonePort.get()), new ItemStack(Content.keyboard.get()), new ItemStack(Content.keyboard_dongle.get()),
                    new ItemStack(Content.gpuChip.get()), new ItemStack(Content.laserPointer.get()));
                for (int i = 0; i < 9; i++) p.getInventory().setItem(i, items.get(i));
                p.teleportTo(level, -92.6, 103.4, 15.5, java.util.Set.of(), -90, 25, true);
            });
            case 305 -> { mc.player.getInventory().setSelectedSlot(0); shot("3_blocks_and_items"); }
            case 310 -> mc.gameMode.useItem(mc.player, InteractionHand.MAIN_HAND);
            case 318 -> { check("portable keyboard opens", mc.gui.screen() instanceof KeyboardScreen); shot("4_portable"); key(ESC, 1); }
            case 319 -> key(ESC, 0);
            case 325 -> {
                check("portable keyboard switches off", !mc.player.getInventory().getItem(0).has(Content.inUseComponent.get()));
                mc.player.getInventory().setSelectedSlot(8);
                mc.player.setYRot(-90); mc.player.setXRot(-25);
            }
            case 330 -> mc.gameMode.useItem(mc.player, InteractionHand.MAIN_HAND);
            case 335 -> server(p -> {
                for (int x = 0; x < 3; x++) for (int y = 0; y < 2; y++) p.level().destroyBlock(MONITOR.offset(0, y, x), false);
            });
            case 350 -> { shot("5_monitors_gone"); System.out.println("TOMTEST done"); mc.stop(); }
            default -> { }
        }
    }
}
