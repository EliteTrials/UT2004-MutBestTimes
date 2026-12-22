#include "GhostSync.h"
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>

namespace fs = std::filesystem;
static void check(bool valid) {
    if (!valid) throw std::runtime_error("Ghost transfer assertion failed");
}

int main() {
    const auto cwd = fs::current_path();
    const auto root = cwd / ("ghost-test-" + std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));
    check(fs::create_directory(root));
    fs::create_directory(root / "System");
    fs::create_directory(root / "Saves");
    fs::current_path(root / "System");
    const std::string source = "\xc1\x83\x2a\x9e" "BTGhostData" + std::string(600000, '\0') + "\r\n";
    std::ofstream("../Saves/BT_Test.uvx", std::ios::binary).write(source.data(), source.size());
    std::ofstream("../Saves/BestTimes_PlayersData.uvx") << "ignored";
    std::atomic<bool> cancel{false};
    std::atomic<int> done{0}, skip{0};
    std::string digest;
    auto upload = [&](const std::string& header, const std::string& data) -> std::string {
        if (header.rfind("probe|", 0) == 0) {
            digest = header.substr(header.find('|', 6) + 1, 64);
            return "offset|524288";
        }
        check(header.rfind("put|", 0) == 0 && data == source.substr(524288));
        return "stored";
    };
    check(syncGhosts(true, upload, cancel, done, skip) == "complete|1|0");
    std::ofstream("../Saves/.bt-" + digest + ".part", std::ios::binary).write(source.data(), 524288);
    auto restore = [&](const std::string& header, const std::string&) -> std::string {
        if (header == "next|0") return "file|9|42545f4e65772e757678|" + std::to_string(source.size()) + "|" + digest;
        if (header == "next|9") return "end";
        check(header == "get|9|524288");
        return source.substr(524288);
    };
    done = 0;
    check(syncGhosts(false, restore, cancel, done, skip) == "complete|1|0");
    std::ifstream input("../Saves/BT_New.uvx", std::ios::binary);
    check(std::string(std::istreambuf_iterator<char>(input), {}) == source);
    input.close();
    done = 0;
    check(syncGhosts(false, restore, cancel, done, skip) == "complete|0|1");
    auto best = [&](const std::string& header, const std::string&) -> std::string {
        if (header == "best|42") return "file|9|42545f4e65772e757678|" + std::to_string(source.size()) + "|" + digest;
        if (header == "best|43") return "absent";
        if (header == "get|9|0") return source.substr(0, 524288);
        check(header == "get|9|524288");
        return source.substr(524288);
    };
    // Interrupt a run-specific download, then resume without exposing partial data.
    const std::string run = "restore|42|BT_Run_42_abc.uvx";
    const auto part = "../Saves/.bt-" + digest + ".part";
    int firstChunks = 0;
    bool interrupted = true;
    auto flaky = [&](const std::string& header, const std::string& bytes) -> std::string {
        if (header == "get|9|0") ++firstChunks;
        if (interrupted && header == "get|9|524288") throw std::runtime_error("offline");
        return best(header, bytes);
    };
    check(restoreBest(run, flaky) == "error|offline");
    check(fs::file_size(part) == 524288 && !fs::exists("../Saves/BT_Run_42_abc.uvx"));
    interrupted = false;
    check(restoreBest(run, flaky) == "restored" && firstChunks == 1 && !fs::exists(part));
    check(restoreBest(run, flaky) == "present" && firstChunks == 1);
    // A corrupted checkpoint must fail verification and be discarded before retry.
    std::ofstream(part, std::ios::binary).write(std::string(524288, 'x').data(), 524288);
    check(restoreBest("restore|42|BT_Repair.uvx", best) == "error|Ghost checksum mismatch");
    check(!fs::exists(part) && !fs::exists("../Saves/BT_Repair.uvx"));
    check(restoreBest("restore|42|BT_Repair.uvx", best) == "restored");
    check(restoreBest("restore|42|BT_Current.uvx", best) == "restored");
    check(restoreBest("restore|42|BT_Current.uvx", best) == "present");
    check(restoreBest("restore|43|BT_Deleted.uvx", best) == "absent");
    auto old = source + "old";
    auto save = [&](const std::string& bytes) {
        std::ofstream("../Saves/BT_Current.uvx", std::ios::binary).write(bytes.data(), bytes.size());
    };
    save(old);
    bool allow = false, racing = false;
    auto compare = [&](const std::string& header, const std::string& data) -> std::string {
        if (header.rfind("compare|42|", 0) == 0) return allow ? "replace|" + digest : "keep";
        if (racing && header == "get|9|0") save(source + "newer");
        return best(header, data);
    };
    check(restoreBest("restore|42|BT_Current.uvx|archive", compare) == "conflict");
    allow = true;
    check(restoreBest("restore|42|BT_Current.uvx", compare) == "restored");
    check(restoreBest("restore|42|BT_Current.uvx", compare) == "present");
    save(old);
    racing = true;
    check(restoreBest("restore|42|BT_Current.uvx", compare) == "conflict");
    check(fs::file_size("../Saves/BT_Current.uvx") == source.size() + 5);
    std::ofstream("../Saves/BT_Current.uvx") << "later best";
    check(restoreBest("restore|42|BT_Current.uvx", best) == "conflict");
    check(fs::file_size("../Saves/BT_Current.uvx") == 10);
    // A faster PB replaces the live package before the earlier submission is acknowledged.
    const std::string event = std::string(32, 'a') + ":2026-12-19:0.00:0:12.35:1797708276";
    const auto item = "|" + event + "|BT_Test.uvx";
    check(!stageGhost("stage|" + event + "|../BT_Test.uvx"));
    check(stageGhost("stage" + item));
    fs::rename("../Saves/BT_Test.uvx", "../Saves/old.uvx");
    std::ofstream("../Saves/BT_Test.uvx") << "later best";
    const auto offline = [](const std::string&, const std::string&) -> std::string {
        throw std::runtime_error("offline");
    };
    check(sendGhost("send" + item, offline) == "error|offline");
    std::string received;
    const auto online = [&](const std::string& header, const std::string& bytes) -> std::string {
        check(header.substr(header.size() - event.size()) == event);
        received += bytes;
        return received.size() == source.size() ? "stored" : "offset|" + std::to_string(received.size());
    };
    check(sendGhost("send" + item, online) == "stored" && received == source);
    check(sendGhost("send" + item, online) == "missing");
    fs::current_path(cwd);
    fs::remove_all(root);
    std::cout << "Ghost resume and no-overwrite tests passed\n";
}
