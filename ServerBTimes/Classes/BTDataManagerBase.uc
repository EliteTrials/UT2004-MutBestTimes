class BTDataManagerBase extends Info
    abstract;

var private bool bDirty, bLocked;
var protected const noexport string DataFileName;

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