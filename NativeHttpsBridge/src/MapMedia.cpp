#include "MapMedia.h"
#include <algorithm>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <stdexcept>
#include <string_view>
#include <vector>

// UT2004 package data is read from a private snapshot. No UObject calls from worker threads.
namespace {
using std::string;
using View = std::string_view;
namespace fs = std::filesystem;
void check(bool valid) {
    if (!valid) throw std::runtime_error("Invalid map metadata");
}

struct Reader {
    View data;
    View take(size_t n) {
        check(n <= data.size());
        auto part = data.substr(0, n);
        data.remove_prefix(n);
        return part;
    }
    unsigned byte() { return static_cast<unsigned char>(take(1)[0]); }
    unsigned word() { unsigned a = byte(); return a | (byte() << 8); }
    unsigned dword() { unsigned a = word(); return a | (word() << 16); }
    int index() {
        unsigned first = byte(), n = first & 63;
        if (first & 64) {
            for (unsigned shift = 6; shift <= 27; shift += 7) {
                unsigned b = byte();
                check(shift < 27 || b < 16);
                n |= (b & 127) << shift;
                if (!(b & 128)) break;
            }
        }
        return first & 128 ? -int(n) : int(n);
    }
    string text(size_t max) {
        int n = index();
        check(n >= -16384 && n <= 16384);
        bool wide = n < 0;
        if (wide) n = -n;
        string out;
        for (int i = 0; i < n; ++i) {
            unsigned c = wide ? word() : byte();
            if (!c || out.size() >= max) continue;
            if (c < 32 && c != 10 && c != 13) continue;
            if (c >= 0xd800 && c <= 0xdfff) c = 0xfffd;
            if (c < 128) out += char(c);
            else {
                if (c < 2048) out += char(192 | (c >> 6));
                else {
                    out += char(224 | (c >> 12));
                    out += char(128 | ((c >> 6) & 63));
                }
                out += char(128 | (c & 63));
            }
        }
        return out;
    }
};

string lower(string s) {
    for (char& c : s) if (c >= 'A' && c <= 'Z') c += 32;
    return s;
}

string quote(const string& s) {
    string out = "\"";
    for (char c : s) {
        if (c == '\n') out += "\\n";
        else if (c == '\r') out += "\\r";
        else {
            if (c == '"' || c == '\\') out += '\\';
            out += c;
        }
    }
    return out + '"';
}

string base64(View bytes) {
    const char* alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    string out;
    unsigned bits = 0, count = 0;
    for (unsigned char c : bytes) {
        bits = (bits << 8) | c;
        count += 8;
        while (count >= 6) {
            count -= 6;
            out += alphabet[(bits >> count) & 63];
        }
    }
    if (count) out += alphabet[(bits << (6-count)) & 63];
    while (out.size() % 4) out += '=';
    return out;
}

// DXT1/3/5 share their colour block. The screenshot is displayed on an opaque background.
string pixels(Reader mip, unsigned w, unsigned h, unsigned format) {
    string rgb(w*h*3, '\0');
    for (unsigned y = 0; y < h; y += 4) for (unsigned x = 0; x < w; x += 4) {
        if (format != 3) mip.take(8);
        unsigned a = mip.word(), b = mip.word(), selectors = mip.dword();
        bool three = format == 3 && a <= b;
        for (unsigned channel = 0; channel < 3; ++channel) {
            auto component = [channel](unsigned c) {
                unsigned v = channel == 0 ? c >> 11 : channel == 1 ? (c >> 5) & 63 : c & 31;
                return channel == 1 ? (v << 2) | (v >> 4) : (v << 3) | (v >> 2);
            };
            unsigned u = component(a), v = component(b);
            unsigned colors[] = {u, v, three ? (u+v)/2 : (2*u+v)/3, three ? 0 : (u+2*v)/3};
            for (unsigned i = 0; i < 16; ++i) {
                unsigned px = x+i%4, py = y+i/4;
                if (px < w && py < h) rgb[3*(py*w+px)+channel] = char(colors[(selectors >> (2*i)) & 3]);
            }
        }
    }
    return ",\"width\":" + std::to_string(w) + ",\"height\":" + std::to_string(h)
        + ",\"rgb\":\"" + base64(rgb) + "\"";
}

struct Object { int type, name; View bytes; };

struct Package {
    std::vector<string> names;
    std::vector<int> imports;
    std::vector<Object> exports;
    string author, description;
    int screenshot = 0;

    explicit Package(View bytes) {
        Reader header{bytes};
        check(header.dword() == 0x9e2a83c1);
        unsigned version = header.dword() & 65535;
        check(version >= 118 && version <= 130);
        header.dword();
        auto table = [&](unsigned& count) {
            count = header.dword();
            check(count <= 250000);
            return Reader{bytes.substr(header.dword())};
        };
        unsigned n, e, m;
        Reader nt = table(n), et = table(e), it = table(m);
        for (unsigned i = 0; i < n; ++i) {
            names.push_back(lower(nt.text(256)));
            nt.dword();
        }
        for (unsigned i = 0; i < m; ++i) {
            it.index(); it.index(); it.dword();
            imports.push_back(it.index());
        }
        for (unsigned i = 0; i < e; ++i) {
            int type = et.index();
            et.index(); et.dword();
            int name = et.index();
            et.dword();
            int size = et.index(), pos = size ? et.index() : 0;
            check(size >= 0 && pos >= 0 && size_t(pos) <= bytes.size() && size_t(size) <= bytes.size()-pos);
            exports.push_back({type, name, bytes.substr(pos, size)});
        }
    }

    bool is(const Object& o, View type) const {
        return o.type < 0 && names.at(imports.at(-o.type-1)) == type;
    }

