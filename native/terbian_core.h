#ifndef TERBIAN_CORE_H
#define TERBIAN_CORE_H

#include <stdint.h>

#if defined(__GNUC__)
#define TB_API extern "C" __attribute__((visibility("default")))
#else
#define TB_API extern "C"
#endif

TB_API int32_t tb_pty_open(const char* shell, const char* rcfile, const char* cwd,
                           int32_t cols, int32_t rows, int32_t* out_pid);
TB_API int32_t tb_pty_read(int32_t fd, uint8_t* buf, int32_t cap, int32_t timeout_ms);
TB_API int32_t tb_pty_write(int32_t fd, const uint8_t* data, int32_t len);
TB_API int32_t tb_pty_resize(int32_t fd, int32_t cols, int32_t rows);
TB_API int32_t tb_pty_close(int32_t fd, int32_t pid);
TB_API int32_t tb_pty_alive(int32_t pid, int32_t* exit_code);
TB_API int32_t tb_pty_cwd(int32_t pid, char* out, int32_t cap);
TB_API int32_t tb_pty_foreground(int32_t fd, char* out, int32_t cap);
TB_API int32_t tb_system_info(char* out, int32_t cap);
TB_API int32_t tb_command_exists(const char* name);

#endif
