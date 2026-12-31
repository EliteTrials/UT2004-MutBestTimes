#pragma once

#include <memory>
#include <string>

// Called only from the game thread. Workers never touch Unreal objects.
class HttpsClient {
public:
    HttpsClient();
    ~HttpsClient();
    int begin(const std::string& url, const std::string& body, const std::string& key);
    std::string poll(int handle);
    void cancel(int handle);

    HttpsClient(const HttpsClient&) = delete;
    HttpsClient& operator=(const HttpsClient&) = delete;
private:
    struct Impl;
    std::unique_ptr<Impl> impl;
};
