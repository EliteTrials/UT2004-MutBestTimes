#include "GhostSync.h"
#include "MapMedia.h"
#include <algorithm>
#include <filesystem>
#include <fstream>
#include <stdexcept>
#include <vector>
#if defined(_WIN32)
#define NOMINMAX
#include <windows.h>
#include <bcrypt.h>
#else
#include <dlfcn.h>
#endif

namespace {
namespace fs = std::filesystem;
constexpr size_t Chunk = 524288;
constexpr size_t MaxFile = 64 * 1024 * 1024;
const fs::path Saves = "../Saves";
const std::string Hex = "0123456789abcdef";

std::string hex(const std::string& value) {
    std::string out;
    for (unsigned char c : value) {
        out += Hex[c >> 4];
        out += Hex[c & 15];
    }
    return out;
}

void require(bool ok, const char* message) {
    if (!ok) throw std::runtime_error(message);
}

std::string unhex(const std::string& value) {
    require(value.size() <= 510 && value.size() % 2 == 0 &&
            value.find_first_not_of(Hex) == std::string::npos, "Invalid filename encoding");
    std::string result;
    for (size_t i = 0; i < value.size(); i += 2)
        result += static_cast<char>(16 * Hex.find(value[i]) + Hex.find(value[i+1]));
    return result;
}

bool ghostName(std::string name) {
    if (name.size() <= 7 || name.size() > 255 || name.find_first_of("/\\:*?\"<>|") != std::string::npos) return false;
    for (char& c : name) {
        if (c < 32 || c > 126) return false;
        if (c >= 'A' && c <= 'Z') c += 'a' - 'A';
    }
    return (name.rfind("btghost_", 0) == 0 || name.rfind("bt_", 0) == 0)
        && name.substr(name.size()-4) == ".uvx";
}

size_t number(const std::string& value) {
    require(!value.empty() && value.size() <= 10 && value.find_first_not_of("0123456789") == std::string::npos,
            "Invalid ghost transfer number");
    return std::stoul(value);
}

// One bounded snapshot per worker. Hash and transfer exactly the same bytes even if a PB changes.
std::string readFile(const fs::path& path) {
    require(fs::is_regular_file(fs::symlink_status(path)), "Not a regular save file");
    auto size = fs::file_size(path);
    if (size < 64 || size > MaxFile) throw std::invalid_argument("Unsupported ghost size");
    std::ifstream input(path, std::ios::binary);
    std::string bytes(static_cast<size_t>(size), '\0');
    require(input.read(bytes.data(), bytes.size()).good() && input.peek() == EOF, "Ghost changed during read");
    if (bytes.compare(0, 4, "\xc1\x83\x2a\x9e") != 0)
        throw std::invalid_argument("Invalid package signature");
    return bytes;
}

std::string digestHex(const std::string& bytes, bool md5) {
    std::string digest(md5 ? 16 : 32, '\0');
    auto in = reinterpret_cast<const unsigned char*>(bytes.data());
    auto out = reinterpret_cast<unsigned char*>(digest.data());
#if defined(_WIN32)
    BCRYPT_ALG_HANDLE alg = nullptr;
    require(BCryptOpenAlgorithmProvider(&alg, md5 ? BCRYPT_MD5_ALGORITHM : BCRYPT_SHA256_ALGORITHM, nullptr, 0) == 0, "Digest unavailable");
    BCRYPT_HASH_HANDLE handle = nullptr;
    auto status = BCryptCreateHash(alg, &handle, nullptr, 0, nullptr, 0, 0);
    if (!status) status = BCryptHashData(handle, const_cast<PUCHAR>(in), static_cast<ULONG>(bytes.size()), 0);
    if (!status) status = BCryptFinishHash(handle, out, static_cast<ULONG>(digest.size()), 0);
    if (handle) BCryptDestroyHash(handle);
    BCryptCloseAlgorithmProvider(alg, 0);
    require(status == 0, "Hash failed");
#else
    using Hash = unsigned char* (*)(const unsigned char*, size_t, unsigned char*);
    static auto lib = [] {
        void* lib = dlopen("libcrypto.so.3", RTLD_LOCAL | RTLD_NOW);
        if (!lib) lib = dlopen("libcrypto.so.1.1", RTLD_LOCAL | RTLD_NOW);
        return lib;
    }();
    auto hash = lib ? reinterpret_cast<Hash>(dlsym(lib, md5 ? "MD5" : "SHA256")) : nullptr;
    require(hash && hash(in, bytes.size(), out), "Digest unavailable in libcrypto");
#endif
    return hex(digest);
}

std::string sha256(const std::string& bytes) { return digestHex(bytes, false); }

void uploadFile(const fs::path& path, const GhostPost& post, const std::string& name, const std::string& event = "") {
    auto bytes = readFile(path);
    if (bytes.find("BTGhostData") == std::string::npos && bytes.find("BTServer_GhostData") == std::string::npos)
        throw std::invalid_argument("Missing ghost class");
    auto descriptor = "|" + hex(name) + "|" + sha256(bytes) + "|" + std::to_string(bytes.size()) + "|";
    const auto suffix = event.empty() ? "" : "|" + event;
    auto reply = post("probe" + descriptor + "0" + suffix, "");
    size_t previous = 0;
    while (reply != "stored") {
        require(reply.rfind("offset|", 0) == 0, "Unexpected upload response");
        size_t offset = number(reply.substr(7));
        require(offset >= previous && offset < bytes.size() && offset % Chunk == 0, "Invalid resume offset");
        previous = offset + Chunk;
        reply = post("put" + descriptor + std::to_string(offset) + suffix, bytes.substr(offset, Chunk));
    }
}

std::vector<std::string> manifestFields(const std::string& reply) {
    require(reply.size() <= 700, "Invalid manifest length");
    std::vector<std::string> fields;
    size_t start = 0;
    for (size_t i = 0; i <= reply.size(); ++i) {
        if (i == reply.size() || reply[i] == '|') {
            fields.push_back(reply.substr(start, i-start));
            start = i+1;
        }
    }
    return fields;
}

bool downloadFile(const std::vector<std::string>& fields, const GhostPost& post, const std::string& previous = "") {
    auto name = unhex(fields[2]);
    auto size = number(fields[3]);
    const auto& digest = fields[4];
    require(ghostName(name) && size >= 64 && size <= MaxFile && digest.size() == 64
            && digest.find_first_not_of(Hex) == std::string::npos, "Invalid download descriptor");
    auto path = Saves / name;
    if (previous.empty() && fs::symlink_status(path).type() != fs::file_type::not_found) return false;
    auto part = Saves / (".bt-" + digest + ".part");
    auto state = fs::symlink_status(part);
    require(state.type() == fs::file_type::not_found ||
        (fs::is_regular_file(state) && fs::hard_link_count(part) == 1), "Unsafe partial file");
    size_t offset = fs::exists(state) ? static_cast<size_t>(fs::file_size(part)) : 0;
    if (offset > size || (offset < size && offset % Chunk)) {
        fs::remove(part);
        offset = 0;
    }
    while (offset < size) {
        auto bytes = post("get|" + fields[1] + "|" + std::to_string(offset), "");
        require(bytes.size() == std::min(Chunk, size - offset), "Incomplete ghost chunk");
        std::ofstream output(part, std::ios::binary | std::ios::app);
        output.write(bytes.data(), bytes.size());
        output.close();
        require(output.good(), "Cannot write ghost");
        offset += bytes.size();
    }
    bool valid = false;
    try { valid = sha256(readFile(part)) == digest; }
    catch (const std::invalid_argument&) {}
    if (!valid) {
        fs::remove(part);
        throw std::runtime_error("Ghost checksum mismatch");
    }
    if (!previous.empty()) {
        // The archived snapshot was verified as slower. A new local save wins the race.
        if (!fs::is_regular_file(fs::symlink_status(path)) || fs::hard_link_count(path) != 1
            || sha256(readFile(path)) != previous) {
            fs::remove(part);
            return false;
        }
        fs::rename(part, path);
        return true;
    }
    // Atomic no-replace publication, including when a new PB was saved during transfer.
    fs::create_hard_link(part, path);
    fs::remove(part);
    return true;
}
}

