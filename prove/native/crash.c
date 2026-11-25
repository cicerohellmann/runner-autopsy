#include <jni.h>

/* Endless recursion that the compiler cannot turn into a loop. */
JNIEXPORT jint JNICALL Java_crash_NativeCrash_overflow(JNIEnv *env, jclass clazz, jint depth) {
    volatile char frame[4096];
    frame[0] = (char) depth;
    return Java_crash_NativeCrash_overflow(env, clazz, depth + 1) + frame[0];
}
