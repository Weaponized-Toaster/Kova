package kovagame;

import com.tom.peripherals.Content;
import dan200.computercraft.shared.ModRegistry;
import dan200.computercraft.shared.util.NonNegativeId;
import kova.keyboard.KovaKeyboard;
import kova.keyboard.client.Capture;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.client.Screenshot;
import net.minecraft.client.input.CharacterEvent;
import net.minecraft.client.input.KeyEvent;
import net.minecraft.client.input.MouseButtonEvent;
import net.minecraft.client.input.MouseButtonInfo;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.world.Container;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.Vec3;

/** Plays Kova on a 5x4 GPU wall and then on the advanced monitor, in a copy of the dev world. */
public final class AutoTest implements ClientModInitializer {
    static final BlockPos COMPUTER = new BlockPos(-90, 103, 15), GPU = COMPUTER.above(), WALL = GPU.west();
    static final BlockPos KEYBOARD = COMPUTER.west(), DRIVE = COMPUTER.north();
    static final int W = 26, ENTER = 40, ESC = 41, SPACE = 44, F5 = 62, DOWN = 81, D = 7, S = 22;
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

    static void check(String what, boolean ok) { System.out.println("KOVATEST " + (ok ? "ok " : "FAIL ") + what); }
    void tap(int key) { for (int action = 1; action >= 0; action--) mc.keyboardHandler.keyPress(mc.getWindow().handle(), action, new KeyEvent(key, 0, 0)); }
    void hold(int key, int action) { mc.keyboardHandler.keyPress(mc.getWindow().handle(), action, new KeyEvent(key, 0, 0)); }
    void use(BlockPos pos, Direction side, Vec3 at) { mc.gameMode.useItemOn(mc.player, InteractionHand.MAIN_HAND, new BlockHitResult(at, side, pos, false)); }
    void shot(String name) { Screenshot.grab(mc.gameDirectory, name + ".png", mc.gameRenderer.mainRenderTarget(), 1, c -> { }); }
    void server(java.util.function.Consumer<net.minecraft.server.level.ServerPlayer> action) {
        var server = mc.getSingleplayerServer();
        server.execute(() -> {
            try { action.accept(server.getPlayerList().getPlayers().getFirst()); }
            catch (Throwable t) { t.printStackTrace(); check("no server exception: " + t, false); }
        });
    }
    void wall(boolean there) {
        server(p -> {
            for (int x = 0; x < 5; x++) for (int y = 0; y < 4; y++) {
                p.level().setBlockAndUpdate(WALL.offset(0, y, x), !there ? Blocks.AIR.defaultBlockState()
                    : Content.monitor.get().defaultBlockState().setValue(BlockStateProperties.FACING, Direction.WEST));
            }
            p.level().setBlockAndUpdate(GPU, there ? Content.gpu.get().defaultBlockState() : Blocks.AIR.defaultBlockState());
        });
    }
    /** Whatever the player has built beside the computer goes, in this copy, and a 4x3 advanced monitor takes its place. */
    static void clearAndBuildMonitor(net.minecraft.server.level.ServerPlayer p) {
        for (var pos : BlockPos.betweenClosed(COMPUTER.offset(-1, 0, 1), COMPUTER.offset(0, 5, 9))) {
            p.level().setBlockAndUpdate(pos, Blocks.AIR.defaultBlockState());
        }
        var monitor = ModRegistry.Blocks.MONITOR_ADVANCED.get();
        var state = monitor.defaultBlockState().setValue(BlockStateProperties.HORIZONTAL_FACING, Direction.WEST);
        for (int y = 0; y < 3; y++) for (int z = 1; z <= 4; z++) {
            var pos = COMPUTER.offset(0, y, z);
            p.level().setBlockAndUpdate(pos, state);
            monitor.setPlacedBy(p.level(), pos, state, p, ItemStack.EMPTY); // joins it to its neighbours
        }
    }
    void disk(int id) {
        server(p -> {
            var stack = ItemStack.EMPTY;
            if (id > 0) {
                stack = new ItemStack(ModRegistry.Items.DISK.get());
                stack.set(ModRegistry.DataComponents.DISK_ID.get(), new NonNegativeId.Disk(id));
            }
            ((Container) p.level().getBlockEntity(DRIVE)).setItem(0, stack);
        });
    }