std::string syncGhosts(bool upload, const GhostPost& post, const std::atomic<bool>& cancelled,
                       std::atomic<int>& completed, std::atomic<int>& skipped) {
    std::string current;
    try {
        if (upload) {
            for (const auto& entry : fs::directory_iterator(Saves)) {
                if (cancelled) return "cancelled";
                current = entry.path().filename().u8string();
                if (!ghostName(current) || !fs::is_regular_file(entry.symlink_status())) continue;
                try {
                    uploadFile(entry.path(), post, current);
                    ++completed;
                } catch (const std::invalid_argument&) {
                    // The server rejected an individual package. Continue preserving other files.
                    ++skipped;
                }
            }
        } else {
            std::string cursor = "0";
            while (!cancelled) {
                auto reply = post("next|" + cursor, "");
                if (reply == "end") break;
                auto fields = manifestFields(reply);
                require(fields.size() == 5 && fields[0] == "file" && number(fields[1]) > 0 &&
                    (cursor == "0" || number(fields[1]) < number(cursor)), "Invalid ghost manifest");
                cursor = fields[1];
                current = "package " + cursor;
                if (downloadFile(fields, post)) ++completed;
                else ++skipped;
            }
        }
        return "complete|" + std::to_string(completed.load()) + "|" + std::to_string(skipped.load());
    } catch (const std::exception& e) {
        return "error|" + current + " " + e.what();
    }
}

