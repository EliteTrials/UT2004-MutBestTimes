#include "HttpsClient.h"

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

bool validRequest(const std::string& url, const std::string& body, const std::string& key) {
    if (url.size() > 512 || url.compare(0, 8, "https://") != 0 ||
        body.size() > MaxBody || key.size() != 64) return false;
    for (unsigned char c : key) if (!std::isxdigit(c)) return false;
    for (unsigned char c : body) if (c < 32 || c > 126) return false;
    const size_t slash = url.find('/', 8);
    if (slash == std::string::npos || slash == 8) return false;
    for (size_t i = 8; i < slash; ++i) {
        unsigned char c = url[i];
        if (!std::isalnum(c) && c != '.' && c != '-' && c != ':') return false;
    }
    const std::string path = url.substr(slash);
    const std::string prefix = "/trials/discord/game/";
    if (path.compare(0, prefix.size(), prefix) != 0) return false;
    const std::string op = path.substr(prefix.size());
    return op == "challenge" || op == "redeem" || op == "restore" ||
        op == "cancel" || op == "status" || op == "confirm" || op == "record";
}

struct Job {
    std::atomic<bool> cancelled{false};
    std::atomic<bool> done{false};
    std::thread worker;
    std::string result;
    std::string response;
    ~Job() { if (worker.joinable()) worker.join(); }
};

size_t receive(char* data, size_t size, size_t count, void* context) {
    Job& job = *static_cast<Job*>(context);
    if (size && count > std::numeric_limits<size_t>::max() / size) return 0;
    size_t bytes = size * count;
    if (job.cancelled.load() || bytes > MaxReply - job.response.size()) return 0;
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

void perform(Job& job, const std::string& url, const std::string& body, const std::string& key) {
    job.result = "error|HTTPS request failed.";
    CURL* curl = curl_easy_init();
    curl_slist* headers = nullptr;
    if (curl) {
        std::string auth = "Authorization: Bearer " + key;
        headers = curl_slist_append(nullptr, auth.c_str());
        curl_slist* next = headers ? curl_slist_append(headers, "Content-Type: application/x-www-form-urlencoded") : nullptr;
        if (next) headers = next;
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
        SETOPT(CURLOPT_PROTOCOLS_STR, "https");
#else
        SETOPT(CURLOPT_PROTOCOLS, static_cast<long>(CURLPROTO_HTTPS));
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
        long status = 0;
        if (result == CURLE_OK &&
            curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status) == CURLE_OK &&
            status >= 100 && status <= 599) {
            while (!job.response.empty() && (job.response.back() == '\r' || job.response.back() == '\n'))
                job.response.pop_back();
            bool singleLine = true;
            for (unsigned char c : job.response) if (c < 32 || c > 126) singleLine = false;
            if (singleLine) job.result = "http|" + std::to_string(status) + "|" + job.response;
        }
        curl_slist_free_all(headers);
        curl_easy_cleanup(curl);
    }
    job.done.store(true, std::memory_order_release);
}
}

struct HttpsClient::Impl {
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
    }
};

HttpsClient::HttpsClient() : impl(new Impl) {}
HttpsClient::~HttpsClient() = default;

int HttpsClient::begin(const std::string& url, const std::string& body, const std::string& key) {
    impl->reap();
    if (impl->jobs.size() >= MaxJobs || !validRequest(url, body, key) || !initCurl()) return 0;
    int handle = impl->next;
    while (impl->jobs.count(handle)) handle = handle == 2147483647 ? 1 : handle + 1;
    impl->next = handle == 2147483647 ? 1 : handle + 1;
    auto job = std::make_shared<Job>();
    try {
        impl->jobs.emplace(handle, job);
        Job* raw = job.get();
        job->worker = std::thread([raw, url, body, key] {
            try { perform(*raw, url, body, key); }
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
    if (!it->second->done.load(std::memory_order_acquire)) return "pending";
    std::string result = it->second->result;
    impl->jobs.erase(it);
    return result;
}

void HttpsClient::cancel(int handle) {
    auto it = impl->jobs.find(handle);
    if (it != impl->jobs.end()) it->second->cancelled.store(true);
    impl->reap();
}
