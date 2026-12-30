#pragma once
#include <atomic>
#include <functional>
#include <string>

using GhostPost = std::function<std::string(const std::string&, const std::string&)>;
std::string syncGhosts(bool upload, const GhostPost& post, const std::atomic<bool>& cancelled,
                       std::atomic<int>& completed, std::atomic<int>& skipped);

// A staged file is keyed by the live event, independent of the mutable PB filename.
bool stageGhost(const std::string& command);
std::string sendGhost(const std::string& command, const GhostPost& post);
std::string restoreBest(const std::string& command, const GhostPost& post);
