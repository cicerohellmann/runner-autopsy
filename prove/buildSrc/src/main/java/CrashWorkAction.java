import java.lang.reflect.Field;
import org.gradle.workers.WorkAction;
import org.gradle.workers.WorkParameters;

/** Runs in a Gradle worker process and takes it down with a write to address 0. */
public abstract class CrashWorkAction implements WorkAction<WorkParameters.None> {
    @Override
    public void execute() {
        try {
            Field field = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
            field.setAccessible(true);
            ((sun.misc.Unsafe) field.get(null)).putAddress(0L, 1L);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }
}
