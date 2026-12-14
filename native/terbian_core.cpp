#include "terbian_core.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <poll.h>
#include <pty.h>
#include <pwd.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>

namespace {

std::string trim(const std::string& s) {
    size_t a = s.find_first_not_of(" \t\r\n");
    if (a == std::string::npos) return "";
    size_t b = s.find_last_not_of(" \t\r\n");
    return s.substr(a, b - a + 1);
}

std::string unquote(const std::string& s) {
    if (s.size() >= 2 && (s.front() == '"' || s.front() == '\'') && s.back() == s.front()) {
        return s.substr(1, s.size() - 2);
    }
    return s;
}

std::map<std::string, std::string> parseKeyValueFile(const char* path) {
    std::map<std::string, std::string> out;
    std::ifstream in(path);
    std::string line;
    while (std::getline(in, line)) {
        line = trim(line);
        if (line.empty() || line[0] == '#') continue;
        size_t eq = line.find('=');
        if (eq == std::string::npos) continue;
        out[trim(line.substr(0, eq))] = unquote(trim(line.substr(eq + 1)));
    }
    return out;
}

bool isExecutableFile(const std::string& path) {
    struct stat st;
    return stat(path.c_str(), &st) == 0 && S_ISREG(st.st_mode) && access(path.c_str(), X_OK) == 0;
}

std::string absolutePath(const std::string& path) {
    if (!path.empty() && path.front() == '/') return path;
    char cwd[PATH_MAX];
    if (!getcwd(cwd, sizeof(cwd))) return path;
    return std::string(cwd) + "/" + path;
}

std::string findInPath(const std::string& name) {
    if (name.empty()) return "";
    if (name.find('/') != std::string::npos) return isExecutableFile(name) ? absolutePath(name) : "";

    const char* env = getenv("PATH");
    std::string path = env ? env : "/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
    std::stringstream ss(path);
    std::string dir;
    while (std::getline(ss, dir, ':')) {
        if (dir.empty()) dir = ".";
        std::string candidate = dir + "/" + name;
        if (isExecutableFile(candidate)) return absolutePath(candidate);
    }
    return "";
}

bool existsInPath(const std::string& name) {
    return !findInPath(name).empty();
}

std::string resolveExecutable(const std::string& name) {
    if (name.empty()) return "";
    if (name.find('/') != std::string::npos) return isExecutableFile(name) ? absolutePath(name) : "";
    return findInPath(name);
}

std::string firstFound(const std::vector<std::string>& names) {
    for (const auto& n : names) {
        if (existsInPath(n)) return n;
    }
    return "";
}

std::string fallbackShell() {
    for (const auto& path : {"/bin/bash", "/usr/bin/bash", "/bin/sh", "/bin/dash", "/usr/bin/sh"}) {
        if (isExecutableFile(path)) return path;
    }
    std::string bash = findInPath("bash");
    if (!bash.empty()) return bash;
    std::string sh = findInPath("sh");
    return sh.empty() ? "/bin/sh" : sh;
}

std::string readLink(const std::string& path) {
    char buf[PATH_MAX];
    ssize_t n = readlink(path.c_str(), buf, sizeof(buf) - 1);
    if (n <= 0) return "";
    buf[n] = 0;
    return buf;
}

std::string readFirstLine(const std::string& path) {
    std::ifstream in(path);
    std::string line;
    std::getline(in, line);
    return trim(line);
}

int copyOut(const std::string& s, char* out, int32_t cap) {
    if (!out || cap <= 0) return -1;
    size_t n = s.size();
    if (n >= static_cast<size_t>(cap)) n = static_cast<size_t>(cap) - 1;
    memcpy(out, s.data(), n);
    out[n] = 0;
    return static_cast<int>(n);
}

}  // namespace

