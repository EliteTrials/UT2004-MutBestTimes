//==============================================================================
// BTClient_Ghost.uc (C) 2005-2026 Eliot and .:..:. All Rights Reserved
// An unique pawn for the in-game ghost controller
//==============================================================================
class BTClient_Ghost extends xPawn
    config(ClientBTimes);

const GhostSkinAlpha = 200;
const GhostFadeNearDistance = 0.0; // zero, because a low alpha on the color modifier takes quite an amount to show up.
const GhostFadeFarDistance = 256.0;

var private FinalBlend BodyBlend, HeadBlend;
var private Material BodySkin, HeadSkin;
var private ColorModifier BodyColor, HeadColor;
var private FadeColor PulseMaterial;

var() globalconfig color FadeColor1, FadeColor2;

var PlayerReplicationInfo ReplayRequester;
var int ReplayMapIndex, ReplayPlayerId;
var string ReplayPlayerName;
var int ReplayRank;
var float ReplayRecordTime;
var string ReplayCountryCode;
var byte ReplayMedal;
var bool bPersonalBest, bWatchReplay;

var private transient byte RenderedMedal;
var private transient bool bRenderedPersonalBest;
var private transient string LoadedFlagCode;
var private transient Texture ReplayCountryFlag;
var private Rotator ReplayViewRotation;

replication
{
    reliable if (bNetInitial)
        ReplayRequester, ReplayMapIndex, ReplayPlayerId,
        bPersonalBest, bWatchReplay;

    reliable if (bNetDirty)
        ReplayPlayerName, ReplayRank, ReplayRecordTime,
        ReplayCountryCode, ReplayMedal, ReplayViewRotation;
}

simulated final function Texture GetReplayCountryFlag()
{
    if (LoadedFlagCode != ReplayCountryCode) {
        LoadedFlagCode = ReplayCountryCode;
        ReplayCountryFlag = class'BTClient_CountryFlags'.static.LoadCountryFlag(ReplayCountryCode);
    }

    return ReplayCountryFlag;
}

simulated function TickFX( float DeltaTime )
{
    if (PulseMaterial != none && Skins[0] == BodyBlend && Skins[1] == HeadBlend) {
        if (RenderedMedal != ReplayMedal || bRenderedPersonalBest != bPersonalBest) {
            UpdateReplayPulse();
        }
        UpdateSkinOpacity();
        return;
    }

    RemoveSkins();

    PulseMaterial = new(self) class'FadeColor';
    PulseMaterial.FadePeriod = 0.33f;
    PulseMaterial.ColorFadeType = FC_Sinusoidal;

    BodySkin = Skins[0];
    HeadSkin = Skins[1];
    BodyBlend = CreateSkinBlend(BodySkin);
    BodyColor = ColorModifier(BodyBlend.Material);
    HeadBlend = CreateSkinBlend(HeadSkin);
    HeadColor = ColorModifier(HeadBlend.Material);
    Skins[0] = BodyBlend;
    Skins[1] = HeadBlend;

    UpdateReplayPulse();
    UpdateSkinOpacity();
}

private simulated function float GetProximityOpacity(PlayerController player)
{
    if (player == none || player.Pawn == none || player.ViewTarget != player.Pawn) {
        return 1.0;
    }

    return FClamp(
        (VSize(player.Pawn.Location - Location) - GhostFadeNearDistance)/(GhostFadeFarDistance - GhostFadeNearDistance),
        0.0,
        1.0
    );
}

private simulated function UpdateSkinOpacity()
{
    local byte opacity;
    local FinalBlend.EFrameBufferBlending blendMode;

    opacity = byte(float(GhostSkinAlpha)*GetProximityOpacity(Level.GetLocalPlayerController()));
    blendMode = FB_Brighten;
    if (opacity == 0) {
        blendMode = FB_Invisible;
    }

    BodyColor.Color.A = opacity;
    HeadColor.Color.A = opacity;
    BodyBlend.FrameBufferBlending = blendMode;
    HeadBlend.FrameBufferBlending = blendMode;
    BodyBlend.ZWrite = opacity > 0;
    HeadBlend.ZWrite = BodyBlend.ZWrite;
}

