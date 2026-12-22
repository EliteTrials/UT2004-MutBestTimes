#include "HttpsClient.h"
#include "GhostSync.h"
#include "MapMedia.h"
#include <condition_variable>
#include <cstdio>
#include <deque>
#include <mutex>
#include <stdexcept>

#include <curl/curl.h>
#include <atomic>
#include <cctype>
#include <cstdlib>
#include <limits>
#include <map>
#include <thread>

namespace {
constexpr size_t MaxBody = 2048;
constexpr size_t MaxReply = 2048;
constexpr size_t MaxJobs = 32;

// Only the ghost endpoint may use cleartext, and only on a numeric loopback port.
bool localGhostUrl(const std::string& url) {
    const std::string prefix = "http://127.0.0.1:";
    const std::string path = "/besttimes/discord/game/ghost";
    if (url.compare(0, prefix.size(), prefix) != 0) return false;
    const auto slash = url.find('/', prefix.size());
    if (slash == std::string::npos || url.substr(slash) != path) return false;
    const auto port = url.substr(prefix.size(), slash - prefix.size());
    if (port.empty() || port.size() > 5) return false;
    unsigned value = 0;
    for (unsigned char c : port) {
        if (c < '0' || c > '9') return false;
        value = value * 10 + c - '0';
    }
    return value >= 1 && value <= 65535;
}

bool validRequest(const std::string& url, const std::string& body, const std::string& key) {
    const bool local = localGhostUrl(url);
    if (url.size() > 512 || (!local && url.compare(0, 8, "https://") != 0) ||
        body.size() > MaxBody || key.size() != 64) return false;
    for (unsigned char c : key) if (!std::isxdigit(c)) return false;
    for (unsigned char c : body) if (c < 32 || c > 126) return false;
    if (local) return body == "upload" || body == "download" || body.rfind("stage|", 0) == 0
        || body.rfind("send|", 0) == 0 || body.rfind("restore|", 0) == 0;
    const size_t slash = url.find('/', 8);
    if (slash == std::string::npos || slash == 8) return false;
    for (size_t i = 8; i < slash; ++i) {
        unsigned char c = url[i];
        if (!std::isalnum(c) && c != '.' && c != '-' && c != ':') return false;
    }
    const std::string path = url.substr(slash);
    const std::string prefix = "/besttimes/discord/game/";
    if (path.compare(0, prefix.size(), prefix) != 0) return false;
    const std::string op = path.substr(prefix.size());
    return op == "challenge" || op == "redeem" || op == "restore" ||
        op == "cancel" || op == "status" || op == "confirm" || op == "record" || op == "identity" ||
        (op == "ghost" && (body == "upload" || body == "download" ||
          body.rfind("stage|", 0) == 0 || body.rfind("send|", 0) == 0 || body.rfind("restore|", 0) == 0));
}

struct Job {
    std::atomic<bool> cancelled{false};
    std::atomic<bool> done{false};
    bool ghost = false;
    std::atomic<int> completed{0}, skipped{0};
    std::thread worker;
    std::string result;
    std::string response;
    ~Job() { if (worker.joinable()) worker.join(); }
};

size_t receive(char* data, size_t size, size_t count, void* context) {
    Job& job = *static_cast<Job*>(context);
    if (size && count > std::numeric_limits<size_t>::max() / size) return 0;
    size_t bytes = size * count;
    if (job.cancelled.load() || bytes > (job.ghost ? 524288 : MaxReply) - job.response.size()) return 0;
    try { job.response.append(data, bytes); }
    catch (...) { return 0; }
    return bytes;
}

int progress(void* context, curl_off_t, curl_off_t, curl_off_t, curl_off_t) {
    return static_cast<Job*>(context)->cancelled.load() ? 1 : 0;
}

bool initCurl() {
    static const bool ready = curl_global_init(CURL_GLOBAL_DEFAULT) == CURLE_OK;
    return ready;
}

const char* requestError(CURLcode code) {
    switch (code) {
    case CURLE_PEER_FAILED_VERIFICATION: return "error|TLS certificate verification failed.";
    case CURLE_SSL_CONNECT_ERROR: return "error|TLS connection failed.";
    case CURLE_COULDNT_RESOLVE_HOST: return "error|DNS lookup failed.";
    case CURLE_COULDNT_CONNECT: return "error|HTTPS connection failed.";
    case CURLE_OPERATION_TIMEDOUT: return "error|HTTPS request timed out.";
    default: return "error|HTTPS request failed.";
    }
}

long perform(Job& job, const std::string& url, const std::string& body, const std::string& key,
             const std::string& command = "") {
    long status = 0;
    job.response.clear();
    job.result = "error|HTTPS request failed.";
    CURL* curl = curl_easy_init();
    curl_slist* headers = nullptr;
    if (curl) {
        std::string auth = "Authorization: Bearer " + key;
        headers = curl_slist_append(nullptr, auth.c_str());
        curl_slist* next = headers ? curl_slist_append(headers, (job.ghost || command == "media") ? "Content-Type: application/octet-stream" : "Content-Type: application/x-www-form-urlencoded") : nullptr;
        if (next) headers = next;
        if (job.ghost && next) {
            next = curl_slist_append(headers, ("X-BT-Ghost: " + command).c_str());
            if (next) headers = next;
        }
        // Check every option so an unsupported security option fails closed.
        bool ok = headers && next;
#define SETOPT(option, value) do { if (ok && curl_easy_setopt(curl, option, value) != CURLE_OK) ok = false; } while (0)
        SETOPT(CURLOPT_URL, url.c_str());
        SETOPT(CURLOPT_HTTPHEADER, headers);
        SETOPT(CURLOPT_POST, 1L);
        SETOPT(CURLOPT_POSTFIELDS, body.c_str());
        SETOPT(CURLOPT_POSTFIELDSIZE, static_cast<long>(body.size()));
        SETOPT(CURLOPT_SSL_VERIFYPEER, 1L);
        SETOPT(CURLOPT_SSL_VERIFYHOST, 2L);
        SETOPT(CURLOPT_FOLLOWLOCATION, 0L);
        SETOPT(CURLOPT_PROXY, "");
#if LIBCURL_VERSION_NUM >= 0x075500
        SETOPT(CURLOPT_PROTOCOLS_STR, localGhostUrl(url) ? "http" : "https");
#else
        SETOPT(CURLOPT_PROTOCOLS, static_cast<long>(localGhostUrl(url) ? CURLPROTO_HTTP : CURLPROTO_HTTPS));
#endif
        SETOPT(CURLOPT_CONNECTTIMEOUT_MS, 5000L);
        SETOPT(CURLOPT_TIMEOUT_MS, 10000L);
        SETOPT(CURLOPT_NOSIGNAL, 1L);
        SETOPT(CURLOPT_WRITEFUNCTION, receive);
        SETOPT(CURLOPT_WRITEDATA, &job);
        SETOPT(CURLOPT_NOPROGRESS, 0L);
        SETOPT(CURLOPT_XFERINFOFUNCTION, progress);
        SETOPT(CURLOPT_XFERINFODATA, &job);
        const char* ca = std::getenv("BT_HTTPS_CA_BUNDLE");
        if (ca && *ca) SETOPT(CURLOPT_CAINFO, ca);
#undef SETOPT
        const CURLcode result = ok ? curl_easy_perform(curl) : CURLE_FAILED_INIT;
        if (result != CURLE_OK) job.result = requestError(result);
        if (result == CURLE_OK &&
            curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status) == CURLE_OK &&
            status >= 100 && status <= 599 && !job.ghost) {
            while (!job.response.empty() && (job.response.back() == '\r' || job.response.back() == '\n'))
                job.response.pop_back();
            bool singleLine = true;
            for (unsigned char c : job.response) if (c < 32 || c > 126) singleLine = false;
            if (singleLine) job.result = "http|" + std::to_string(status) + "|" + job.response;
        }
        curl_slist_free_all(headers);
        curl_easy_cleanup(curl);
    }
    return status;
}
}

