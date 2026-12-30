// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTDataManagerBase extends Info
    abstract;

var private bool bDirty, bLocked;
var protected noexport string DataFileName;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    Disable('Tick');
}

// LoadDataObject also returns none for an existing package with an unknown object.
static final function bool PackageExists(GameInfo game, string packageName)
{
    local Manifest saves;
    local int i;

    saves = game.GetSavedGames();
    if (saves == none) {
        return false;
    }
    for (i = 0; i < saves.ManifestEntries.Length; ++i) {
        if (saves.ManifestEntries[i] ~= packageName || saves.ManifestEntries[i] ~= (packageName $ ".uvx")) {
            return true;
        }
    }
    return false;
}

final function string GetDataFileName()
{
    return DataFileName;
}

final function bool Save(optional bool bOnlyIfDirty)
{
    assert DataFileName != "";

    if (bLocked) {
        return false;
    }
    if (bOnlyIfDirty && !bDirty) {
        return true;
    }
    if (!Level.Game.SavePackage(DataFileName)) {
        return false;
    }

    bDirty = false;
    return true;
}

// Marks the records data dirty, meaning the data has been modified and requires saving.
final function MarkDirty()
{
    bDirty = true;
}

final function Lock()
{
    bLocked = true;
}