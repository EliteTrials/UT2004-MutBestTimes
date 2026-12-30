#include "HttpsClient.h"
#include "HttpsClientC.h"

#include <chrono>
#include <filesystem>
#include <cstdlib>
#include <iostream>
#include <string>
#include <thread>

static std::string waitFor(HttpsClient& client, int handle) {
    std::string result;
    for (int i = 0; i < 1200 && (result = client.poll(handle)) == "pending"; ++i)
        std::this_thread::sleep_for(std::chrono::milliseconds(10));
    return result;
}

int main(int argc, char** argv) {
    HttpsClient client;
    const std::string key(64, 'a');
    const std::string url = "https://127.0.0.1:1/besttimes/discord/game/challenge";
    if (argc == 3) {
        std::string base = argv[1], mode = argv[2];
        if (mode == "media") {
            std::string body = "kind=map_version&map=STR-Fixture&md5=";
            body += std::getenv("BT_FIXTURE_MD5");
            client.begin("local:map-path", "", "");
            client.begin("local:map-path", "..%2fMissing%2f%2a.ut2", "");
            client.begin("local:map-path", "..%2fWrong%2f%2a.ut2", "");
            client.begin("local:map-path", "..%5cCustom%20Maps%5c%2a.UT2", "");
            if (waitFor(client, client.begin(base + "/record", body, key)) != "http|200|stored") return 12;
            for (int i = 0; i < 500; ++i) {
                if (std::filesystem::exists("received")) return 0;
                std::this_thread::sleep_for(std::chrono::milliseconds(10));
            }
            return 13;
        }
        if (mode == "untrusted")
            return waitFor(client, client.begin(base + "/challenge", "", key)) ==
                "error|TLS certificate verification failed." ? 0 : 6;
        if (waitFor(client, client.begin(base + "/challenge", "guid=abc", key)) !=
            "http|200|created|test") return 7;
        if (waitFor(client, client.begin(base + "/status", "", key)) !=
            "http|401|error|Unauthorized.") return 8;
        if (waitFor(client, client.begin(base + "/cancel", "", key)) !=
            "http|302|redirect") return 9;
        char reply[64];
        int handle = bt_https_begin((base + "/confirm").c_str(), "", key.c_str());
        if (!handle) return 10;
        for (int i = 0; i < 1200; ++i) {
            bt_https_poll(handle, reply, sizeof(reply));
            if (std::string(reply) != "pending") break;
            std::this_thread::sleep_for(std::chrono::milliseconds(10));
        }
        return std::string(reply) == "http|200|confirmed" ? 0 : 11;
    }
    if (client.begin("http://127.0.0.1/besttimes/discord/game/challenge", "", key) ||
        client.begin("http://127.0.0.1:8765/besttimes/discord/game/record", "", key) ||
        client.begin("http://127.0.0.1.evil:8765/besttimes/discord/game/ghost", "download", key) ||
        client.begin("http://127.0.0.1:65536/besttimes/discord/game/ghost", "download", key) ||
        client.begin("http://127.0.0.1:8765/besttimes/discord/game/ghost?x=1", "download", key) ||
        client.begin("https://user@localhost/besttimes/discord/game/challenge", "", key) ||
        client.begin(url + "?x=1", "", key) ||
        client.begin(url, "", "bad") ||
        client.begin(url, "bad\r\nheader", key) ||
        client.poll(0) != "error|Invalid request handle.") return 1;
    int local = client.begin("http://127.0.0.1:1/besttimes/discord/game/ghost", "download", key);
    if (!local) return 14;
    client.cancel(local);
    int alternate = client.begin("https://127.0.0.1:1/custom/api/restore", "guid=abc", key);
    if (!alternate) return 15;
    client.cancel(alternate);
    if (client.begin("http://127.0.0.1:1/custom/api/record", "", key) ||
        client.begin("https://localhost/custom/../restore", "", key) ||
        client.begin("https://localhost/custom/%2e%2e/restore", "", key) ||
        client.begin("https://localhost/custom/restore?x=1", "", key)) return 16;
    // A cancelled ghost job can still be shutting down on its worker thread.
    local = 0;
    for (int i = 0; i < 100 && !local; ++i) {
        local = client.begin("http://127.0.0.1:1/custom/api/ghost", "download", key);
        if (!local) std::this_thread::sleep_for(std::chrono::milliseconds(10));
    }
    if (!local) return 17;
    client.cancel(local);
    int handle = client.begin(url, "guid=abc", key);
    if (!handle) return 2;
    std::string result = waitFor(client, handle);
    if (result.compare(0, 6, "error|") != 0) return 3;
    handle = client.begin(url, "", key);
    if (!handle) return 4;
    client.cancel(handle);
    if (client.poll(handle) != "error|Invalid request handle.") return 5;
    std::cout << "HTTPS client validation passed\n";
}
