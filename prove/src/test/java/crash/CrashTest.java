package crash;

import static org.junit.jupiter.api.Assertions.fail;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import java.io.FileInputStream;
import java.io.InputStream;
import java.lang.invoke.MethodHandles;
import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;
import sun.misc.Unsafe;

/** Each test takes the JVM down in one way, and only runs when CRASH names it. */
class CrashTest {

    private static void only(String kind) {
        assumeTrue(kind.equals(System.getenv("CRASH")));
        // Gradle learns about a started test with a small delay. A JVM that dies within that delay is blamed on
        // the test before it, so the crash waits a moment (see "Limits" in the README).
        try {
            Thread.sleep(1_000);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    private static Unsafe unsafe() throws Exception {
        Field field = Unsafe.class.getDeclaredField("theUnsafe");
        field.setAccessible(true);
        return (Unsafe) field.get(null);
    }

    private static String pid() {
        return Long.toString(ProcessHandle.current().pid());
    }

    private static void run(String... command) throws Exception {
        new ProcessBuilder(command).inheritIO().start().waitFor();
    }

    @Test
    void passes() {}

    /** glibc detects a double free and calls abort(): SIGABRT, exit value 134, no hs_err log. */
    @Test
    void abort() throws Exception {
        only("abort");
        Unsafe unsafe = unsafe();
        long address = unsafe.allocateMemory(64);
        unsafe.freeMemory(address);
        unsafe.freeMemory(address);
        run("kill", "-ABRT", pid());
    }

    /** Write to address 0: SIGSEGV, handled by the JVM, which writes an hs_err log. */
    @Test
    void segv() throws Exception {
        only("segv");
        unsafe().putAddress(0L, 1L);
    }

    @Test
    void sigill() throws Exception {
        only("sigill");
        run("kill", "-ILL", pid());
        Thread.sleep(10_000);
    }

    @Test
    void sigfpe() throws Exception {
        only("sigfpe");
        run("kill", "-FPE", pid());
        Thread.sleep(10_000);
    }

    /** The build starts this JVM with -XX:AbortVMOnException=crash.InternalBoom: a fatal error raised by the JVM itself. */
    @Test
    void internalError() {
        only("internal");
        throw new InternalBoom();
    }

    /** Endless recursion in native code runs into the guard page of the thread stack. */
    @Test
    void nativeStackOverflow() {
        only("native-stack");
        System.load(System.getenv("CRASH_LIB"));
        NativeCrash.overflow(1);
    }

    /** The build starts this JVM with -XX:MallocLimit: native allocations beyond it end the JVM with an out-of-memory error. */
    @Test
    void nativeOom() throws Exception {
        only("native-oom");
        Unsafe unsafe = unsafe();
        while (true) {
            long address = unsafe.allocateMemory(64L * 1024 * 1024);
            unsafe.setMemory(address, 64L * 1024 * 1024, (byte) 1);
        }
    }

    /** What the kernel does to a process when memory runs out: SIGKILL, exit value 137, nothing written. */
    @Test
    void kill() throws Exception {
        only("kill");
        run("kill", "-KILL", pid());
        Thread.sleep(10_000);
    }

    @Test
    void halt() {
        only("halt");
        Runtime.getRuntime().halt(3);
    }

    @Test
    void exit() {
        only("exit");
        System.exit(3);
    }

    @Test
    void heapOom() {
        only("heap-oom");
        List<long[]> hog = new ArrayList<>();
        try {
            while (true) {
                hog.add(new long[1024 * 1024]);
            }
        } catch (OutOfMemoryError error) {
            // Give the memory back, so that the test process can still report the failure.
            hog.clear();
            throw error;
        }
    }

    /** The build starts this JVM with a small -XX:MaxMetaspaceSize; every hidden class takes a piece of it. */
    @Test
    void metaspaceOom() throws Exception {
        only("metaspace-oom");
        byte[] bytes;
        try (InputStream in = Filler.class.getResourceAsStream("Filler.class")) {
            bytes = in.readAllBytes();
        }
        List<Object> classes = new ArrayList<>();
        try {
            while (true) {
                classes.add(MethodHandles.lookup().defineHiddenClass(bytes, false));
            }
        } catch (OutOfMemoryError error) {
            classes.clear();
            System.gc();
            throw error;
        }
    }

    /** Opens files until the limit of the process, which the test lowers first, is reached. */
    @Test
    void fdExhausted() throws Exception {
        only("fd-exhausted");
        run("prlimit", "--pid", pid(), "--nofile=512:512");
        List<FileInputStream> open = new ArrayList<>();
        try {
            while (true) {
                open.add(new FileInputStream("/dev/null"));
            }
        } finally {
            for (FileInputStream stream : open) {
                stream.close();
            }
        }
    }

    @Test
    void hang() throws Exception {
        only("hang");
        Thread.sleep(Long.MAX_VALUE);
    }

    @Test
    void fails() {
        only("fail");
        fail("an ordinary failing test");
    }
}
