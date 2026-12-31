class BTGUI_MedalStack extends GUIImage;

var private int MedalMask;
var() Color IconTint;

function SetMedalMask(int medalMask)
{
    MedalMask = medalMask & 0xFF;
    SetVisibility(MedalMask != 0);
}

function AddMedal(int medalIndex)
{
    if (medalIndex < 1 || medalIndex > 7) {
        return;
    }

    MedalMask = MedalMask | (1 << (medalIndex - 1));
    SetVisibility(true);
}

function ClearMedals()
{
    SetMedalMask(0);
}

function SetMedalByName(string medalName)
{
    ClearMedals();
    AddMedalByName(medalName);
}

function AddMedalByName(string medalName)
{
    AddMedal(MedalIndex(medalName));
}

function bool HasMedals()
{
    return MedalMask != 0;
}

private function int MedalIndex(string medalName)
{
    if (medalName ~= "Sapphire") {
        return 1;
    }
    if (medalName ~= "Iron") {
        return 2;
    }
    if (medalName ~= "Copper") {
        return 3;
    }
    if (medalName ~= "Bronze") {
        return 4;
    }
    if (medalName ~= "Silver") {
        return 5;
    }
    if (medalName ~= "Gold") {
        return 6;
    }
    if (medalName ~= "Architect") {
        return 7;
    }
    return 0;
}

function bool InternalOnDraw(Canvas C)
{
    if (bVisible && MedalMask != 0) {
        class'BTStaticUtils'.static.DrawRecordMedals(C, MedalMask, ActualLeft(), ActualTop(), ActualWidth(), ActualHeight(), IconTint);
    }
    return true;
}

defaultproperties
{
    bAcceptsInput=false
    bMouseOverSound=false
    bVisible=false
    IconTint=(R=255,G=255,B=255,A=255)
    Image=none
    ImageStyle=ISTY_Scaled
    ImageRenderStyle=MSTY_Alpha
    OnDraw=InternalOnDraw
    RenderWeight=0.2
}
