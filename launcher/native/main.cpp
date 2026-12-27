// Windows x64 launcher worker. The two modes share no state. All input beyond
// the fixed mode is delivered by the launcher's private stdin pipe.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>
#include <wincrypt.h>
#include <tlhelp32.h>
#include <cstdio>
#include <cstring>
#include <memory>
#include <string>

using std::string;
using std::wstring;

static bool line(string &out) {
    char buffer[65536];
    if (!fgets(buffer, sizeof buffer, stdin) || !strchr(buffer, '\n')) return false;
    out.assign(buffer, strcspn(buffer, "\r\n"));
    SecureZeroMemory(buffer, sizeof buffer);
    return true;
}

static void reply(const string &result) {
    puts(result.c_str());
    fflush(stdout);
}

static string hex(const BYTE *bytes) {
    const char digits[] = "0123456789abcdef";
    string result;
    for (int i = 0; i < 32; ++i) {
        result += digits[bytes[i] >> 4];
        result += digits[bytes[i] & 15];
    }
    return result;
}

static bool decode(const string &data, BYTE *dest, DWORD &size) {
    return !data.empty() && CryptStringToBinaryA(data.c_str(), DWORD(data.size()),
        CRYPT_STRING_BASE64 | CRYPT_STRING_STRICT, dest, &size, nullptr, nullptr);
}

struct Credentials {
    BYTE data[8192]{};
    DATA_BLOB transformed{};
    ~Credentials() {
        SecureZeroMemory(data, sizeof data);
        if (transformed.pbData) {
            SecureZeroMemory(transformed.pbData, transformed.cbData);
            LocalFree(transformed.pbData);
        }
    }
};

static string login() {
    string request;
    if (!line(request)) return "failed";
    const auto first = request.find('|');
    const auto second = request.find('|', first + 1);
    const auto third = request.find('|', second + 1);
    if (first == string::npos || second == string::npos || third == string::npos ||
        request.substr(first + 1, second - first - 1) != "600000") return "failed";
    const string mode = request.substr(0, first);
    BYTE salt[32], key[32];
    DWORD size = sizeof salt;
    if (!decode(request.substr(second + 1, third - second - 1), salt, size) || size != sizeof salt)
        return "failed";
    Credentials storage;
    DATA_BLOB password{sizeof storage.data, storage.data};
    if (!decode(request.substr(third + 1), password.pbData, password.cbData)) return "failed";
    SecureZeroMemory(request.data(), request.size());
    BYTE bytes[] = "FTL.Launcher.RememberedAccount.v1";
    DATA_BLOB entropy{sizeof bytes - 1, bytes};
    string protected64;
    if (mode == "restore") {
        if (!CryptUnprotectData(&password, nullptr, &entropy, nullptr, nullptr,
                                CRYPTPROTECT_UI_FORBIDDEN, &storage.transformed)) return "failed";
        password = storage.transformed;
    } else if (mode == "save") {
        if (!CryptProtectData(&password, nullptr, &entropy, nullptr, nullptr,
                              CRYPTPROTECT_UI_FORBIDDEN, &storage.transformed)) return "failed";
        char output[8192];
        size = sizeof output;
        if (!CryptBinaryToStringA(storage.transformed.pbData, storage.transformed.cbData,
                                  CRYPT_STRING_BASE64 | CRYPT_STRING_NOCRLF, output, &size)) return "failed";
        protected64 = output;
    } else if (mode != "verify") return "failed";

    if (!password.cbData || password.cbData > 512 ||
        !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (char *)password.pbData,
                             int(password.cbData), nullptr, 0)) return "failed";
    int characters = 0;
    for (DWORD i = 0; i < password.cbData; ++i)
        if ((password.pbData[i] & 0xc0) != 0x80) ++characters;
    if (characters > 128) return "failed";
    BCRYPT_ALG_HANDLE alg{};
    if (BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, nullptr, BCRYPT_ALG_HANDLE_HMAC_FLAG))
        return "failed";
    const auto status = BCryptDeriveKeyPBKDF2(alg, password.pbData, password.cbData, salt,
                                              sizeof salt, 600000, key, sizeof key, 0);
    BCryptCloseAlgorithmProvider(alg, 0);
    if (status) return "failed";
    const string result = "key|" + hex(key) + "|" + protected64;
    SecureZeroMemory(key, sizeof key);
    return result;
}

static int supervise();

int main(int argc, char **argv) {
    if (argc != 2) return 1;
    if (!strcmp(argv[1], "launch")) return supervise();
    if (strcmp(argv[1], "login")) return 1;
    reply(login());
    string ack;
    return line(ack) && ack == "done" ? 0 : 1;
}

struct Handle {
    HANDLE h = INVALID_HANDLE_VALUE;
    Handle() = default;
    Handle(const Handle &) = delete;
    Handle &operator=(const Handle &) = delete;
    void close() {
        if (h != INVALID_HANDLE_VALUE) CloseHandle(h);
        h = INVALID_HANDLE_VALUE;
    }
    ~Handle() { close(); }
};

