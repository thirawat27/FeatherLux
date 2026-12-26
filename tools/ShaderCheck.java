import java.io.*;
import java.lang.reflect.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import org.lwjgl.glfw.GLFW;
import org.lwjgl.opengl.*;

/**
 * Runs the pack through the shader loader of an installed OptiFine and compiles the result
 * on the graphics card. Started by tools/check_java.py, which builds the class path.
 *
 * Arguments: shader folder, output folder, then any number of option changes (NAME=value).
 */
public class ShaderCheck {
    static int failures = 0;
    static int programs = 0;

    public static void main(String[] args) throws Exception {
        Path pack = Paths.get(args[0]);
        Path out = Paths.get(args[1]);
        List<String> changes = Arrays.asList(args).subList(2, args.length);
        openContext();

        Class<?> packType = Class.forName("net.optifine.shaders.IShaderPack");
        Object packObject = Proxy.newProxyInstance(packType.getClassLoader(), new Class<?>[] {packType}, (p, m, a) -> {
            switch (m.getName()) {
                case "getName": return "FeatherLux";
                case "getResourceAsStream": {
                    Path file = pack.resolve(((String) a[0]).replaceFirst("^/shaders/", ""));
                    return Files.isRegularFile(file) ? Files.newInputStream(file) : null;
                }
                case "hasDirectory": return Files.isDirectory(pack.resolve(((String) a[0]).replaceFirst("^/shaders/", "")));
                default: return null;
            }
        });

        // The loader reads video settings and the game folder. Blank objects mean "everything off".
        Class<?> config = Class.forName("net.optifine.Config");
        Field settings = field(config, "gameSettings");
        settings.set(null, blank(settings.getType()));
        Class<?> game = field(config, "minecraft").getType();
        Object instance = blank(game);
        for (Field f : game.getDeclaredFields()) {
            f.setAccessible(true);
            if (Modifier.isStatic(f.getModifiers()) && f.getType() == game) f.set(null, instance);
            else if (!Modifier.isStatic(f.getModifiers()) && f.getType() == File.class) f.set(instance, out.toFile());
            else if (!Modifier.isStatic(f.getModifiers()) && f.getType() == settings.getType()) f.set(instance, settings.get(null));
        }

        // The loader asks the Shaders class for the active options, so it must be initialised.
        Class<?> parser = Class.forName("net.optifine.shaders.config.ShaderPackParser");
        Class<?> programType = Class.forName("net.optifine.shaders.Program");
        Class<?> shaderType = Class.forName("net.optifine.shaders.config.ShaderType");
        Class<?> optionType = Class.forName("net.optifine.shaders.config.ShaderOption");
        Object all = field(Class.forName("net.optifine.shaders.Shaders"), "programs").get(null);
        String[] names = (String[]) all.getClass().getMethod("getProgramNames").invoke(all);

        Method parse = parser.getMethod("parseShaderPackOptions", packType, String[].class, List.class);
        Object options = parse.invoke(null, packObject, names, Arrays.asList(-1, 1));
        List<Object> changed = new ArrayList<>();
        StringBuilder listing = new StringBuilder();
        for (int i = 0; i < Array.getLength(options); i++) {
            Object option = Array.get(options, i);
            String name = (String) optionType.getMethod("getName").invoke(option);
            boolean visible = (Boolean) optionType.getMethod("isVisible").invoke(option);
            for (String change : changes) {
                if (change.startsWith(name + "=")) {
                    boolean ok = (Boolean) optionType.getMethod("setValue", String.class).invoke(option, change.substring(name.length() + 1));
                    if (!ok) fail("option " + change + " was refused");
                    changed.add(option);
                }
            }
            listing.append(name).append('=').append(optionType.getMethod("getValue").invoke(option))
                   .append(visible ? "" : " (hidden)").append('\n');
        }
        Files.createDirectories(out);
        Files.writeString(out.resolve("options.txt"), listing.toString());
        Object optionArray = Array.newInstance(optionType, changed.size());
        for (int i = 0; i < changed.size(); i++) Array.set(optionArray, i, changed.get(i));
        field(Class.forName("net.optifine.shaders.Shaders"), "shaderPackOptions").set(null, options);

        Method load = null;
        for (Method m : parser.getMethods()) if (m.getName().equals("loadShader")) load = m;
        Object vertexType = field(shaderType, "VERTEX").get(null);
        Object fragmentType = field(shaderType, "FRAGMENT").get(null);

        for (String dimension : new String[] {"", "world-1/", "world1/"}) {
            for (String name : names) {
                if (!Files.isRegularFile(pack.resolve(dimension + name + ".fsh"))) continue;
                Object program = all.getClass().getMethod("getProgram", String.class).invoke(all, name);
                String vertex = translate(load, program, vertexType, packObject, dimension + name + ".vsh", optionArray);
                String fragment = translate(load, program, fragmentType, packObject, dimension + name + ".fsh", optionArray);
                Path target = out.resolve((dimension + name).replace('/', '_'));
                Files.writeString(Paths.get(target + ".vsh"), vertex);
                Files.writeString(Paths.get(target + ".fsh"), fragment);
                compile(dimension + name, vertex, fragment);
            }
        }

        // block.properties must survive the real preprocessor with one line per group.
        Class<?> macros = Class.forName("net.optifine.shaders.config.MacroProcessor");
        for (String file : new String[] {"block.properties", "shaders.properties"}) {
            try (InputStream in = Files.newInputStream(pack.resolve(file))) {
                InputStream done = (InputStream) macros.getMethod("process", InputStream.class, String.class, boolean.class)
                        .invoke(null, in, "/shaders/" + file, true);
                Files.write(out.resolve(file), done.readAllBytes());
            }
        }

        // The custom uniforms go through OptiFine's own expression parser. Slow to start, so once per version is enough.
        if (!System.getProperty("fl.startup", "").isEmpty()) {
            Properties settingsFile = new Properties();
            settingsFile.load(Files.newBufferedReader(out.resolve("shaders.properties")));
            startGameData();
            Object uniforms = parser.getMethod("parseCustomUniforms", Properties.class).invoke(null, settingsFile);
            int wanted = 0;
            for (Object key : settingsFile.keySet()) if (key.toString().startsWith("uniform.")) wanted++;
            int parsed = uniforms == null ? 0 : ((Object[]) field(uniforms.getClass(), "uniforms").get(uniforms)).length;
            System.out.println("UNIFORMS " + parsed + "/" + wanted + " parsed");
            if (parsed != wanted) fail("a custom uniform was refused");

            // The game reads the zip, not the folder. A world it does not find there is drawn as the Overworld.
            Constructor<?> open = Class.forName("net.optifine.shaders.ShaderPackZip").getConstructor(String.class, File.class);
            Object zip = open.newInstance("FeatherLux", new File(System.getProperty("fl.zip")));
            for (String world : new String[] {"/shaders/world-1", "/shaders/world1"}) {
                if (!(Boolean) packType.getMethod("hasDirectory", String.class).invoke(zip, world)) fail("OptiFine does not find " + world + " in the zip");
            }
        }

        String card = GL11.glGetString(GL11.GL_RENDERER) + " | GL " + GL11.glGetString(GL11.GL_VERSION);
        System.out.println("RESULT " + (programs - failures) + "/" + programs + " programs compiled | " + card);
        System.exit(failures == 0 ? 0 : 1);
    }