    void type(String text) { for (char c : text.toCharArray()) mc.keyboardHandler.charTyped(mc.getWindow().handle(), new CharacterEvent(c)); }

    /** 1 presses, 2 drags to and 3 lets go of the left button at a character on the computer's screen. */
    void mouse(int what, int column, int row) {
        for (var child : mc.gui.screen().children()) {
            if (!child.getClass().getSimpleName().equals("TerminalWidget")) continue;
            var w = (net.minecraft.client.gui.components.AbstractWidget) child;
            var at = new MouseButtonEvent(w.getX() + 2 + (column - 0.5) * (w.getWidth() - 4) / 51, w.getY() + 2 + (row - 0.5) * (w.getHeight() - 4) / 19, new MouseButtonInfo(1, 0));
            if (what == 1) mc.gui.screen().mouseClicked(at, false);
            else if (what == 2) mc.gui.screen().mouseDragged(at, 1, 1);
            else mc.gui.screen().mouseReleased(at);
            return;
        }
        check("the terminal is there", false);
    }

    /** Makes a game with Kova Dev, on the computer's own screen. */
    void stepDev() {
        switch (tick) {
            case 20 -> {
                server(p -> {
                    p.setGameMode(net.minecraft.world.level.GameType.CREATIVE);
                    p.getAbilities().flying = true;
                    p.onUpdateAbilities();
                    clearAndBuildMonitor(p);
                    p.level().setBlockAndUpdate(KEYBOARD, KovaKeyboard.block.defaultBlockState()
                        .setValue(BlockStateProperties.HORIZONTAL_FACING, Direction.WEST));
                    p.teleportTo(p.level(), -94.8, 104.2, 17.5, java.util.Set.of(), -90, 0, true);
                });
                wall(false);
                disk(0);
            }
            case 120 -> use(COMPUTER, Direction.UP, Vec3.atCenterOf(COMPUTER));
            case 135 -> { check("the computer opens", mc.gui.screen() != null); shot("dev1_home"); tap(ENTER); }
            case 140 -> { tap(DOWN); tap(DOWN); tap(ENTER); }
            case 145 -> { type("Real Game"); tap(ENTER); }
            case 150 -> { type("Tester"); tap(ENTER); }
            case 160 -> { tap(ENTER); type("-- typed in game"); }
            case 185 -> { shot("dev2_editor"); tap(F5); }
            case 188 -> hold(D, 1);
            case 205 -> { shot("dev3_playing"); hold(D, 0); tap(ESC); check("Esc closes it", mc.gui.screen() == null); }
            case 215 -> { shot("dev4_monitor"); use(KEYBOARD, Direction.UP, Vec3.atCenterOf(KEYBOARD)); }
            case 225 -> hold(S, 1);
            case 240 -> { hold(S, 0); shot("dev5_keyboard"); tap(ESC); }
            case 250 -> use(COMPUTER, Direction.UP, Vec3.atCenterOf(COMPUTER));
            case 265 -> tap(F5);
            case 275 -> {
                try {
                    var file = mc.gameDirectory.toPath().resolve("extra.lua");
                    java.nio.file.Files.writeString(file, "return 5");
                    mc.gui.screen().onFilesDrop(java.util.List.of(file));
                } catch (java.io.IOException e) { throw new RuntimeException(e); }
            }
            case 290 -> { // a whole game, dropped on the list of files
                shot("dev6_dropped");
                try {
                    var file = mc.gameDirectory.toPath().resolve("Friend.kova");
                    var b64 = java.util.Base64.getEncoder();
                    java.nio.file.Files.writeString(file, "{\"title\":\"Friend\",\"files\":{\"kova.cart\":\"" + b64.encodeToString("{ id = \"a.b\", title = \"Friend\", author = \"F\", main = \"main.lua\" }".getBytes())
                        + "\",\"main.lua\":\"" + b64.encodeToString("-- from a friend".getBytes()) + "\"}}");
                    mc.gui.screen().onFilesDrop(java.util.List.of(file));
                } catch (java.io.IOException e) { throw new RuntimeException(e); }
            }
            case 315 -> { shot("dev7_friend"); mouse(1, 3, 1); mouse(3, 3, 1); }
            // KovaLink: drag a wire from Make a thing to nothing, and choose a node for it
            case 320 -> tap(ENTER);
            case 325 -> { tap(DOWN); tap(DOWN); tap(DOWN); tap(ENTER); }
            case 330 -> { type("Linked"); tap(ENTER); }
            case 345 -> { shot("dev8_link"); mouse(1, 40, 3); }
            case 347 -> mouse(2, 42, 4);
            case 349 -> mouse(2, 44, 5);
            case 352 -> { shot("dev9_wire"); mouse(3, 44, 5); }
            case 357 -> type("play a so");
            case 360 -> { shot("dev10_menu"); tap(ENTER); }
            case 380 -> { shot("dev11_joined"); tap(F5); }
            case 385 -> hold(D, 1);
            case 400 -> { hold(D, 0); shot("dev12_playing"); tap(ESC); }
            case 408 -> { shot("dev13_monitor"); System.out.println("KOVATEST done"); mc.stop(); }
            default -> { }
        }
    }