TB_API int32_t tb_pty_open(const char* shell, const char* rcfile, const char* cwd,
                           int32_t cols, int32_t rows, int32_t* out_pid) {
    struct winsize ws;
    memset(&ws, 0, sizeof(ws));
    ws.ws_col = static_cast<unsigned short>(cols > 0 ? cols : 80);
    ws.ws_row = static_cast<unsigned short>(rows > 0 ? rows : 24);

    std::string requestedShell = (shell && *shell) ? trim(shell) : "";
    std::string shellPath = requestedShell;
    if (shellPath.empty()) {
        const char* env = getenv("SHELL");
        if (env && *env) shellPath = env;
    }
    if (shellPath.empty()) {
        struct passwd* pw = getpwuid(getuid());
        if (pw && pw->pw_shell && *pw->pw_shell) shellPath = pw->pw_shell;
    }
    if (shellPath.empty()) shellPath = "/bin/sh";

    std::string originalShell = shellPath;
    std::string executableShell = resolveExecutable(shellPath);
    bool shellMissing = executableShell.empty();
    if (shellMissing) executableShell = fallbackShell();
    shellPath = executableShell;

    std::string rc = (rcfile && *rcfile) ? rcfile : "";
    std::string dir = (cwd && *cwd) ? cwd : "";

    int master = -1;
    pid_t pid = forkpty(&master, nullptr, nullptr, &ws);
    if (pid < 0) return -1;

    if (pid == 0) {
        if (!dir.empty() && chdir(dir.c_str()) != 0) {
            const char* home = getenv("HOME");
            if (home) {
                if (chdir(home) != 0) {
                }
            }
        }
        setenv("TERM", "xterm-256color", 1);
        setenv("COLORTERM", "truecolor", 1);
        setenv("TERM_PROGRAM", "Terbian", 1);
        unsetenv("TERMCAP");
        unsetenv("COLUMNS");
        unsetenv("LINES");

        if (shellMissing) {
            fprintf(stderr, "terbian: shell '%s' was not found; using '%s'\r\n",
                    originalShell.c_str(), shellPath.c_str());
        }

        std::string base = shellPath;
        size_t slash = base.rfind('/');
        if (slash != std::string::npos) base = base.substr(slash + 1);

        std::string launchRc = shellMissing ? "" : rc;
        std::string rcDir;
        size_t rcSlash = launchRc.rfind('/');
        if (rcSlash != std::string::npos) rcDir = launchRc.substr(0, rcSlash);

        if (base == "bash" && !launchRc.empty()) {
            execl(shellPath.c_str(), "bash", "--rcfile", launchRc.c_str(), "-i", (char*)nullptr);
        } else if (base == "zsh" && !rcDir.empty()) {
            const char* userZ = getenv("ZDOTDIR");
            const char* home = getenv("HOME");
            setenv("TERBIAN_USER_ZDOTDIR", (userZ && *userZ) ? userZ : (home ? home : "/"), 1);
            std::string zdot = rcDir + "/zdotdir";
            setenv("ZDOTDIR", zdot.c_str(), 1);
            execl(shellPath.c_str(), "-zsh", (char*)nullptr);
        } else if (base == "fish" && !rcDir.empty()) {
            std::string init = "source '" + rcDir + "/prompt.fish'";
            execl(shellPath.c_str(), "fish", "-l", "-i", "-C", init.c_str(), (char*)nullptr);
        } else {
            std::string login = "-" + base;
            execl(shellPath.c_str(), login.c_str(), (char*)nullptr);
        }

        int execError = errno;
        fprintf(stderr, "terbian: cannot start shell '%s': %s\r\n",
                shellPath.c_str(), strerror(execError));
        _exit(127);
    }

    int flags = fcntl(master, F_GETFL, 0);
    if (flags >= 0) fcntl(master, F_SETFL, flags | O_NONBLOCK);
    if (out_pid) *out_pid = static_cast<int32_t>(pid);
    return master;
}

TB_API int32_t tb_pty_read(int32_t fd, uint8_t* buf, int32_t cap, int32_t timeout_ms) {
    struct pollfd p;
    p.fd = fd;
    p.events = POLLIN;
    p.revents = 0;
    int r = poll(&p, 1, timeout_ms);
    if (r < 0) return errno == EINTR ? 0 : -1;
    if (r == 0) return 0;
    if (p.revents & POLLIN) {
        ssize_t n = read(fd, buf, static_cast<size_t>(cap));
        if (n > 0) return static_cast<int32_t>(n);
        if (n < 0 && (errno == EAGAIN || errno == EINTR)) return 0;
        return -1;
    }
    if (p.revents & (POLLHUP | POLLERR | POLLNVAL)) return -1;
    return 0;
}

TB_API int32_t tb_pty_write(int32_t fd, const uint8_t* data, int32_t len) {
    int32_t done = 0;
    int stalls = 0;
    while (done < len) {
        ssize_t n = write(fd, data + done, static_cast<size_t>(len - done));
        if (n > 0) {
            done += static_cast<int32_t>(n);
            stalls = 0;
            continue;
        }
        if (n < 0 && errno == EINTR) continue;
        if (n < 0 && errno == EAGAIN) {
            struct pollfd p;
            p.fd = fd;
            p.events = POLLOUT;
            p.revents = 0;
            poll(&p, 1, 50);
            if (++stalls > 100) return -1;
            continue;
        }
        return -1;
    }
    return done;
}

TB_API int32_t tb_pty_resize(int32_t fd, int32_t cols, int32_t rows) {
    struct winsize ws;
    memset(&ws, 0, sizeof(ws));
    ws.ws_col = static_cast<unsigned short>(cols > 0 ? cols : 1);
    ws.ws_row = static_cast<unsigned short>(rows > 0 ? rows : 1);
    return ioctl(fd, TIOCSWINSZ, &ws);
}