    static Object blank(Class<?> type) throws Exception {
        return ((sun.misc.Unsafe) field(sun.misc.Unsafe.class, "theUnsafe").get(null)).allocateInstance(type);
    }

    static Field field(Class<?> type, String name) throws Exception {
        Field f = type.getDeclaredField(name);
        f.setAccessible(true);
        return f;
    }

    static String translate(Method load, Object program, Object type, Object pack, String path, Object options) throws Exception {
        InputStream in = (InputStream) pack.getClass().getMethod("getResourceAsStream", String.class).invoke(pack, "/shaders/" + path);
        Object buffer = load.invoke(null, program, type, in, "/shaders/" + path, pack, new ArrayList<String>(), options);
        String version = System.getProperty("fl.version", "");
        if (Boolean.getBoolean("fl.iris")) return asIris(buffer.toString());
        if (version.isEmpty()) return buffer.toString();
        // Pretend to be another game version, to exercise the other side of every version check.
        String text = buffer.toString().replaceAll("#define MC_VERSION \\d+", "#define MC_VERSION " + version);
        if (!text.contains("#define MC_VERSION " + version)) fail("no MC_VERSION line in " + path);
        return text;
    }

    /** Biome names come from the game's registries, which must be filled first. */
    static void startGameData() throws Exception {
        for (String name : System.getProperty("fl.startup").split(",")) {
            for (Method m : Class.forName(name).getDeclaredMethods()) {
                // Both start-up calls are static, public, take nothing and return nothing.
                if (Modifier.isStatic(m.getModifiers()) && Modifier.isPublic(m.getModifiers())
                        && m.getParameterCount() == 0 && m.getReturnType() == void.class) {
                    try { m.invoke(null); } catch (InvocationTargetException e) { /* a check that needs a running game */ }
                }
            }
        }
    }