private simulated function FinalBlend CreateSkinBlend(Material originalSkin)
{
    local Combiner combined;
    local FinalBlend blend;
    local ColorModifier colorModified;
    local Material diffuse;

    diffuse = originalSkin;
    if (FinalBlend(diffuse) != none) {
        diffuse = FinalBlend(diffuse).Material;
    }
    if (Shader(diffuse) != none) {
        diffuse = Shader(diffuse).Diffuse;
    }
    if (diffuse == none) {
        diffuse = Texture'Engine.WhiteTexture';
    }

    combined = new(self) class'Combiner';
    combined.Material1 = PulseMaterial;
    combined.Material2 = diffuse;
    combined.CombineOperation = CO_ADD;
    combined.AlphaOperation = AO_USE_MASK;
    combined.FallbackMaterial = diffuse;

    // Keep the skin visible if the render device rejects the Combiner.
    colorModified = new(self) class'ColorModifier';
    colorModified.Material = combined;
    colorModified.AlphaBlend = true;
    colorModified.RenderTwoSided = false;
    colorModified.FallbackMaterial = diffuse;

    blend = new(self) class'FinalBlend';
    blend.FrameBufferBlending = FB_Brighten;
    blend.ZWrite = true;
    blend.ZTest = true;
    blend.AlphaTest = false;
    blend.TwoSided = false;
    blend.Material = colorModified;
    blend.FallbackMaterial = diffuse;

    return blend;
}

private function Color GetPulseTint()
{
    if (bPersonalBest) {
        return class'BTStaticUtils'.default.PersonalBestColor;
    } else if (ReplayMedal > 0 && ReplayMedal < ArrayCount(class'BTStaticUtils'.default.RecordMedalColors)) {
        return class'BTStaticUtils'.default.RecordMedalColors[ReplayMedal];
    }

    return class'BTStaticUtils'.default.RecordMedalColors[1];
}

private simulated function UpdateReplayPulse()
{
    local color tint;

    RenderedMedal = ReplayMedal;
    bRenderedPersonalBest = bPersonalBest;
    tint = GetPulseTint();

    // if (tint.A > 0) {
    //     // Match the default 80-to-30 pulse range for the additive skin.
    //     PulseMaterial.Color1 = class'Canvas'.static.MakeColor(tint.R/2, tint.G/2, tint.B/2, 255);
    //     PulseMaterial.Color2 = class'Canvas'.static.MakeColor(tint.R/4, tint.G/4, tint.B/4, 255);
    // } else {
        PulseMaterial.Color1 = FadeColor1;
        PulseMaterial.Color2 = FadeColor2;
    // }

    BodyColor.Color = GetPulseTint()*0.3f;
    HeadColor.Color = BodyColor.Color;
}

simulated function RemoveSkins()
{
    if (BodyBlend != none && Skins[0] == BodyBlend) {
        Skins[0] = BodySkin;
    }
    if (HeadBlend != none && Skins[1] == HeadBlend) {
        Skins[1] = HeadSkin;
    }

    BodySkin = none;
    BodyBlend = none;
    BodyColor = none;
    HeadSkin = none;
    HeadBlend = none;
    HeadColor = none;
    PulseMaterial = none;
}

simulated function Destroyed()
{
    super.Destroyed();
    if( Level.NetMode != NM_DedicatedServer )
        RemoveSkins();
}

function bool IsInPain()
{
    return false;
}

singular event BaseChange()
{
    // UnrealPawn behavior
	if ( (base == None) && (Physics == PHYS_None) )
		SetPhysics(PHYS_Falling);

    if (Physics == PHYS_Walking && Velocity.Z > 0) {
        SetPhysics(PHYS_Falling);
    }
}

