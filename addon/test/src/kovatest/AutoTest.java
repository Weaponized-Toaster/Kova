package kovatest;

import kova.keyboard.KovaKeyboard;
import kova.keyboard.client.Capture;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.client.Screenshot;
import net.minecraft.client.input.CharacterEvent;
import net.minecraft.client.input.KeyEvent;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.level.block.HorizontalDirectionalBlock;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.Vec3;

/** Plays through the keyboard in a copy of the dev world, then quits. Results go to stdout as KOVATEST lines. */
public final class AutoTest implements ClientModInitializer {
    static final BlockPos COMPUTER = new BlockPos(-90, 103, 15), KEYBOARD = COMPUTER.above(),
        FLOATING = COMPUTER.offset(-1, 1, 0);
    static final int W = 26, SPACE = 44, ESC = 41, ALT = 226;
    final Minecraft mc = Minecraft.getInstance();
    int tick = -1;
    float yaw;
    Vec3 at;

    @Override
    public void onInitializeClient() {
        ClientTickEvents.END_CLIENT_TICK.register(m -> {
            if (m.player == null || m.level == null) return;
            tick++;
            try { step(); } catch (Throwable t) { t.printStackTrace(); check("no exception: " + t, false); m.stop(); }
        });
    }

    void check(String what, boolean ok) { System.out.println("KOVATEST " + (ok ? "ok " : "FAIL ") + what); }
    void key(int key, int action) { mc.keyboardHandler.keyPress(mc.getWindow().handle(), action, new KeyEvent(key, 0, 0)); }
    void tap(int key) { key(key, 1); key(key, 0); }
    void moveMouse() { for (int i = 1; i <= 5; i++) mc.mouseHandler.onMove(mc.getWindow().handle(), 200 + i * 40, 200, 40, 0); }
    void use() { use(KEYBOARD); }
    void use(BlockPos pos) { use(pos, 0.5); }
    void use(BlockPos pos, double height) {
        mc.gameMode.useItemOn(mc.player, InteractionHand.MAIN_HAND, new BlockHitResult(Vec3.atBottomCenterOf(pos).add(0, height, 0), Direction.UP, pos, false));
    }
    String under(net.minecraft.world.level.Level level) { return level.getBlockState(FLOATING.below()).toString(); }
    void shot(String name) {
        Screenshot.grab(mc.gameDirectory, name + ".png", mc.gameRenderer.mainRenderTarget(), 1, c -> { });
    }
    void server(java.util.function.Consumer<net.minecraft.server.level.ServerPlayer> action) {
        var server = mc.getSingleplayerServer();
        server.execute(() -> action.accept(server.getPlayerList().getPlayers().getFirst()));
    }

    void step() {
        switch (tick) {
            case 20 -> server(p -> {
                p.setGameMode(net.minecraft.world.level.GameType.CREATIVE);
                p.getAbilities().flying = true;
                p.onUpdateAbilities();
                p.level().setBlockAndUpdate(KEYBOARD, KovaKeyboard.block.defaultBlockState().setValue(HorizontalDirectionalBlock.FACING, Direction.WEST));
                p.teleportTo(p.level(), -93.2, 103.2, 17.0, java.util.Set.of(), -90, 0, true);
            });
            case 160 -> { shot("1_home"); use(); }
            case 170 -> { check("right-click captures", Capture.active()); yaw = mc.player.getYRot(); at = mc.player.position(); mc.mouseHandler.grabMouse(); moveMouse(); }
            case 175 -> { check("view is still", mc.player.getYRot() == yaw); key(W, 1); mc.keyboardHandler.charTyped(mc.getWindow().handle(), new CharacterEvent('w')); }
            case 180 -> key(W, -1);
            case 185 -> key(W, 0);
            case 190 -> { check("player did not walk", mc.player.position().distanceTo(at) < 0.05); tap(SPACE); }
            case 205 -> { shot("2_after_space"); key(ALT, 1); moveMouse(); }
            case 210 -> { check("Alt looks around", mc.player.getYRot() != yaw); key(ALT, 0); yaw = mc.player.getYRot(); moveMouse(); }
            case 215 -> { check("view still again", mc.player.getYRot() == yaw); key(W, 1); }
            case 220 -> tap(ESC);
            case 225 -> { check("Esc lets go", !Capture.active()); check("Esc opened no menu", mc.gui.screen() == null); use(); }
            case 226 -> server(p -> p.teleportTo(p.level(), -91.3, 103.6, 15.5, java.util.Set.of(), -90, 50, true));
            case 234 -> shot("3_block");
            case 235 -> { check("can capture again", Capture.active()); key(W, 1); }
            case 240 -> server(p -> p.level().destroyBlock(KEYBOARD, false));
            case 250 -> check("breaking the block lets go", !Capture.active());
            case 255 -> server(p -> {
                p.setGameMode(net.minecraft.world.level.GameType.SURVIVAL);
                p.level().setBlockAndUpdate(FLOATING.below(), dan200.computercraft.shared.ModRegistry.Blocks.CABLE.get().defaultBlockState()
                    .setValue(dan200.computercraft.shared.peripheral.modem.wired.CableBlock.CABLE, true));
                p.level().setBlockAndUpdate(FLOATING, KovaKeyboard.block.defaultBlockState().setValue(HorizontalDirectionalBlock.FACING, Direction.WEST));
                p.teleportTo(p.level(), -93.2, 103.2, 15.5, java.util.Set.of(), -90, 0, true);
                p.setItemInHand(InteractionHand.MAIN_HAND,
                    new net.minecraft.world.item.ItemStack(dan200.computercraft.shared.ModRegistry.Items.WIRED_MODEM.get(), 2));
            });
            case 275 -> use(FLOATING);
            case 285 -> {
                check("using a held modem without sneaking opens the keyboard", Capture.active() && under(mc.level).contains("modem=none"));
                tap(ESC);
                mc.options.keyShift.setDown(true);
            }
            case 295 -> use(FLOATING);
            case 305 -> {
                check("sneaking puts the modem underneath: " + under(mc.level), under(mc.level).contains("modem=up"));
                check("sneaking does not open the keyboard", !Capture.active());
                check("one modem used", mc.player.getMainHandItem().getCount() == 1);
                mc.options.keyShift.setDown(false);
                server(p -> check("the server agrees", under(p.level()).contains("modem=up")));
            }
            case 315 -> { shot("4_modem"); use(FLOATING.below(), 0.95); } // the modem, not the cable
            case 325 -> check("the modem connects the keyboard: " + under(mc.level), under(mc.level).contains("modem=up_") && under(mc.level).contains("peripheral"));
            case 330 -> { System.out.println("KOVATEST done"); mc.stop(); }
            default -> { }
        }
    }
}
