class BTGUI_GhostLoopToggle extends BTGUI_PersonalGhostToggle;

function InitComponent(GUIController inController, GUIComponent inOwner)
{
    super.InitComponent(inController, inOwner);
    SetHint("Loop watched ghosts");
}

function bool IsToggleEnabled()
{
    return class'BTClient_Config'.static.FindSavedData().bLoopGhostWatch;
}

function SetToggleEnabled(bool bEnabled)
{
    local BTClient_Config config;
    local BTClient_ClientReplication client;

    SetHint(Eval(bEnabled, "Loop watched ghosts (on)", "Loop watched ghosts (off)"));
    config = class'BTClient_Config'.static.FindSavedData();
    config.bLoopGhostWatch = bEnabled;
    config.SaveConfig();
    client = class'BTClient_ClientReplication'.static.GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (client != none) {
        client.ServerSetLoopGhostWatch(bEnabled);
    }
}

private function DrawLoopPart(Canvas C, float x, float y, float size, float u, float v, float w, float h)
{
    C.SetPos(x + u*size, y + v*size);
    C.DrawTile(Texture'Engine.WhiteTexture', w*size, h*size, 0, 0, 1, 1);
}

function DrawToggleIcon(Canvas C, float x, float y, float size)
{
    local byte oldStyle;

    oldStyle = C.Style;
    C.Style = 5;
    // Two opposing arrows around a rectangular loop.
    DrawLoopPart(C, x, y, size, 0.13, 0.29, 0.10, 0.39);
    DrawLoopPart(C, x, y, size, 0.17, 0.23, 0.49, 0.10);
    DrawLoopPart(C, x, y, size, 0.60, 0.12, 0.10, 0.32);
    DrawLoopPart(C, x, y, size, 0.70, 0.20, 0.10, 0.16);
    DrawLoopPart(C, x, y, size, 0.80, 0.25, 0.09, 0.06);
    DrawLoopPart(C, x, y, size, 0.77, 0.33, 0.10, 0.39);
    DrawLoopPart(C, x, y, size, 0.34, 0.68, 0.49, 0.10);
    DrawLoopPart(C, x, y, size, 0.30, 0.57, 0.10, 0.32);
    DrawLoopPart(C, x, y, size, 0.20, 0.65, 0.10, 0.16);
    DrawLoopPart(C, x, y, size, 0.11, 0.69, 0.09, 0.06);
    C.Style = oldStyle;
}

defaultproperties
{
    bRacePersonalBest=false
    Hint="Loop watched ghosts (off)"
}