    void step() {
        if ("dev".equals(System.getenv("KOVA_TEST"))) { stepDev(); return; }
        switch (tick) {
            case 20 -> {
                server(p -> {
                    p.setGameMode(net.minecraft.world.level.GameType.CREATIVE);
                    p.getAbilities().flying = true;
                    p.onUpdateAbilities();
                    clearAndBuildMonitor(p);
                    p.level().setBlockAndUpdate(KEYBOARD, KovaKeyboard.block.defaultBlockState()
                        .setValue(BlockStateProperties.HORIZONTAL_FACING, Direction.WEST));
                    p.teleportTo(p.level(), -94.8, 104.2, 17.5, java.util.Set.of(), -90, 0, true);
                });
                wall(true);
                disk(0);
            }
            case 60 -> disk(90);
            case 140 -> {
                shot("1_cartridge");
                // The PLAY button is at GPU pixel 94,221: second block across, bottom row.
                use(WALL.south(1), Direction.WEST, Vec3.atLowerCornerOf(WALL.south(1)).add(0, 1 - 29.5 / 64, 30.5 / 64));
            }
            case 190 -> shot("2_demo");
            case 217 -> shot("3_demo");
            case 300 -> disk(0);
            case 310 -> disk(92);
            case 345 -> use(KEYBOARD, Direction.UP, Vec3.atCenterOf(KEYBOARD));
            case 350 -> tap(SPACE);
            case 380 -> tap(SPACE);
            case 405 -> shot("3a_tunnel");
            case 440 -> shot("3b_tunnel");
            case 445 -> tap(ESC);
            case 455 -> disk(0);
            case 470 -> disk(93); // KovaLink's 3D
            case 490 -> use(KEYBOARD, Direction.UP, Vec3.atCenterOf(KEYBOARD));
            case 515 -> tap(SPACE);
            case 560 -> shot("3c_cubes");
            case 590 -> { shot("3d_cubes"); tap(ESC); }
            case 600 -> disk(0);
            case 615 -> disk(91);
            case 635 -> use(KEYBOARD, Direction.UP, Vec3.atCenterOf(KEYBOARD));
            case 627 -> shot("4a_inserting");
            case 660 -> { check("keyboard opens", Capture.active()); tap(SPACE); }
            case 690 -> { shot("4_snake_title"); tap(SPACE); }
            case 715 -> { shot("5_snake"); tap(ENTER); }
            case 730 -> wall(false);
            case 770 -> { shot("6_monitor_paused"); tap(SPACE); }
            case 776 -> shot("7_monitor_play");
            case 790 -> { tap(ESC); System.out.println("KOVATEST done"); mc.stop(); }
            default -> { }
        }
    }
}