TB_API int32_t tb_pty_close(int32_t fd, int32_t pid) {
    if (fd >= 0) close(fd);
    if (pid > 0) {
        kill(pid, SIGHUP);
        int status = 0;
        for (int i = 0; i < 20; i++) {
            pid_t r = waitpid(pid, &status, WNOHANG);
            if (r == pid || (r < 0 && errno != EINTR)) return 0;
            usleep(10000);
        }
        kill(pid, SIGKILL);
        waitpid(pid, &status, WNOHANG);
    }
    return 0;
}

TB_API int32_t tb_pty_alive(int32_t pid, int32_t* exit_code) {
    if (pid <= 0) return 0;
    int status = 0;
    pid_t r = waitpid(pid, &status, WNOHANG);
    if (r == 0) return 1;
    if (r == pid) {
        if (exit_code) {
            if (WIFEXITED(status)) *exit_code = WEXITSTATUS(status);
            else if (WIFSIGNALED(status)) *exit_code = 128 + WTERMSIG(status);
            else *exit_code = -1;
        }
        return 0;
    }
    return 0;
}

TB_API int32_t tb_pty_cwd(int32_t pid, char* out, int32_t cap) {
    if (pid <= 0) return -1;
    std::string target = readLink("/proc/" + std::to_string(pid) + "/cwd");
    if (target.empty()) return -1;
    return copyOut(target, out, cap);
}

TB_API int32_t tb_pty_foreground(int32_t fd, char* out, int32_t cap) {
    pid_t pgid = tcgetpgrp(fd);
    if (pgid <= 0) return -1;
    std::string name = readFirstLine("/proc/" + std::to_string(pgid) + "/comm");
    if (name.empty()) return -1;
    return copyOut(name, out, cap);
}

TB_API int32_t tb_command_exists(const char* name) {
    return existsInPath(name ? name : "") ? 1 : 0;
}

TB_API int32_t tb_system_info(char* out, int32_t cap) {
    auto osr = parseKeyValueFile("/etc/os-release");
    if (osr.empty()) osr = parseKeyValueFile("/usr/lib/os-release");

    std::string pkg = firstFound({"apt", "apt-get", "dnf", "yum", "pacman", "zypper", "apk",
                                  "xbps-install", "emerge", "eopkg", "nix-env", "slackpkg"});
    if (pkg == "apt-get") pkg = "apt";
    if (pkg == "xbps-install") pkg = "xbps";
    if (pkg == "nix-env") pkg = "nix";

    std::string aur = firstFound({"paru", "yay", "pikaur", "trizen"});
    std::string flatpak = existsInPath("flatpak") ? "1" : "0";
    std::string snap = existsInPath("snap") ? "1" : "0";

    std::string init = "unknown";
    std::string comm1 = readFirstLine("/proc/1/comm");
    if (!comm1.empty()) init = comm1;

    std::string priv;
    if (getuid() == 0) priv = "root";
    else priv = firstFound({"sudo", "doas", "pkexec"});

    std::string shellEnv = getenv("SHELL") ? getenv("SHELL") : "";
    std::string home = getenv("HOME") ? getenv("HOME") : "";
    std::string desktop = getenv("XDG_CURRENT_DESKTOP") ? getenv("XDG_CURRENT_DESKTOP") : "";
    std::string session = getenv("XDG_SESSION_TYPE") ? getenv("XDG_SESSION_TYPE") : "";

    std::string arch = "unknown";
    {
        FILE* f = popen("uname -m 2>/dev/null", "r");
        if (f) {
            char b[64];
            if (fgets(b, sizeof(b), f)) arch = trim(b);
            pclose(f);
        }
    }

    std::string kernel = readFirstLine("/proc/sys/kernel/osrelease");

    std::ostringstream o;
    o << "id=" << osr["ID"] << "\n";
    o << "id_like=" << osr["ID_LIKE"] << "\n";
    o << "name=" << (osr.count("PRETTY_NAME") ? osr["PRETTY_NAME"] : osr["NAME"]) << "\n";
    o << "version=" << osr["VERSION_ID"] << "\n";
    o << "pkg=" << pkg << "\n";
    o << "aur=" << aur << "\n";
    o << "flatpak=" << flatpak << "\n";
    o << "snap=" << snap << "\n";
    o << "init=" << init << "\n";
    o << "priv=" << priv << "\n";
    o << "uid=" << getuid() << "\n";
    o << "shell=" << shellEnv << "\n";
    o << "home=" << home << "\n";
    o << "desktop=" << desktop << "\n";
    o << "session=" << session << "\n";
    o << "arch=" << arch << "\n";
    o << "kernel=" << kernel << "\n";
    return copyOut(o.str(), out, cap);
}
