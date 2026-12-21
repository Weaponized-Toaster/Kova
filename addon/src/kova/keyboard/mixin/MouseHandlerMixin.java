package kova.keyboard.mixin;

import kova.keyboard.client.Capture;
import net.minecraft.client.MouseHandler;
import net.minecraft.client.input.MouseButtonInfo;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(MouseHandler.class)
abstract class MouseHandlerMixin {
    @Inject(method = "turnPlayer", at = @At("HEAD"), cancellable = true)
    private void kova$turnPlayer(double time, CallbackInfo ci) {
        if (Capture.blocksLooking()) ci.cancel();
    }

    /** Only presses are blocked, so a button held while the keyboard opens is still released properly. */
    @Inject(method = "onButton", at = @At("HEAD"), cancellable = true)
    private void kova$onButton(long window, MouseButtonInfo button, int action, CallbackInfo ci) {
        if (action != 0 && Capture.active()) ci.cancel();
    }

    @Inject(method = "onScroll", at = @At("HEAD"), cancellable = true)
    private void kova$onScroll(long window, double x, double y, CallbackInfo ci) {
        if (Capture.active()) ci.cancel();
    }
}