struct HttpsClient::Impl {
    // One background reader bounds package memory and never holds the record outbox open.
    std::vector<std::string> mapPaths;
    struct Upload { std::string url, body, key, version; std::vector<std::string> paths; };
    std::mutex mutex;
    std::condition_variable wake;
    std::deque<Upload> queue;
    Job media;

    void enqueue(Upload upload) {
        std::lock_guard<std::mutex> lock(mutex);
        if (queue.size() >= 4096) throw std::runtime_error("Map media queue full");
        if (!media.worker.joinable()) media.worker = std::thread([this] {
            while (true) {
                Upload item;
                {
                    std::unique_lock<std::mutex> guard(mutex);
                    wake.wait(guard, [this] { return media.cancelled || !queue.empty(); });
                    if (media.cancelled) return;
                    item = std::move(queue.front());
                    queue.pop_front();
                }
                try {
                    auto payload = mapMedia(item.body, item.version, item.paths);
                    if (media.cancelled) return;
                    auto status = perform(media, item.url, payload, item.key, "media");
                    if (status != 200) std::fprintf(stderr, "BTNativeHttps: map media version %s HTTP %ld\n",
                        item.version.c_str(), status);
                } catch (...) {
                    std::fprintf(stderr, "BTNativeHttps: could not read map version %s. Check Core.System Paths and MD5.\n",
                        item.version.c_str());
                }
            }
        });
        queue.push_back(std::move(upload));
        wake.notify_one();
    }

