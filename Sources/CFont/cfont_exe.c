#include "cfont.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#include <windows.h>
int cf_executable_path(char *out, int out_len) {
    if (!out || out_len <= 1) return -1;
    DWORD n = GetModuleFileNameA(NULL, out, (DWORD)out_len);
    if (n == 0 || n >= (DWORD)out_len) return -1;
    return 0;
}
#elif defined(__APPLE__)
#include <mach-o/dyld.h>
#include <limits.h>
int cf_executable_path(char *out, int out_len) {
    if (!out || out_len <= 1) return -1;
    uint32_t size = (uint32_t)out_len;
    if (_NSGetExecutablePath(out, &size) != 0) return -1;
    char resolved[PATH_MAX];
    if (realpath(out, resolved)) {
        strncpy(out, resolved, (size_t)out_len - 1);
        out[out_len - 1] = 0;
    }
    return 0;
}
#else
#include <unistd.h>
#include <limits.h>
int cf_executable_path(char *out, int out_len) {
    if (!out || out_len <= 1) return -1;
    ssize_t n = readlink("/proc/self/exe", out, (size_t)out_len - 1);
    if (n < 0) return -1;
    out[n] = 0;
    return 0;
}
#endif
