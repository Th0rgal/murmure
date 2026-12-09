/* murmure_voiced_ipc.c — C11 POSIX AF_UNIX client for voiced protocol v1 (<= 110 LOC). */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <lean/lean.h>
#include <stdint.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

LEAN_EXPORT lean_obj_res murmure_voiced_request(b_lean_obj_arg sock_path_obj,
                                                b_lean_obj_arg req_line_obj,
                                                lean_obj_arg world) {
    (void)world;
    const char *sock_path = lean_string_cstr(sock_path_obj);
    const char *req_line = lean_string_cstr(req_line_obj);
    size_t req_len = lean_string_size(req_line_obj) - 1;

    if (!sock_path || !*sock_path || strlen(sock_path) >= sizeof(((struct sockaddr_un *)0)->sun_path)) {
        return lean_io_result_mk_ok(lean_mk_string(""));
    }

    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) {
        return lean_io_result_mk_ok(lean_mk_string(""));
    }

    struct timeval tv;
    tv.tv_sec = 0;
    tv.tv_usec = 450000; /* 450 ms non-blocking UI budget */
    (void)setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    (void)setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    strncpy(addr.sun_path, sock_path, sizeof(addr.sun_path) - 1);

    if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
        close(fd);
        return lean_io_result_mk_ok(lean_mk_string(""));
    }

    size_t off = 0;
    while (off < req_len) {
        ssize_t n = send(fd, req_line + off, req_len - off, MSG_NOSIGNAL);
        if (n < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return lean_io_result_mk_ok(lean_mk_string(""));
        }
        off += (size_t)n;
    }

    char buf[16384];
    size_t total = 0;
    while (total + 1 < sizeof(buf)) {
        ssize_t n = recv(fd, buf + total, sizeof(buf) - 1 - total, 0);
        if (n > 0) {
            total += (size_t)n;
            char *nl = memchr(buf, '\n', total);
            if (nl) {
                *nl = '\0';
                close(fd);
                return lean_io_result_mk_ok(lean_mk_string(buf));
            }
        } else if (n == 0) {
            break;
        } else if (errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
    buf[total] = '\0';
    close(fd);
    return lean_io_result_mk_ok(lean_mk_string(buf));
}
