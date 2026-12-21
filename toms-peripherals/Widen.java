import java.nio.file.*;
import java.util.*;
import java.util.jar.JarFile;
import org.objectweb.asm.*;

/** Copies the classes named in an access widener out of the game jar with those parts made public, for javac to read. */
class Widen {
    public static void main(String[] args) throws Exception {
        Set<String> open = new HashSet<>(), classes = new TreeSet<>();
        for (String line : Files.readAllLines(Path.of(args[0]))) {
            String[] p = line.split("\\s+");
            if (!p[0].equals("accessible")) continue;
            classes.add(p[2]);
            if (p[2].contains("$")) classes.add(p[2].substring(0, p[2].indexOf('$')));
            open.add(p.length > 3 ? p[2] + "." + p[3] + p[4] : p[2]);
        }
        try (var jar = new JarFile(args[1])) {
            for (String name : classes) {
                var writer = new ClassWriter(0);
                new ClassReader(jar.getInputStream(jar.getEntry(name + ".class"))).accept(new ClassVisitor(Opcodes.ASM9, writer) {
                    int widen(int access, String key) {
                        return open.contains(key) ? access & ~(Opcodes.ACC_PRIVATE | Opcodes.ACC_PROTECTED) | Opcodes.ACC_PUBLIC : access;
                    }
                    @Override public void visit(int v, int a, String n, String s, String sup, String[] i) { super.visit(v, widen(a, n), n, s, sup, i); }
                    @Override public void visitInnerClass(String n, String o, String i, int a) { super.visitInnerClass(n, o, i, widen(a, n)); }
                    @Override public FieldVisitor visitField(int a, String n, String d, String s, Object v) { return super.visitField(widen(a, name + "." + n + d), n, d, s, v); }
                    @Override public MethodVisitor visitMethod(int a, String n, String d, String s, String[] e) { return super.visitMethod(widen(a, name + "." + n + d), n, d, s, e); }
                }, 0);
                Path out = Path.of(args[2], name + ".class");
                Files.createDirectories(out.getParent());
                Files.write(out, writer.toByteArray());
            }
        }
    }
}
