class BTDataManagerBase extends Info
    abstract;

var private bool bDirty, bLocked;
var protected const noexport string DataFileName;

final function Save(optional bool bOnlyIfDirty)
{
    assert DataFileName != "";

    if (bLocked || (bOnlyIfDirty && !bDirty)) {
        return;
    }

    if (Level.Game.SavePackage(DataFileName)) {
        bDirty = false;
    }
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