namespace {
struct Snapshot {
    std::string event, name;
    fs::path path;
    explicit Snapshot(const std::string& command) {
        const auto start = command.find('|') + 1;
        const auto end = command.find('|', start);
        require(start && end != std::string::npos, "Missing ghost identity");
        event = command.substr(start, end - start);
        name = command.substr(end + 1);
        require(ghostName(name) && event.size() >= 32 && event.size() <= 160 &&
                event.find_first_not_of("0123456789abcdefABCDEF:.-") == std::string::npos, "Invalid ghost identity");
        auto token = event;
        std::replace(token.begin(), token.end(), ':', '_');
        path = Saves / (".bt-run-" + token + ".pending");
    }
};
}

bool stageGhost(const std::string& command) {
    // Capture before the next SavePackage replaces this name. UT writes a temporary
    // package then moves it into place, so an existing link keeps the previous bytes.
    try {
        Snapshot file(command);
        auto source = Saves / file.name;
        if (!fs::is_regular_file(fs::symlink_status(source)) || fs::file_size(source) > MaxFile) return false;
        std::error_code ec;
        fs::create_hard_link(source, file.path, ec);
        if (!ec) return true;
        return fs::copy_file(source, file.path, fs::copy_options::none, ec);
    } catch (...) { return false; }
}

std::string sendGhost(const std::string& command, const GhostPost& post) {
    try {
        Snapshot file(command);
        if (!fs::is_regular_file(fs::symlink_status(file.path))) return "missing";
        uploadFile(file.path, post, file.name, file.event);
        fs::remove(file.path);
        return "stored";
    } catch (const std::invalid_argument&) {
        return "rejected";
    } catch (const std::exception& e) {
        return std::string("error|") + e.what();
    }
}

std::string restoreBest(const std::string& command, const GhostPost& post) {
    try {
        auto sep = command.find('|', 8);
        require(sep != std::string::npos, "Missing restore identity");
        auto history = command.substr(8, sep - 8);
        auto name = command.substr(sep + 1);
        const bool archive = name.size() > 8 && name.compare(name.size()-8, 8, "|archive") == 0;
        if (archive) name.resize(name.size()-8);
        require(number(history) > 0 && ghostName(name), "Invalid restore identity");
        auto reply = post("best|" + history, "");
        if (reply == "absent") return "absent";
        auto fields = manifestFields(reply);
        require(fields.size() == 5 && fields[0] == "file" && number(fields[1]) > 0, "Invalid ghost manifest");
        // Use the local package naming convention, including compact IDs and renamed boards.
        fields[2] = hex(name);
        if (downloadFile(fields, post)) return "restored";
        auto path = Saves / name;
        if (!fs::is_regular_file(fs::symlink_status(path))) return "conflict";
        const auto previous = sha256(readFile(path));
        if (previous == fields[4]) return "present";
        if (fs::hard_link_count(path) != 1) return "conflict";
        const auto compare = "compare|" + history + "|" + previous;
        auto verdict = post(compare, "");
        if (verdict == "unknown" && archive) {
            uploadFile(path, post, name);
            verdict = post(compare, "");
        }
        if (verdict != "replace|" + fields[4]) return "conflict";
        return downloadFile(fields, post, previous) ? "restored" : "conflict";
    } catch (const std::invalid_argument&) {
        return "conflict";
    } catch (const std::exception& e) {
        return std::string("error|") + e.what();
    }
}

std::string mapDigest(const std::string& bytes) { return digestHex(bytes, true); }