    unsigned properties(Reader& object, bool summary) {
        unsigned format = 0;
        for (int i = 0; i < 4096; ++i) {
            const auto& key = names.at(object.index());
            if (key == "none") return format;
            unsigned info = object.byte(), type = info & 15, tag = (info >> 4) & 7;
            if (type == 10) object.index();
            static const unsigned sizes[] = {1,2,4,12,16};
            unsigned size = tag < 5 ? sizes[tag] : tag == 5 ? object.byte() : tag == 6 ? object.word() : object.dword();
            if (type == 3) continue;
            if (info & 128) {
                unsigned first = object.byte();
                if (first >= 128) object.take(first >= 192 ? 3 : 1);
            }
            Reader value{object.take(size)};
            if (summary && type == 13 && key == "author") author = value.text(250);
            if (summary && type == 13 && key == "description") description = value.text(16000);
            if (summary && type == 5 && key == "screenshot") screenshot = value.index();
            if (!summary && type == 1 && key == "format") format = value.byte();
        }
        throw std::runtime_error("Too many properties");
    }

    string texture(const Object& o) {
        Reader r{o.bytes};
        unsigned format = properties(r, false);
        if (format != 3 && format != 7 && format != 8) return {};
        int count = r.index();
        check(count >= 0 && count <= 32);
        for (int i = 0; i < count; ++i) {
            r.dword(); // lazy array end offset
            Reader mip{r.take(r.index())};
            unsigned w = r.dword(), h = r.dword();
            r.take(2);
            if (w && h && w <= 512 && h <= 512 && !mip.data.empty()) return pixels(mip,w,h,format);
        }
        return {};
    }

    string read() {
        for (const auto& o : exports) if (is(o, "levelsummary")) {
            Reader r{o.bytes};
            properties(r, true);
            break;
        }
        string out = ",\"author\":" + quote(author) + ",\"description\":" + quote(description);
        for (const char* fallback : {"", "screenshot", "mapscreenshot", "mapshot01"}) {
            for (size_t i = 0; i < exports.size(); ++i) {
                const auto& o = exports[i];
                if (*fallback ? names.at(o.name) != fallback : int(i+1) != screenshot) continue;
                if (!is(o, "texture")) continue;
                try {
                    string image = texture(o);
                    if (!image.empty()) return out + image;
                } catch (const std::exception&) { /* preserve readable summary */ }
                break;
            }
        }
        return out;
    }
};

string field(const string& body, const string& key) {
    auto at = body.find("&" + key + "=");
    check(at != string::npos);
    at += key.size()+2;
    return body.substr(at, body.find('&',at)-at);
}

string decode(const string& value) {
    string out;
    for (size_t i = 0; i < value.size(); ++i) {
        if (value[i] != '%') out += value[i];
        else {
            check(i+2 < value.size() && value.substr(i+1,2).find_first_not_of("0123456789ABCDEFabcdef") == string::npos);
            out += char(std::stoi(value.substr(i+1,2),nullptr,16));
            i += 2;
        }
    }
    return out;
}
}

std::string mapMedia(const std::string& body, const std::string& version,
                     const std::vector<std::string>& patterns) {
    string name = decode(field(body,"map")), digest = lower(decode(field(body,"md5")));
    check(!version.empty() && version.size() <= 10 && version.find_first_not_of("0123456789") == string::npos);
    check(!name.empty() && name.size() <= 200 && name.find_first_of("/\\:*?\"<>|") == string::npos);
    for (unsigned char c : name) check(c >= 32);
    check(digest.size() == 32 && digest.find_first_not_of("0123456789abcdef") == string::npos);
    auto read = [&](const fs::path& path) -> string {
        std::error_code ec;
        if (!fs::is_regular_file(fs::symlink_status(path, ec))) return {};
        auto size = fs::file_size(path, ec);
        if (ec || size < 64 || size > 256*1024*1024) return {};
        std::ifstream input(path, std::ios::binary);
        if (!input) return {};
        string bytes(size, '\0');
        if (!input.read(bytes.data(),bytes.size()).good() || input.peek() != EOF) return {};
        if (mapDigest(bytes) != digest) return {};
        return "{\"action\":\"put\",\"version\":" + version + ",\"md5\":\"" + digest + "\"" + Package(bytes).read() + "}";
    };

    // Mirror ReadMapMD5, including its legacy fallback. A same-named file in
    // an earlier directory is not sufficient evidence for this version.
    for (size_t i = 0; i <= patterns.size(); ++i) {
        string pattern = i == patterns.size() ? "../Maps/*.ut2" : decode(patterns[i]);
        std::replace(pattern.begin(), pattern.end(), '\\', '/');
        if (pattern.size() < 5 || lower(pattern.substr(pattern.size()-5)) != "*.ut2") continue;
        string prefix = pattern.substr(0, pattern.size()-5);
        if (prefix.find_first_of("*?") != string::npos || prefix.find('\0') != string::npos) continue;
        auto path = fs::u8path(prefix + name + pattern.substr(pattern.size()-4));
        auto result = read(path);
        if (!result.empty()) return result;
#ifndef _WIN32
        auto directory = path.has_parent_path() ? path.parent_path() : fs::path(".");
        auto wanted = lower(path.filename().u8string());
        std::error_code ec;
        for (fs::directory_iterator it(directory, ec), end; !ec && it != end; it.increment(ec)) {
            if (it->path() == path || lower(it->path().filename().u8string()) != wanted) continue;
            result = read(it->path());
            if (!result.empty()) return result;
        }
#endif
    }
    throw std::runtime_error("No configured map matches this version");
}
