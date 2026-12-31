class BTServer_MapInventory extends Object;

var private array<string> MapNames;

final function Build(LevelInfo world)
{
    local StreamInterface files;
    local array<string> paths, directoryMaps;
    local string separator, path;
    local int i, j;
    local bool bFoundMapPath;

    // Core.System.Paths also includes any additional map directories added by the server.
    Split(world.ConsoleCommand("get Core.System Paths"), "\"", paths);
    separator = class'StreamBase'.static.GetPathSeparator();
    files = new class'StreamInterface';
    for (i = 0; i < paths.Length; ++i) {
        path = paths[i];
        if (Locs(Right(path, 4)) != ".ut2") {
            continue;
        }
        // Leave nonstandard filename patterns to the engine's regular map search.
        if (Right(path, 5) != "*.ut2") {
            BuildFromMapSearch(world);
            return;
        }
        path = Repl(Left(path, Len(path) - 5), "/", separator);
        path = Repl(path, Chr(92), separator);
        if (InStr(path, "*") >= 0 || InStr(path, "?") >= 0) {
            BuildFromMapSearch(world);
            return;
        }
        if (path == "") {
            path = "." $ separator;
        }

        bFoundMapPath = true;
        directoryMaps.Length = 0;
        if (files.GetDirectoryContents(directoryMaps, path, FILE_Map)) {
            for (j = 0; j < directoryMaps.Length; ++j) {
                AddMapFile(directoryMaps[j]);
            }
        }
    }

    if (!bFoundMapPath || MapNames.Length == 0) {
        BuildFromMapSearch(world);
    }
}

private function BuildFromMapSearch(LevelInfo world)
{
    local string firstMap, mapFile;

    MapNames.Length = 0;
    firstMap = world.GetMapName("*", "", 0);
    mapFile = firstMap;
    while (mapFile != "") {
        AddMapFile(mapFile);
        mapFile = world.GetMapName("*", mapFile, 1);
        if (mapFile ~= firstMap) {
            break;
        }
    }
}

private function AddMapFile(string mapFile)
{
    local int extension;

    extension = InStr(Caps(mapFile), ".UT2");
    if (extension >= 0) {
        mapFile = Left(mapFile, extension);
    }
    MapNames[MapNames.Length] = mapFile;
}

final function GetMaps(out array<string> maps)
{
    maps = MapNames;
}
