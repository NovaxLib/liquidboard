import android.os.IBinder;
import java.lang.reflect.Constructor;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;

/** Root capture probe: dumps hidden screen-capture API and benchmarks a capture loop. */
public class Probe {
    static void p(String s) { System.out.println(s); }

    static Throwable unwrap(Throwable t) {
        while (t instanceof InvocationTargetException && t.getCause() != null) t = t.getCause();
        return t;
    }

    public static void main(String[] args) {
        try {
            p("SDK=" + android.os.Build.VERSION.SDK_INT + " REL=" + android.os.Build.VERSION.RELEASE
                    + " MODEL=" + android.os.Build.MODEL + " UID=" + android.os.Process.myUid());
        } catch (Throwable t) { p("build info failed: " + t); }
        dump("android.window.ScreenCapture", 0, 3);
        dump("android.view.DisplayControl", 0, 1);
        dumpSurfaceControlCaptureMethods();
        bench();
        p("PROBE-DONE");
    }

    static void dump(String cn, int depth, int maxDepth) {
        try {
            dumpClass(Class.forName(cn), depth, maxDepth);
        } catch (Throwable t) {
            p("=== " + cn + " unavailable: " + unwrap(t));
        }
    }

    static void dumpClass(Class<?> c, int depth, int maxDepth) {
        String ind = "  ".repeat(depth);
        p(ind + "=== " + c.getName());
        try {
            for (Constructor<?> k : c.getDeclaredConstructors()) p(ind + "  ctor " + k);
            for (Method m : c.getDeclaredMethods()) p(ind + "  " + m);
            if (depth < maxDepth) for (Class<?> in : c.getDeclaredClasses()) dumpClass(in, depth + 1, maxDepth);
        } catch (Throwable t) { p(ind + "  dump error: " + unwrap(t)); }
    }

    static void dumpSurfaceControlCaptureMethods() {
        try {
            Class<?> c = Class.forName("android.view.SurfaceControl");
            p("=== android.view.SurfaceControl (capture-related)");
            for (Method m : c.getDeclaredMethods()) {
                String n = m.getName().toLowerCase();
                if (n.contains("capture") || n.contains("screenshot") || n.contains("token")
                        || n.contains("mirror") || n.contains("exclude")) p("  " + m);
            }
        } catch (Throwable t) { p("SurfaceControl unavailable: " + unwrap(t)); }
    }

    static IBinder token() {
        try {
            Class<?> sc = Class.forName("android.view.SurfaceControl");
            Method m = sc.getDeclaredMethod("getInternalDisplayToken");
            m.setAccessible(true);
            Object t = m.invoke(null);
            if (t != null) { p("token: SurfaceControl.getInternalDisplayToken"); return (IBinder) t; }
        } catch (Throwable t) { p("getInternalDisplayToken: " + unwrap(t)); }
        try {
            Class<?> dc = Class.forName("android.view.DisplayControl");
            Method ids = dc.getDeclaredMethod("getPhysicalDisplayIds");
            ids.setAccessible(true);
            long[] l = (long[]) ids.invoke(null);
            Method tk = dc.getDeclaredMethod("getPhysicalDisplayToken", long.class);
            tk.setAccessible(true);
            Object t = tk.invoke(null, l[0]);
            p("token: DisplayControl.getPhysicalDisplayToken");
            return (IBinder) t;
        } catch (Throwable t) { p("DisplayControl token: " + unwrap(t)); }
        return null;
    }

    static void bench() {
        IBinder tok = token();
        if (tok == null) { p("BENCH skipped: no display token"); return; }
        try {
            Class<?> sc = Class.forName("android.window.ScreenCapture");
            Class<?> argsC = Class.forName("android.window.ScreenCapture$DisplayCaptureArgs");
            Class<?> bldC = Class.forName("android.window.ScreenCapture$DisplayCaptureArgs$Builder");
            Object b = bldC.getDeclaredConstructor(IBinder.class).newInstance(tok);
            Object a = bldC.getMethod("build").invoke(b);
            Method cap = sc.getDeclaredMethod("captureDisplay", argsC);
            cap.setAccessible(true);
            long[] ms = new long[20];
            for (int i = -3; i < 20; i++) {
                long t0 = System.nanoTime();
                Object buf = cap.invoke(null, a);
                if (buf == null) { p("BENCH: captureDisplay returned null"); return; }
                Object hb = buf.getClass().getMethod("getHardwareBuffer").invoke(buf);
                long dt = (System.nanoTime() - t0) / 1000;
                if (i == 0 && hb != null) {
                    Class<?> hc = hb.getClass();
                    p("BUFFER " + hc.getMethod("getWidth").invoke(hb) + "x" + hc.getMethod("getHeight").invoke(hb));
                }
                if (hb != null) hb.getClass().getMethod("close").invoke(hb);
                if (i >= 0) ms[i] = dt;
            }
            long sum = 0, mn = Long.MAX_VALUE, mx = 0;
            for (long v : ms) { sum += v; mn = Math.min(mn, v); mx = Math.max(mx, v); }
            p(String.format("BENCH captureDisplay x20: avg=%.1fms min=%.1fms max=%.1fms (~%.0f fps)",
                    sum / 20000.0, mn / 1000.0, mx / 1000.0, 20000000.0 / sum));
        } catch (Throwable t) { p("BENCH failed: " + unwrap(t)); }
    }
}
