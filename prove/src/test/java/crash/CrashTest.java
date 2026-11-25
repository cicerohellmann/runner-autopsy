package crash;

import static org.junit.jupiter.api.Assertions.fail;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;
import sun.misc.Unsafe;

/** Each test takes the JVM down in one way, and only runs when CRASH names it. */
class CrashTest {

    private static void only(String kind) {
        assumeTrue(kind.equals(System.getenv("CRASH")));
    }

    private static Unsafe unsafe() throws Exception {
        Field field = Unsafe.class.getDeclaredField("theUnsafe");
        field.setAccessible(true);
        return (Unsafe) field.get(null);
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
        new ProcessBuilder("kill", "-ABRT", Long.toString(ProcessHandle.current().pid())).inheritIO().start().waitFor();
    }

    /** Write to address 0: SIGSEGV, handled by the JVM, which writes an hs_err log. */
    @Test
    void segv() throws Exception {
        only("segv");
        unsafe().putAddress(0L, 1L);
    }

    /** What the kernel does to a process when memory runs out: SIGKILL, exit value 137, nothing written. */
    @Test
    void kill() throws Exception {
        only("kill");
        new ProcessBuilder("kill", "-KILL", Long.toString(ProcessHandle.current().pid())).inheritIO().start().waitFor();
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
        while (true) {
            hog.add(new long[1024 * 1024]);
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