// Keep the read handles until CreateProcessW succeeds. An idle verified job
// is single use and cannot survive replacement of the EXE or separate pack.
static bool digest(const wstring &path, Handle &file, string &answer) {
    file.h = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr,
                         OPEN_EXISTING, FILE_FLAG_SEQUENTIAL_SCAN, nullptr);
    if (file.h == INVALID_HANDLE_VALUE) return false;
    BCRYPT_ALG_HANDLE alg{};
    BCRYPT_HASH_HANDLE hash{};
    BYTE sum[32];
    if (BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, nullptr, 0)) return false;
    bool ok = !BCryptCreateHash(alg, &hash, nullptr, 0, nullptr, 0, 0);
    constexpr DWORD chunk = 1 << 20;
    std::unique_ptr<BYTE[]> buffer(new BYTE[chunk]);
    while (ok) {
        DWORD count = 0;
        ok = ReadFile(file.h, buffer.get(), chunk, &count, nullptr);
        if (!ok || !count) break;
        ok = !BCryptHashData(hash, buffer.get(), count, 0);
    }
    if (ok) ok = !BCryptFinishHash(hash, sum, sizeof sum, 0);
    if (hash) BCryptDestroyHash(hash);
    BCryptCloseAlgorithmProvider(alg, 0);
    if (ok) answer += "|" + hex(sum);
    return ok;
}

static bool field(wstring &value) {
    string encoded;
    if (!line(encoded)) return false;
    if (encoded.empty()) return true;
    value.resize(32768);
    DWORD size = DWORD(value.size() * sizeof(wchar_t));
    if (!decode(encoded, reinterpret_cast<BYTE *>(value.data()), size) || size % 2) return false;
    value.resize(size / 2);
    return value.find(L'\0') == wstring::npos;
}

static void record(const wstring &path, const string &json) {
    Handle file;
    file.h = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, 0, nullptr);
    DWORD written;
    if (file.h != INVALID_HANDLE_VALUE)
        WriteFile(file.h, json.data(), DWORD(json.size()), &written, nullptr);
}

static string read_report(const wstring &path, const FILETIME *since = nullptr) {
    Handle file;
    file.h = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE,
                         nullptr, OPEN_EXISTING, 0, nullptr);
    if (file.h == INVALID_HANDLE_VALUE) return {};
    FILETIME modified;
    if (since && (!GetFileTime(file.h, nullptr, nullptr, &modified) ||
                  CompareFileTime(&modified, since) < 0)) return {};
    string content(65536, '\0');
    DWORD count = 0;
    if (!ReadFile(file.h, content.data(), DWORD(content.size()), &count, nullptr)) return {};
    content.resize(count);
    return content;
}

// Only consult a shared legacy log when no other instance can own it.
static bool exclusive(const wstring &name, DWORD pid) {
    Handle processes;
    processes.h = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    PROCESSENTRY32W entry{};
    entry.dwSize = sizeof entry;
    if (!Process32FirstW(processes.h, &entry)) return false;
    bool found = !pid;
    do {
        if (_wcsicmp(entry.szExeFile, name.c_str())) continue;
        if (!pid || entry.th32ProcessID != pid) return false;
        found = true;
    } while (Process32NextW(processes.h, &entry));
    return found && GetLastError() == ERROR_NO_MORE_FILES;
}

