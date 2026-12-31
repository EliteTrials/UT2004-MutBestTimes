#include "MapMedia.h"
#include <iostream>
#include <stdexcept>

int main(int argc, char** argv) {
    if (mapDigest("abc") != "900150983cd24fb0d6963f7d28e17f72") return 1;
    for (auto name : {"../Other", "%2Foutside", "bad%00name", "bad%xx"}) {
        try {
            mapMedia(std::string("kind=map_version&map=")+name+"&md5=900150983cd24fb0d6963f7d28e17f72", "1");
            return 2;
        } catch (const std::exception&) {}
    }
    if (argc == 3) {
        try {
            std::cout << mapMedia(std::string("kind=map_version&map=")+argv[1]+"&md5="+argv[2], "1");
        } catch (const std::exception& e) { std::cerr << e.what(); return 3; }
    }
}
