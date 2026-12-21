#pragma once
#include <string>
#include <vector>
std::string mapDigest(const std::string& bytes);
std::string mapMedia(const std::string& body, const std::string& version,
                     const std::vector<std::string>& patterns = {});