static int supervise() {
    wstring exe, pack, args, session, log;
    string flags, answer = "sha256", approval;
    if (!field(exe) || !field(pack) || !field(args) || !field(session) || !field(log) ||
        !line(flags) || flags.size() != 2 || exe.empty() || session.empty()) return 1;
    const auto slash = exe.rfind(L'\\');
    if (slash == wstring::npos || exe.find(L'"') != wstring::npos) return 1;
    const wstring name = exe.substr(slash + 1);
    Handle image, data;
    if (!digest(exe, image, answer) || (!pack.empty() && !digest(pack, data, answer))) {
        reply("unavailable");
        return 1;
    }
    reply(answer);
    if (!line(approval)) return 1;
    if (approval == "verified-continue") args += L" -- --ecs-continue-last";
    else if (approval != "verified") return 1;

    const auto fail = [&]() {
        record(session + L".ended", "{\"cancelled\":false,\"error\":\"Windows " +
               std::to_string(GetLastError()) + "\"}");
        return 1;
    };
    const auto health = session + L".health";
    const auto output = session + L".stdout";
    const auto cancel = session + L".cancel";
    const bool headless = flags[0] == '1';
    if (!SetEnvironmentVariableW(L"NR_CUDA_MODE", L"off") ||
        !SetEnvironmentVariableW(L"FTL_DM_ONCE", L"") ||
        !SetEnvironmentVariableW(L"ECS_APARTMENTS", flags[1] == '1' ? L"1" : L"0") ||
        !SetEnvironmentVariableW(L"NR_GAME_STARTUP_REPORT", health.c_str())) return fail();
    STARTUPINFOW si{};
    si.cb = sizeof si;
    si.dwFlags = STARTF_USESHOWWINDOW;
    si.wShowWindow = SW_SHOWNORMAL;
    Handle input, out, err;
    if (headless) {
        // Never pass the private approval pipe to the game.
        SetHandleInformation(GetStdHandle(STD_INPUT_HANDLE), HANDLE_FLAG_INHERIT, 0);
        SetHandleInformation(GetStdHandle(STD_OUTPUT_HANDLE), HANDLE_FLAG_INHERIT, 0);
        SetHandleInformation(GetStdHandle(STD_ERROR_HANDLE), HANDLE_FLAG_INHERIT, 0);
        SECURITY_ATTRIBUTES sa{sizeof sa, nullptr, TRUE};
        input.h = CreateFileW(L"NUL", GENERIC_READ, FILE_SHARE_READ, &sa, OPEN_EXISTING, 0, nullptr);
        out.h = CreateFileW(output.c_str(), GENERIC_WRITE, FILE_SHARE_READ, &sa, CREATE_ALWAYS, 0, nullptr);
        err.h = CreateFileW((session + L".stderr").c_str(), GENERIC_WRITE, FILE_SHARE_READ, &sa, CREATE_ALWAYS, 0, nullptr);
        if (input.h == INVALID_HANDLE_VALUE || out.h == INVALID_HANDLE_VALUE ||
            err.h == INVALID_HANDLE_VALUE) return fail();
        si.dwFlags |= STARTF_USESTDHANDLES;
        si.hStdInput = input.h;
        si.hStdOutput = out.h;
        si.hStdError = err.h;
    }
    PROCESS_INFORMATION process{};
    auto cmd = L"\"" + exe + L"\" " + args;
    const bool single = exclusive(name, 0);
    FILETIME since;
    GetSystemTimeAsFileTime(&since);
    if (!CreateProcessW(exe.c_str(), cmd.data(), nullptr, nullptr, headless,
                        headless ? CREATE_NO_WINDOW : 0, nullptr, exe.substr(0, slash).c_str(),
                        &si, &process)) return fail();
    CloseHandle(process.hThread);
    Handle child;
    child.h = process.hProcess;
    image.close();
    data.close();
    input.close();
    out.close();
    err.close();
    const auto pid = std::to_string(process.dwProcessId);
    record(session + L".started", "{\"pid\":" + pid + "}");
    const auto start = GetTickCount64();
    ULONGLONG fallback = 250;
    bool ready = false, cancelled = false;
    while (WaitForSingleObject(child.h, 0) == WAIT_TIMEOUT) {
        const auto elapsed = GetTickCount64() - start;
        const bool stop = DeleteFileW(cancel.c_str()) != 0;
        if (!ready) {
            string source;
            const auto report = read_report(health);
            if (report.find("PID: " + pid + "\n") == 0 &&
                report.find("\nStage: Menu ready\n") != string::npos) source = "session-health";
            else if (stop || elapsed >= fallback) {
                fallback = elapsed + 250;
                if (headless && read_report(output).find("MENU READY:") != string::npos)
                    source = "stdout";
                else if (single) {
                    if (read_report(log, &since).find("MENU READY:") != string::npos)
                        source = "game-log";
                    else if (const auto app = _wgetenv(L"APPDATA")) {
                        const auto base = wstring(app) + L"\\Godot\\app_userdata\\";
                        for (const auto dir : {L"From FACEIT to Legend", L"NEXT ROUND"}) {
                            if (read_report(base + dir + L"\\logs\\startup-health.txt", &since)
                                .find("Stage: Menu ready") != string::npos) {
                                source = "legacy-health";
                                break;
                            }
                        }
                    }
                    if (!source.empty() && !exclusive(name, process.dwProcessId)) source.clear();
                }
            }
            if (!source.empty()) {
                ready = true;
                record(session + L".ready", "{\"pid\":" + pid + ",\"source\":\"" + source + "\"}");
            }
        }
        if (stop) {
            if (ready) record(session + L".reply", "{\"ready\":true}");
            else if (TerminateProcess(child.h, 1)) { cancelled = true; break; }
            else record(session + L".reply", "{\"error\":\"Windows " + std::to_string(GetLastError()) + "\"}");
        }
        const DWORD interval = ready || elapsed > 15000 ? 250 : (elapsed < 2000 ? 20 : 60);
        if (WaitForSingleObject(child.h, interval) != WAIT_TIMEOUT) break;
    }
    WaitForSingleObject(child.h, INFINITE);
    DWORD code;
    if (!GetExitCodeProcess(child.h, &code)) return fail();
    record(session + L".ended", "{\"code\":" + std::to_string(int(code)) +
           ",\"cancelled\":" + (cancelled ? "true}" : "false}"));
    return 0;
}