    /**
     * Imitates the parts of Iris that differ from OptiFine: the IS_IRIS macro, no modelOffset and
     * colorModulator uniforms, and unsigned light levels on terrain. It is not the Iris loader itself.
     */
    static String asIris(String text) {
        text = text.replaceFirst("(?m)^(#define MC_VERSION \\d+)$", "$1\n#define IS_IRIS");
        if (!text.contains("#define IS_IRIS")) fail("no place for IS_IRIS");
        return text.replace("in ivec2 vaUV2;", "in uvec2 vaUV2;");
    }

    static void openContext() {
        if (!GLFW.glfwInit()) throw new IllegalStateException("GLFW failed");
        GLFW.glfwWindowHint(GLFW.GLFW_VISIBLE, GLFW.GLFW_FALSE);
        GLFW.glfwWindowHint(GLFW.GLFW_CONTEXT_VERSION_MAJOR, 3);
        GLFW.glfwWindowHint(GLFW.GLFW_CONTEXT_VERSION_MINOR, 3);
        GLFW.glfwWindowHint(GLFW.GLFW_OPENGL_PROFILE, GLFW.GLFW_OPENGL_CORE_PROFILE);
        GLFW.glfwWindowHint(GLFW.GLFW_OPENGL_FORWARD_COMPAT, GLFW.GLFW_TRUE);
        long window = GLFW.glfwCreateWindow(64, 64, "FeatherLux check", 0, 0);
        if (window == 0) throw new IllegalStateException("No OpenGL 3.3 context");
        GLFW.glfwMakeContextCurrent(window);
        GL.createCapabilities();
    }

    static void compile(String name, String vertex, String fragment) {
        programs++;
        int program = GL20.glCreateProgram();
        boolean ok = attach(name + ".vsh", program, GL20.GL_VERTEX_SHADER, vertex);
        ok &= attach(name + ".fsh", program, GL20.GL_FRAGMENT_SHADER, fragment);
        if (ok) {
            GL20.glLinkProgram(program);
            if (GL20.glGetProgrami(program, GL20.GL_LINK_STATUS) == 0) {
                System.out.println("LINK " + name + "\n" + GL20.glGetProgramInfoLog(program));
                ok = false;
            }
        }
        if (!ok) failures++;
        GL20.glDeleteProgram(program);
    }

    static boolean attach(String name, int program, int type, String source) {
        int shader = GL20.glCreateShader(type);
        GL20.glShaderSource(shader, source);
        GL20.glCompileShader(shader);
        boolean ok = GL20.glGetShaderi(shader, GL20.GL_COMPILE_STATUS) != 0;
        String log = GL20.glGetShaderInfoLog(shader).trim();
        if (!log.isEmpty()) System.out.println((ok ? "WARN " : "ERROR ") + name + "\n" + log);
        GL20.glAttachShader(program, shader);
        return ok;
    }

    static void fail(String text) {
        System.out.println("ERROR " + text);
        failures++;
    }
}
