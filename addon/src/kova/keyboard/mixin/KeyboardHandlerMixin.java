package kova.keyboard.mixin;

import kova.keyboard.client.Capture;
import net.minecraft.client.KeyboardHandler;
import net.minecraft.client.input.CharacterEvent;
import net.minecraft.client.input.KeyEvent;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(KeyboardHandler.class)
abstract class KeyboardHandlerMixin {
    @Inject(method = "keyPress", at = @At("HEAD"), cancellable = true)
    private void kova$keyPress(long window, int action, KeyEvent event, CallbackInfo ci) {
        if (Capture.key(action, event)) ci.cancel();
    }

    @Inject(method = "charTyped", at = @At("HEAD"), cancellable = true)
    private void kova$charTyped(long window, CharacterEvent event, CallbackInfo ci) {
        if (Capture.character(event.codepoint())) ci.cancel();
    }
}