    int next = 1;
    std::map<int, std::shared_ptr<Job>> jobs;
    void reap() {
        for (auto it = jobs.begin(); it != jobs.end();) {
            if (it->second->cancelled.load() && it->second->done.load(std::memory_order_acquire))
                it = jobs.erase(it);
            else ++it;
        }
    }
    ~Impl() {
        for (auto& entry : jobs) entry.second->cancelled.store(true);
        jobs.clear();
        {
            std::lock_guard<std::mutex> lock(mutex);
            media.cancelled = true;
        }
        wake.notify_one();
        if (media.worker.joinable()) media.worker.join();
    }
};

HttpsClient::HttpsClient() : impl(new Impl) {}
HttpsClient::~HttpsClient() = default;

int HttpsClient::begin(const std::string& url, const std::string& body, const std::string& key) {
    // Local control messages run synchronously on the game thread. No job or network I/O.
    if (url == "local:map-path" && key.empty()) {
        if (body.empty()) impl->mapPaths.clear();
        else if (body.size() <= MaxBody) impl->mapPaths.push_back(body);
        return 0;
    }
    impl->reap();
    if (impl->jobs.size() >= MaxJobs || !validRequest(url, body, key) || !initCurl()) return 0;
    int handle = impl->next;
    while (impl->jobs.count(handle)) handle = handle == 2147483647 ? 1 : handle + 1;
    impl->next = handle == 2147483647 ? 1 : handle + 1;
    bool ghost = url.size() >= 6 && url.substr(url.size()-6) == "/ghost";
    const bool stage = ghost && body.rfind("stage|", 0) == 0;
    if (ghost && !stage) {
        for (auto& entry : impl->jobs) if (entry.second->ghost) return 0;
    }
    auto job = std::make_shared<Job>();
    job->ghost = ghost;
    try {
        impl->jobs.emplace(handle, job);
        if (stage) {
            job->result = stageGhost(body) ? "staged" : "error|Could not preserve saved ghost.";
            job->done.store(true, std::memory_order_release);
            return handle;
        }
        Job* raw = job.get();
        std::vector<std::string> paths;
        if (body.rfind("kind=map_version&", 0) == 0) paths.swap(impl->mapPaths);
        job->worker = std::thread([raw, url, body, key, owner = impl.get(), paths = std::move(paths)] {
            try {
                if (raw->ghost) {
                    GhostPost post = [&](const std::string& command, const std::string& bytes) {
                        if (raw->cancelled) throw std::runtime_error("Cancelled");
                        long status = perform(*raw, url, bytes, key, command);
                        if (!status) throw std::runtime_error(raw->result);
                        if (status == 422) throw std::invalid_argument("Rejected package");
                        if (status != 200) throw std::runtime_error("HTTP " + std::to_string(status));
                        return raw->response;
                    };
                    if (body.rfind("send|", 0) == 0) raw->result = sendGhost(body, post);
                    else if (body.rfind("restore|", 0) == 0) raw->result = restoreBest(body, post);
                    else raw->result = syncGhosts(body == "upload", post, raw->cancelled, raw->completed, raw->skipped);
                } else if (body.rfind("kind=map_version&", 0) == 0 && body.size()+8 <= MaxBody
                    && url.substr(url.size()-7) == "/record") {
                    auto status = perform(*raw, url, body + "&media=1", key);
                    if (status == 200 && raw->response.rfind("stored|", 0) == 0) {
                        auto version = raw->response.substr(7);
                        if (!version.empty() && version.size() <= 10 && version.find_first_not_of("0123456789") == std::string::npos) {
                            raw->result = "http|200|stored";
                            try { owner->enqueue({url.substr(0,url.size()-6)+"map-media", body, key, version, paths}); }
                            catch (...) { std::fprintf(stderr, "BTNativeHttps: could not queue map media.\n"); }
                        }
                    }
                } else perform(*raw, url, body, key);
                raw->done.store(true, std::memory_order_release);
            }
            catch (...) {
                raw->result = "error|HTTPS request failed.";
                raw->done.store(true, std::memory_order_release);
            }
        });
    } catch (...) {
        impl->jobs.erase(handle);
        return 0;
    }
    return handle;
}

std::string HttpsClient::poll(int handle) {
    impl->reap();
    auto it = impl->jobs.find(handle);
    if (it == impl->jobs.end() || it->second->cancelled.load()) return "error|Invalid request handle.";
    if (!it->second->done.load(std::memory_order_acquire)) {
        if (it->second->ghost) return "progress|" + std::to_string(it->second->completed.load())
            + "|" + std::to_string(it->second->skipped.load());
        return "pending";
    }
    std::string result = it->second->result;
    impl->jobs.erase(it);
    return result;
}

void HttpsClient::cancel(int handle) {
    auto it = impl->jobs.find(handle);
    if (it != impl->jobs.end()) it->second->cancelled.store(true);
    impl->reap();
}
