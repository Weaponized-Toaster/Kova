package kova.keyboard;

import dan200.computercraft.api.lua.LuaFunction;
import dan200.computercraft.api.peripheral.IComputerAccess;
import dan200.computercraft.api.peripheral.IPeripheral;

import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Events, each starting with the peripheral's name:
 * keyboard_key(name, key, is_held), keyboard_key_up(name, key), keyboard_char(name, character).
 */
public final class KeyboardPeripheral implements IPeripheral {
    private final KeyboardBlockEntity keyboard;
    private final Set<IComputerAccess> computers = ConcurrentHashMap.newKeySet();

    KeyboardPeripheral(KeyboardBlockEntity keyboard) { this.keyboard = keyboard; }

    void queue(String event, Object... args) {
        for (var computer : computers) {
            var all = new Object[args.length + 1];
            all[0] = computer.getAttachmentName();
            System.arraycopy(args, 0, all, 1, args.length);
            computer.queueEvent(event, all);
        }
    }

    /** Whether someone is typing on this keyboard. */
    @LuaFunction
    public final boolean isInUse() { return keyboard.inUse(); }

    @Override
    public String getType() { return "keyboard"; }

    @Override
    public void attach(IComputerAccess computer) { computers.add(computer); }

    @Override
    public void detach(IComputerAccess computer) { computers.remove(computer); }

    @Override
    public Object getTarget() { return keyboard; }

    @Override
    public boolean equals(IPeripheral other) { return other == this; }
}
