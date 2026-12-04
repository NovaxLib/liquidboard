import android.graphics.Bitmap;
import android.os.IBinder;
import java.io.FileOutputStream;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;

/** Root probe v2: capture via IWindowManager.captureDisplay, with/without uid filter. */
public class Probe {
    static void p(String s) { System.out.println(s); }
    static Throwable unwrap(Throwable t) {
        while (t instanceof InvocationTargetException && t.getCause() != null) t = t.getCause();
        return t;
    }

    static Object wm;
    static Class<?> sc;

    public static void main(String[] a) {
        long uid = -1;
        try { if (a.length > 0) uid = Long.parseLong(a[0].trim()); } catch (Throwable ignored) {}
        p("SDK=" + android.os.Build.VERSION.SDK_INT + " MODEL=" + android.os.Build.MODEL
                + " UID=" + android.os.Process.myUid() + " targetUid=" + uid);
        try {
            Class<?> smC = Class.forName("android.os.ServiceManager");
            IBinder b = (IBinder) smC.getMethod("getService", String.class).invoke(null, "window");
            Class<?> stub = Class.forName("android.view.IWindowManager$Stub");
            wm = stub.getMethod("asInterface", IBinder.class).invoke(null, b);
            sc = Class.forName("android.window.ScreenCapture");
            p("IWindowManager: " + wm.getClass().getName());
            for (Method m : Class.forName("android.view.IWindowManager").getMethods()) {
                String n = m.getName().toLowerCase();
                if (n.contains("capture") || n.contains("mirror") || n.contains("screenshot")
                        || n.contains("ime") || n.contains("inputmethod")) p("  wm." + m);
            }
        } catch (Throwable t) { p("WM setup failed: " + unwrap(t)); return; }

        bench("A all layers scale1.0", 1.0f, -1, null);
        bench("B all layers scale0.25", 0.25f, -1, null);
        if (uid >= 0) bench("C uid-only scale0.25", 0.25f, uid, null);
        bench("D all layers scale0.5 (png)", 0.5f, -1, "/sdcard/Download/cap-all.png");
        if (uid >= 0) bench("E uid-only scale0.5 (png)", 0.5f, uid, "/sdcard/Download/cap-uid.png");
        mirrorTest();
        p("PROBE-DONE");
    }

    static Object capture(float scale, long uid) throws Throwable {
        Class<?> bC = Class.forName("android.window.ScreenCapture$CaptureArgs$Builder");
        Object b = bC.getConstructor().newInstance();
        bC.getMethod("setFrameScale", float.class).invoke(b, scale);
        if (uid >= 0) bC.getMethod("setUid", long.class).invoke(b, uid);
        Object args = bC.getMethod("build").invoke(b);
        Object listener = sc.getMethod("createSyncCaptureListener").invoke(null);
        Method cap = null;
        for (Method m : wm.getClass().getMethods())
            if (m.getName().equals("captureDisplay") && m.getParameterTypes().length == 3) cap = m;
        if (cap == null) throw new NoSuchMethodException("IWindowManager.captureDisplay(3 args)");
        cap.invoke(wm, 0, args, listener);
        Class<?> lC = Class.forName("android.window.ScreenCapture$SynchronousScreenCaptureListener");
        return lC.getMethod("getBuffer").invoke(listener);
    }

    static void bench(String name, float scale, long uid, String png) {
        try {
            int n = png == null ? 20 : 1, warm = png == null ? 3 : 0;
            long sum = 0, mn = Long.MAX_VALUE, mx = 0;
            for (int i = -warm; i < n; i++) {
                long t0 = System.nanoTime();
                Object buf = capture(scale, uid);
                long dt = (System.nanoTime() - t0) / 1000;
                if (buf == null) { p(name + ": getBuffer returned null (capture failed / nothing to capture)"); return; }
                Object hb = buf.getClass().getMethod("getHardwareBuffer").invoke(buf);
                if (i == 0 || (png != null)) {
                    Class<?> hc = hb.getClass();
                    p(name + ": buffer " + hc.getMethod("getWidth").invoke(hb) + "x" + hc.getMethod("getHeight").invoke(hb)
                            + " secure=" + buf.getClass().getMethod("containsSecureLayers").invoke(buf));
                }
                if (png != null) {
                    Bitmap bmp = (Bitmap) buf.getClass().getMethod("asBitmap").invoke(buf);
                    Bitmap sw = bmp.copy(Bitmap.Config.ARGB_8888, false);
                    try (FileOutputStream f = new FileOutputStream(png)) {
                        sw.compress(Bitmap.CompressFormat.PNG, 100, f);
                    }
                    p(name + ": saved " + png);
                }
                hb.getClass().getMethod("close").invoke(hb);
                if (i >= 0) { sum += dt; mn = Math.min(mn, dt); mx = Math.max(mx, dt); }
            }
            p(String.format("BENCH %s: avg=%.1fms min=%.1fms max=%.1fms (~%.0f fps)", name,
                    sum / (double) n / 1000.0, mn / 1000.0, mx / 1000.0, n * 1e6 / sum));
        } catch (Throwable t) { p("BENCH " + name + " failed: " + unwrap(t)); }
    }

    static void mirrorTest() {
        try {
            Class<?> scC = Class.forName("android.view.SurfaceControl");
            Object out = scC.getConstructor().newInstance();
            Method mm = null;
            for (Method m : wm.getClass().getMethods()) if (m.getName().equals("mirrorDisplay")) mm = m;
            if (mm == null) { p("MIRROR: no mirrorDisplay on IWindowManager"); return; }
            Object r = mm.invoke(wm, 0, out);
            p("MIRROR: mirrorDisplay -> " + r + " valid=" + scC.getMethod("isValid").invoke(out));
            long t0 = System.nanoTime();
            Object buf = sc.getMethod("captureLayers", scC, Class.forName("android.graphics.Rect"), float.class)
                    .invoke(null, out, null, 0.25f);
            p("MIRROR: captureLayers " + (buf == null ? "null" : "ok") + " in " + (System.nanoTime() - t0) / 1000000.0 + "ms");
        } catch (Throwable t) { p("MIRROR failed: " + unwrap(t)); }
    }
}