event Landed(Vector HitNormal)
{
    SetPhysics(PHYS_Walking);
}

function JumpOffPawn(); // Don't damage any other pawns.
event EncroachedBy( actor Other );
event bool EncroachingOn( actor Other );
function gibbedBy(actor Other);

simulated function SetViewRotation(rotator newRotation)
{
    ReplayViewRotation = newRotation;

    super.SetViewRotation(newRotation);
}

simulated function bool SpectatorSpecialCalcView(
    PlayerController viewer,
    out Actor viewActor,
    out vector cameraLocation,
    out rotator cameraRotation)
{
    if (viewer.bBehindView) {
        return false;
    }

    viewActor = self;
    cameraLocation = Location + vect(0,0,1)*BaseEyeHeight;
    cameraRotation = ReplayViewRotation;
    return true;
}

simulated event PostRender2D(Canvas C, float ScreenLocX, float ScreenLocY)
{
    local PlayerController player;
    local BTClient_Config config;
    local string label;
    local float x, y, width, height, textWidth, textHeight;
    local Texture countryFlag;
    local float flagSpace, iconSize, contentX, opacity, scale;
    local float oldX, oldY, oldYL;
    local Font oldFont;
    local Color oldColor;
    local byte oldStyle;
    local bool bOldCenter;

    if (ReplayRequester == none || ReplayPlayerName == "" || bHidden
        || ScreenLocX < 4.0 || ScreenLocX > C.ClipX - 4.0
        || ScreenLocY < 40.0 || ScreenLocY > C.ClipY) {
        return;
    }

    player = C.Viewport.Actor;
    if (player == none || player.PlayerReplicationInfo != ReplayRequester
        || player.ViewTarget == none || player.ViewTarget == self || player.myHUD == none
        || player.myHUD.bHideHUD || player.myHUD.bShowScoreBoard
        || VSize(player.ViewTarget.Location - Location) > player.TeamBeaconMaxDist
        || !player.LineOfSightTo(self)) {
        return;
    }

    opacity = GetProximityOpacity(player);
    if (opacity <= 0.0) {
        return;
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    bOldCenter = C.bCenter;

    config = class'BTClient_Config'.static.FindSavedData();
    scale = config.GetHUDScale(player, config.WorldMarkersHUDScale);
    C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, C.SmallFont, scale);
    C.bCenter = false;
    countryFlag = GetReplayCountryFlag();
    if (countryFlag != none) {
        flagSpace = 21.0*scale;
    }
    label = ReplayPlayerName;
    if (bPersonalBest) {
        label = class'BTStaticUtils'.default.PersonalBestLabel;
    }
    C.TextSize("M", textWidth, textHeight);
    iconSize = FMax(12.0*scale, textHeight);
    label = class'BTStaticUtils'.static.FitMessageText(C, label,
        FMin(220.0*scale, C.ClipX*0.90) - flagSpace - iconSize - 5.0*scale,, bPersonalBest);
    C.TextSize(label, textWidth, textHeight);
    width = textWidth + 21.0*scale + iconSize + flagSpace;
    height = FMax(textHeight, iconSize) + 6.0*scale;
    x = FClamp(ScreenLocX - width*0.5, 4.0, C.ClipX - width - 4.0);
    y = ScreenLocY - height - 6.0*scale;

    C.Style = 5;
    C.DrawColor = class'Canvas'.static.MakeColor(7, 26, 42, byte(237.0*opacity));
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    C.DrawColor = class'Canvas'.static.MakeColor(85, 178, 211, byte(255.0*opacity));
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0*scale, height, 0, 0, 1, 1);
    C.SetPos(ScreenLocX - scale, ScreenLocY - 6.0*scale);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0*scale, 6.0*scale, 0, 0, 1, 1);

    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = byte(255.0*opacity);
    C.SetPos(x + width - iconSize - 8.0*scale, y + (height - iconSize)*0.5);
    C.DrawTile(Texture'RecordGhostIcon', iconSize, iconSize, 0, 0, 64, 64);
    contentX = x + 8.0*scale;
    if (countryFlag != none) {
        C.SetPos(contentX, y + (height - 10.0*scale)*0.5);
        C.DrawTile(countryFlag, 40f/3f*scale, 10*scale, 0, 0, 128, 96);
    }
    // Center the visible SmallFont glyphs beside the flag.
    if (bPersonalBest) {
        C.DrawColor = class'BTStaticUtils'.default.PersonalBestColor;
        C.DrawColor.A = byte(255.0*opacity);
    }
    C.SetPos(contentX + flagSpace, y + (height - textHeight)*0.5 + 2.0*scale);
    C.DrawTextClipped(label);

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.bCenter = bOldCenter;
}

