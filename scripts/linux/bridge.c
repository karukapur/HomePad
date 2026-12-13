#include <stdatomic.h>
#include <pthread.h>
#include <fcntl.h>
#include <unistd.h>
#include "kernel/init.h"
#include "kernel/calls.h"
#include "fs/real.h"
#include "guest.h"

static atomic_bool used;
static int result = -1;
static void halted(int status) { result = status; }

static void *boot(void *path) {
    halt_hook = halted;
    extern const char *uname_hostname_override;
    uname_hostname_override = "homepad";
    if (mount_root(&realfs, path) < 0 || become_first_process() < 0) return NULL;
    if (do_execve("/init", 1, "/init\0", "\0") < 0) return NULL;
    task_run_current();
    return NULL;
}

// The guest kernel is process-global and cannot be reinitialized safely.
int hp_linux_run(const char *directory) {
    if (atomic_exchange(&used, true)) return -2;
    int dir = open(directory, O_RDONLY | O_DIRECTORY | O_NOFOLLOW);
    if (dir < 0) return -3;
    int fd = openat(dir, "init", O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW, 0700);
    close(dir);
    if (fd < 0) return -4;
    ssize_t n = write(fd, guest, sizeof guest);
    close(fd);
    if (n != sizeof guest) return -5;
    pthread_t thread;
    if (pthread_create(&thread, NULL, boot, (void *)directory)) return -6;
    if (pthread_join(thread, NULL)) return -7;
    return result;
}
