#include "HttpsClientC.h"
#include "HttpsClient.h"

#include <cstring>
#include <cstdlib>

namespace {
HttpsClient& client() {
    static HttpsClient instance;
    return instance;
}
}

int bt_https_begin(const char* url, const char* body, const char* key) {
    try { return client().begin(url, body, key); }
    catch (...) { return 0; }
}

void bt_https_poll(int handle, char* output, int capacity) {
    if (!output || capacity < 1) return;
    const char* fallback = "error|HTTPS request failed.";
    try {
        std::string result = client().poll(handle);
        if (result.size() < static_cast<size_t>(capacity)) {
            std::memcpy(output, result.c_str(), result.size() + 1);
            return;
        }
    } catch (...) {}
    size_t i = 0;
    while (fallback[i] && i + 1 < static_cast<size_t>(capacity)) {
        output[i] = fallback[i];
        ++i;
    }
    output[i] = 0;
}

void bt_https_cancel(int handle) {
    try { client().cancel(handle); } catch (...) {}
}

unsigned short* bt_https_poll_wide(int handle) {
    char reply[2100];
    bt_https_poll(handle, reply, sizeof(reply));
    const size_t count = std::strlen(reply) + 1;
    auto* wide = static_cast<unsigned short*>(std::malloc(count * sizeof(unsigned short)));
    if (!wide) return nullptr;
    for (size_t i = 0; i < count; ++i) wide[i] = static_cast<unsigned char>(reply[i]);
    return wide;
}

void bt_https_free_wide(unsigned short* value) {
    std::free(value);
}