// function AddVelocity( vector NewVelocity);
function GiveWeapon(string aClassName );
function AddDefaultInventory();
function CreateInventory(string InventoryClassName);
simulated function bool CanThrowWeapon();
simulated function FootStepping(int Side);

// Ghosts should never die.
simulated function TurnOff();
function bool GiveHealth(int HealAmount, int HealMax);
function TakeDamage(int Damage, Pawn instigatedBy, Vector hitlocation, Vector momentum, class<DamageType> damageType);
simulated function ChunkUp( Rotator HitRotation, float ChunkPerterbation );
// function Died(Controller Killer, class<DamageType> damageType, vector HitLocation);
function Suicide();
function Reset();
event FellOutOfWorld(eKillZType KillType);

// To support spectating features.
simulated function bool IsPlayerPawn()
{
    return true;
}

state TimingOut
{
    // Fix: Don't kill our Controller!
    function BeginState()
    {
        SetPhysics(PHYS_None);
        SetCollision(false,false,false);
        LifeSpan = 1.0;
        if ( Controller != None )
        {
            Controller.PawnDied(self);
        }
    }
}

state Dying
{
    // Fix: Don't kill our Controller!
    function BeginState()
    {
        local int i;

        SetCollision(false, false, false);
        if ( bTearOff && (Level.NetMode == NM_DedicatedServer) )
            LifeSpan = 1.0;
        else
            SetTimer(2.0, false);
        SetPhysics(PHYS_Falling);
        bInvulnerableBody = true;
        if ( Controller != None )
        {
            Controller.PawnDied(self);
        }

        for (i = 0; i < Attached.length; i++)
            if (Attached[i] != None)
                Attached[i].PawnBaseDied();
    }
}

defaultproperties
{
    FadeColor1=(R=0,G=0,B=30,A=255)
    FadeColor2=(R=0,G=0,B=230,A=255)

    bScriptPostRender=true
    bSpecialCalcView=true

    FootstepVolume=0.0
    GruntVolume=0.0
    TransientSoundVolume=0.0
    RagImpactVolume=0.0
    AmbientGlow=255
    MaxLights=0
    bPlayerShadows=false
    bActorShadows=false
    bShadowCast=false
    bBlobShadow=false
    // leave false so that AmbientGlow pulsing remains applied
    // bUnlit=true
    bAmbientCreature=true

    CullDistance=5096

    bAlwaysRelevant=false
    bAcceptsProjectors=false
    bProjTarget=false
    bBlockZeroExtentTraces=false
    bBlockKarma=false
    bCanTeleport=false
    bCanPickupInventory=false
    bIgnoreTerminalVelocity=true
    bIgnoreForces=true
    bIgnoreOutOfWorld=true
    bSimulateGravity=true
    bNoVelocityUpdate=true
    bCanWalkOffLedges=true
    bSimGravityDisabled=true
    bServerMoveSetPawnRot=false
    // Smooth, but no animations :(
    // bInterpolating=true
}
