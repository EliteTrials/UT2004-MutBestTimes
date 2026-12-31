//==============================================================================
// BTClient_Ghost.uc (C) 2005-2026 Eliot and .:..:. All Rights Reserved
// An unique pawn for the in-game ghost controller
//==============================================================================
class BTClient_Ghost extends xPawn
    config(ClientBTimes);

const GhostSkinAlpha = 255;
const GhostBodyBrightness = 0.85;
const GhostAlphaScale = 1.10;
const GhostPulseDilation = 0.33;
const ReplayHealthPulseDuration = 0.35;
const ReplayEffectHeal = 1;
const ReplayEffectDamage = 2;
const ReplayEffectShieldGain = 3;
const ReplayVehicleFadeDuration = 0.18;

var() const Color PulseTint;

struct sGhostSkinMaterialChain
{
    var FinalBlend Blend;
    var ColorModifier Tint, BodyShade;
    var Combiner EdgeAdd, ExistingCombined, EdgeHighlight;
    var TexEnvMap Environment;
    var ConstantColor EdgeColor;
    var Cubemap Cubemap;
};

var private transient sGhostSkinMaterialChain BodySkinMaterial, HeadSkinMaterial;
var private transient Material BodySkin, HeadSkin;

var PlayerReplicationInfo ReplayRequester;
var int ReplayMapIndex, ReplayPlayerId;
var string ReplayPlayerName;
var int ReplayRank;
var float ReplayRecordTime;
var string ReplayCountryCode;
var byte ReplayMedal;
var bool bPersonalBest, bWatchReplay;

var private transient string LoadedFlagCode;
var private transient Texture ReplayCountryFlag;
var private Rotator ReplayViewRotation;
var string ReplayVehicleClass, ReplayWeaponClass;
var bool bReplayBehindView;
var private bool bReplayCrouched, bHasReplayHealth;
var Actor.EPhysics ReplayPhysics;
var int ReplayCycle;
var float ReplayDodgeDelta, ReplayDodgeInterval;
var private float ReplayLastDodgeTime;
var private bool bHasReplayDodgeTime;
var private byte ReplayJumpSerial, ReplayJumpKind, ReplayDodgeSerial, ReplayDodgeDirection;
var private byte ReplayFireSerial, ReplayFireMode, ReplayHealthSerial, ReplayHealthEffect;
var private transient byte RenderedJumpSerial, RenderedDodgeSerial, RenderedFireSerial, RenderedHealthSerial;
var private transient bool bReplayActionsReady;
var transient bool bHiddenByProMode;
var private transient float ReplayHealthPulseUntil, ReplayVehicleFadeUntil;
var private transient BTClient_GhostProp VehicleProp, FadingVehicleProp, WeaponProp;
var private transient string RenderedVehicleClass, RenderedWeaponClass;
var private transient bool bReplayHeavyWeapon;
var private transient PlayerController ReplayCameraViewer;
var private transient bool bLastViewerBehindView, bReplayCameraOverridden;

replication
{
    reliable if (bNetInitial)
        ReplayRequester, ReplayMapIndex, ReplayPlayerId,
        bPersonalBest, bWatchReplay;

    reliable if (bNetDirty)
        ReplayPlayerName, ReplayRank, ReplayRecordTime,
        ReplayCountryCode, ReplayMedal, ReplayViewRotation,
        ReplayWeaponClass, ReplayVehicleClass, bReplayBehindView, bReplayCrouched,
        ReplayJumpSerial, ReplayJumpKind, ReplayDodgeSerial, ReplayDodgeDirection,
        ReplayFireSerial, ReplayFireMode, ReplayHealthSerial, ReplayHealthEffect,
        ReplayPhysics, ReplayCycle, ReplayDodgeDelta, ReplayDodgeInterval;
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
    if (BodySkinMaterial.Blend != none && HeadSkinMaterial.Blend != none && Skins.Length >= 2
        && Skins[0] == BodySkinMaterial.Blend && Skins[1] == HeadSkinMaterial.Blend) {
        UpdateSkinOpacity();
        return;
    }

    RemoveSkins();

    Skins.Length = Max(Skins.Length, 2);
    BodySkin = Skins[0];
    HeadSkin = Skins[1];
    BodySkinMaterial = CreateSkinBlend(BodySkin);
    HeadSkinMaterial = CreateSkinBlend(HeadSkin);
    Skins[0] = BodySkinMaterial.Blend;
    Skins[1] = HeadSkinMaterial.Blend;

    UpdateSkinOpacity();
}

private simulated function float GetProximityOpacity(PlayerController player, BTClient_Config config)
{
    if (player == none || player.Pawn == none || player.ViewTarget != player.Pawn) {
        return 1.0;
    }

    return FClamp(
        (VSize(player.Pawn.Location - Location) - config.GhostFadeDistance)/config.GhostFadeTransitionDistance,
        0.0,
        1.0
    );
}

private simulated function UpdateSkinOpacity()
{
    local float proximity, pulse;
    local byte opacity;
    local color tint;
    local PlayerController player;
    local BTClient_Config config;
    local FinalBlend.EFrameBufferBlending blendMode;

    player = Level.GetLocalPlayerController();
    config = class'BTClient_Config'.static.FindSavedData();
    if (ReplayCameraViewer != none && (player != ReplayCameraViewer || player.ViewTarget != self)) {
        ReplayCameraViewer = none;
    }
    if (!bHidden) {
        proximity = GetProximityOpacity(player, config);
    }

    tint = GetPulseTint() * config.GhostOpacityScaling;

    if (ReplayHealthPulseUntil > Level.TimeSeconds) {
        pulse = (ReplayHealthPulseUntil - Level.TimeSeconds)/ReplayHealthPulseDuration;
        if (ReplayHealthEffect == ReplayEffectHeal) {
            tint.G = byte(Lerp(pulse, tint.G, 180));
        } else if (ReplayHealthEffect == ReplayEffectShieldGain) {
            tint.R = byte(Lerp(pulse, tint.R, 255));
            tint.G = byte(Lerp(pulse, tint.G, 209));
            tint.B = byte(Lerp(pulse, tint.B, 104));
        } else {
            tint.R = byte(Lerp(pulse, tint.R, 180));
        }
    } else if (config.bGhostPulsing) {
        pulse = Sin(Level.TimeSeconds / GhostPulseDilation);
        pulse = 0.5 * (1.0 + pulse);
        tint = tint * (1.0 - pulse) + (PulseTint * config.GhostOpacityScaling) * pulse;
    }

    opacity = byte(FMin(255.0, GhostSkinAlpha*proximity*GhostAlphaScale));
    tint.A = opacity;

    UpdateReplayProps(tint, opacity, player.ViewTarget == self);
    UpdateReplayActions();

    if (VehicleProp != none) {
        opacity = 0.0; // hide the pawn when driving a vehicle
    }

    blendMode = FB_Brighten;
    if (opacity == 0.0) {
        blendMode = FB_Invisible;
    }

    BodySkinMaterial.Tint.Color = tint;
    HeadSkinMaterial.Tint.Color = tint;
    BodySkinMaterial.Blend.FrameBufferBlending = blendMode;
    HeadSkinMaterial.Blend.FrameBufferBlending = blendMode;
    BodySkinMaterial.Blend.ZWrite = opacity > 0.0;
    HeadSkinMaterial.Blend.ZWrite = BodySkinMaterial.Blend.ZWrite;
}

private simulated function sGhostSkinMaterialChain CreateSkinBlend(Material originalSkin)
{
    local sGhostSkinMaterialChain skinMaterial;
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

    skinMaterial.Cubemap = Cubemap(Level.ObjectPool.AllocateObject(class'Cubemap'));
    skinMaterial.Cubemap.Faces[0] = Texture'GhostFace01235Black';
    skinMaterial.Cubemap.Faces[1] = Texture'GhostFace01235Black';
    skinMaterial.Cubemap.Faces[2] = Texture'GhostFace01235Black';
    skinMaterial.Cubemap.Faces[3] = Texture'GhostFace01235Black';
    skinMaterial.Cubemap.Faces[4] = Texture'GhostFace4BillyDotOutline';
    skinMaterial.Cubemap.Faces[5] = Texture'GhostFace01235Black';

    skinMaterial.Environment = TexEnvMap(Level.ObjectPool.AllocateObject(class'TexEnvMap'));
    skinMaterial.Environment.Material = skinMaterial.Cubemap;
    skinMaterial.Environment.EnvMapType = EM_CameraSpace;
    skinMaterial.Environment.TexCoordSource = TCS_CameraEnvMapCoords;
    skinMaterial.Environment.TexCoordCount = TCN_3DCoords;
    skinMaterial.Environment.TexCoordProjected = false;

    skinMaterial.EdgeColor = ConstantColor(Level.ObjectPool.AllocateObject(class'ConstantColor'));
    skinMaterial.EdgeColor.Color = class'HUD'.default.WhiteColor;

    skinMaterial.EdgeHighlight = Combiner(Level.ObjectPool.AllocateObject(class'Combiner'));
    skinMaterial.EdgeHighlight.Material1 = skinMaterial.Environment;
    skinMaterial.EdgeHighlight.Material2 = skinMaterial.EdgeColor;
    skinMaterial.EdgeHighlight.Mask = none;
    skinMaterial.EdgeHighlight.InvertMask = false;
    skinMaterial.EdgeHighlight.Modulate2X = false;
    skinMaterial.EdgeHighlight.Modulate4X = false;
    skinMaterial.EdgeHighlight.CombineOperation = CO_MULTIPLY;
    skinMaterial.EdgeHighlight.AlphaOperation = AO_USE_ALPHA_FROM_MATERIAL2;

    // skinMaterial.ExistingCombined = Combiner(Level.ObjectPool.AllocateObject(class'Combiner'));
    // skinMaterial.ExistingCombined.Material1 = PulseMaterial;
    // skinMaterial.ExistingCombined.Material2 = diffuse;
    // skinMaterial.ExistingCombined.Mask = none;
    // skinMaterial.ExistingCombined.InvertMask = false;
    // skinMaterial.ExistingCombined.Modulate2X = false;
    // skinMaterial.ExistingCombined.Modulate4X = false;
    // skinMaterial.ExistingCombined.CombineOperation = CO_ADD;
    // skinMaterial.ExistingCombined.AlphaOperation = AO_USE_MASK;
    // skinMaterial.ExistingCombined.FallbackMaterial = diffuse;

    // Shade the body before adding the full-strength outline. The final tint
    // still gives both layers the same ghost color and pulse.
    skinMaterial.BodyShade = ColorModifier(Level.ObjectPool.AllocateObject(class'ColorModifier'));
    skinMaterial.BodyShade.Material = diffuse;
    skinMaterial.BodyShade.Color.R = byte(255.0*GhostBodyBrightness);
    skinMaterial.BodyShade.Color.G = skinMaterial.BodyShade.Color.R;
    skinMaterial.BodyShade.Color.B = skinMaterial.BodyShade.Color.R;
    skinMaterial.BodyShade.Color.A = 255;
    skinMaterial.BodyShade.AlphaBlend = true;
    skinMaterial.BodyShade.RenderTwoSided = false;
    skinMaterial.BodyShade.FallbackMaterial = diffuse;

    skinMaterial.EdgeAdd = Combiner(Level.ObjectPool.AllocateObject(class'Combiner'));
    skinMaterial.EdgeAdd.Material1 = skinMaterial.EdgeHighlight;
    skinMaterial.EdgeAdd.Material2 = skinMaterial.BodyShade;
    skinMaterial.EdgeAdd.Mask = none;
    skinMaterial.EdgeAdd.InvertMask = false;
    skinMaterial.EdgeAdd.Modulate2X = false;
    skinMaterial.EdgeAdd.Modulate4X = false;
    skinMaterial.EdgeAdd.CombineOperation = CO_ADD;
    skinMaterial.EdgeAdd.AlphaOperation = AO_USE_ALPHA_FROM_MATERIAL2;
    skinMaterial.EdgeAdd.FallbackMaterial = diffuse;

    // Keep the skin visible if the render device rejects the Combiner.
    skinMaterial.Tint = ColorModifier(Level.ObjectPool.AllocateObject(class'ColorModifier'));
    skinMaterial.Tint.Material = skinMaterial.EdgeAdd;
    skinMaterial.Tint.Color = class'ColorModifier'.default.Color;
    skinMaterial.Tint.AlphaBlend = true;
    skinMaterial.Tint.RenderTwoSided = false;
    skinMaterial.Tint.FallbackMaterial = diffuse;

    skinMaterial.Blend = FinalBlend(Level.ObjectPool.AllocateObject(class'FinalBlend'));
    skinMaterial.Blend.FrameBufferBlending = FB_Brighten;
    skinMaterial.Blend.ZWrite = true;
    skinMaterial.Blend.ZTest = true;
    skinMaterial.Blend.AlphaTest = false;
    skinMaterial.Blend.AlphaRef = 0;
    skinMaterial.Blend.TwoSided = false;
    skinMaterial.Blend.Material = skinMaterial.Tint;
    skinMaterial.Blend.FallbackMaterial = diffuse;

    return skinMaterial;
}

private simulated function FreeSkinBlend(out sGhostSkinMaterialChain skinMaterial)
{
    local sGhostSkinMaterialChain emptySkinMaterial;

    if (skinMaterial.Blend != none) {
        skinMaterial.Blend.Material = none;
        skinMaterial.Blend.FallbackMaterial = none;
    }
    if (skinMaterial.Tint != none) {
        skinMaterial.Tint.Material = none;
        skinMaterial.Tint.FallbackMaterial = none;
        skinMaterial.Tint.Color = class'ColorModifier'.default.Color;
        skinMaterial.Tint.RenderTwoSided = class'ColorModifier'.default.RenderTwoSided;
    }
    if (skinMaterial.EdgeAdd != none) {
        skinMaterial.EdgeAdd.Material1 = none;
        skinMaterial.EdgeAdd.Material2 = none;
        skinMaterial.EdgeAdd.FallbackMaterial = none;
    }
    if (skinMaterial.BodyShade != none) {
        skinMaterial.BodyShade.Material = none;
        skinMaterial.BodyShade.FallbackMaterial = none;
        skinMaterial.BodyShade.Color = class'ColorModifier'.default.Color;
    }
    if (skinMaterial.ExistingCombined != none) {
        skinMaterial.ExistingCombined.Material1 = none;
        skinMaterial.ExistingCombined.Material2 = none;
        skinMaterial.ExistingCombined.Mask = none;
        skinMaterial.ExistingCombined.FallbackMaterial = none;
    }
    if (skinMaterial.EdgeHighlight != none) {
        skinMaterial.EdgeHighlight.Material1 = none;
        skinMaterial.EdgeHighlight.Material2 = none;
        skinMaterial.EdgeHighlight.Mask = none;
        skinMaterial.EdgeHighlight.FallbackMaterial = none;
    }
    if (skinMaterial.Environment != none) {
        skinMaterial.Environment.Material = none;
    }
    if (skinMaterial.Cubemap != none) {
        skinMaterial.Cubemap.Faces[0] = none;
        skinMaterial.Cubemap.Faces[1] = none;
        skinMaterial.Cubemap.Faces[2] = none;
        skinMaterial.Cubemap.Faces[3] = none;
        skinMaterial.Cubemap.Faces[4] = none;
        skinMaterial.Cubemap.Faces[5] = none;
    }

    if (skinMaterial.Blend != none) {
        Level.ObjectPool.FreeObject(skinMaterial.Blend);
    }
    if (skinMaterial.Tint != none) {
        Level.ObjectPool.FreeObject(skinMaterial.Tint);
    }
    if (skinMaterial.EdgeAdd != none) {
        Level.ObjectPool.FreeObject(skinMaterial.EdgeAdd);
    }
    if (skinMaterial.BodyShade != none) {
        Level.ObjectPool.FreeObject(skinMaterial.BodyShade);
    }
    if (skinMaterial.ExistingCombined != none) {
        Level.ObjectPool.FreeObject(skinMaterial.ExistingCombined);
    }
    if (skinMaterial.EdgeHighlight != none) {
        Level.ObjectPool.FreeObject(skinMaterial.EdgeHighlight);
    }
    if (skinMaterial.Environment != none) {
        Level.ObjectPool.FreeObject(skinMaterial.Environment);
    }
    if (skinMaterial.EdgeColor != none) {
        Level.ObjectPool.FreeObject(skinMaterial.EdgeColor);
    }
    if (skinMaterial.Cubemap != none) {
        Level.ObjectPool.FreeObject(skinMaterial.Cubemap);
    }

    skinMaterial = emptySkinMaterial;
}

private simulated function color GetPulseTint()
{
    if (bPersonalBest) {
        return class'BTStaticUtils'.default.PersonalBestColor;
    } else if (ReplayMedal > 0 && ReplayMedal < ArrayCount(class'BTStaticUtils'.default.RecordMedalColors)) {
        return class'BTStaticUtils'.default.RecordMedalColors[ReplayMedal];
    }

    return class'BTStaticUtils'.default.RecordMedalColors[1];
}

final function ResetReplayState()
{
    ++ReplayCycle;
    bHasReplayDodgeTime = false;
    ReplayDodgeInterval = 0.0;
    bHasReplayHealth = false;
    ReplayHealthEffect = 0;
    SetReplayVehicleClass("");
    ReplayWeaponClass = "";
    bReplayBehindView = false;
    bHidden = false;
    ShieldStrength = 0.0;
    SetReplayPose(PHYS_Walking, false);
}

final function SetReplayVehicleClass(string vehicleClass)
{
    ReplayVehicleClass = vehicleClass;
    UpdateReplayVehicleCollision();
}

private simulated function UpdateReplayVehicleCollision()
{
    bCollideWorld = ReplayVehicleClass == "" && default.bCollideWorld;
    if (ReplayVehicleClass != "" && Physics != PHYS_None) {
        SetPhysics(PHYS_None);
    }
}

final function SetReplayHealth(int newHealth, float newShield, bool bShowEffect)
{
    if (bShowEffect && bHasReplayHealth && (newHealth != Health || newShield != ShieldStrength)) {
        ReplayHealthEffect = ReplayEffectHeal;
        if (newHealth < Health || newShield < ShieldStrength) {
            ReplayHealthEffect = ReplayEffectDamage;
        } else if (newShield > ShieldStrength) {
            ReplayHealthEffect = ReplayEffectShieldGain;
        }
        ++ReplayHealthSerial;
    }
    bHasReplayHealth = true;
    Health = newHealth;
    ShieldStrength = newShield;
}

final function SetReplayPose(EPhysics newPhysics, bool bCrouched)
{
    local vector preservedVelocity, preservedAcceleration;

    ReplayPhysics = newPhysics;
    bReplayCrouched = bCrouched;
    ShouldCrouch(bCrouched);
    if (ReplayVehicleClass != "") {
        SetPhysics(PHYS_None);
        return;
    }
    if (bCrouched && !bIsCrouched) {
        ForceCrouch();
    } else if (!bCrouched && bIsCrouched) {
        preservedVelocity = Velocity;
        preservedAcceleration = Acceleration;
        SetPhysics(PHYS_Walking);
        AutonomousPhysics(0.001);
        Velocity = preservedVelocity;
        Acceleration = preservedAcceleration;
    }

    switch (newPhysics) {
        case PHYS_None:
        case PHYS_Walking:
        case PHYS_Falling:
        case PHYS_Swimming:
        case PHYS_Flying:
            SetPhysics(newPhysics);
            break;

        default:
            // Recorded movement places the ghost without binding it to ladders, movers or Karma.
            SetPhysics(PHYS_Flying);
            break;
    }
}

final function SetReplayJump(bool bDoubleJump, bool bEdgeJump)
{
    ++ReplayJumpSerial;
    ReplayJumpKind = 1;
    if (bDoubleJump && !bEdgeJump) {
        ReplayJumpKind = 2;
    }
}

final function SetReplayDodge(EDoubleClickDir direction, optional float timing, optional float eventTime)
{
    ++ReplayDodgeSerial;
    ReplayDodgeDirection = direction;
    ReplayDodgeDelta = timing;
    ReplayDodgeInterval = 0.0;
    if (bHasReplayDodgeTime) {
        ReplayDodgeInterval = FMax(0.0, eventTime - ReplayLastDodgeTime);
    }
    ReplayLastDodgeTime = eventTime;
    bHasReplayDodgeTime = true;
}

final function SetReplayFire(byte fireMode)
{
    ++ReplayFireSerial;
    ReplayFireMode = fireMode;
}

simulated final function GetReplayMovement(
    out byte jumpSerial,
    out byte jumpKind,
    out byte dodgeSerial,
    out byte dodgeDirection)
{
    jumpSerial = ReplayJumpSerial;
    jumpKind = ReplayJumpKind;
    dodgeSerial = ReplayDodgeSerial;
    dodgeDirection = ReplayDodgeDirection;
}

simulated final function GetReplayFire(out byte serial, out byte mode)
{
    serial = ReplayFireSerial;
    mode = ReplayFireMode;
}

private simulated function UpdateReplayActions()
{
    local name animation;

    if (bReplayActionsReady && !bHidden) {
        if (RenderedJumpSerial != ReplayJumpSerial) {
            animation = TakeoffAnims[Get4WayDirection()];
            if (ReplayJumpKind == 2) {
                animation = DoubleJumpAnims[Get4WayDirection()];
            }
        }
        if (RenderedDodgeSerial != ReplayDodgeSerial) {
            switch (EDoubleClickDir(ReplayDodgeDirection)) {
                case DCLICK_Forward:
                    animation = DodgeAnims[0];
                    break;
                case DCLICK_Back:
                    animation = DodgeAnims[1];
                    break;
                case DCLICK_Left:
                    animation = DodgeAnims[2];
                    break;
                case DCLICK_Right:
                    animation = DodgeAnims[3];
                    break;
            }
        }
        if (animation != '' && PlayAnim(animation, 1.0, 0.08)) {
            bWaitForAnim = true;
        }
        if (RenderedFireSerial != ReplayFireSerial && WeaponProp != none) {
            StartFiring(bReplayHeavyWeapon, false);
            WeaponProp.FlashFire(ReplayFireMode);
        }
        if (RenderedHealthSerial != ReplayHealthSerial && ReplayHealthEffect != 0) {
            ReplayHealthPulseUntil = Level.TimeSeconds + ReplayHealthPulseDuration;
        }
    }
    if (ReplayHealthEffect == 0) {
        ReplayHealthPulseUntil = 0.0;
    }
    RenderedJumpSerial = ReplayJumpSerial;
    RenderedDodgeSerial = ReplayDodgeSerial;
    RenderedFireSerial = ReplayFireSerial;
    RenderedHealthSerial = ReplayHealthSerial;
    bReplayActionsReady = true;
}

private simulated function UpdateReplayProps(color tint, float opacity, bool bViewingGhost)
{
    if (ReplayVehicleClass != RenderedVehicleClass) {
        UpdateReplayVehicleCollision();
        RenderedVehicleClass = ReplayVehicleClass;
        if (FadingVehicleProp != none) {
            FadingVehicleProp.Destroy();
        }
        FadingVehicleProp = VehicleProp;
        if (FadingVehicleProp != none) {
            FadingVehicleProp.UpdateDrivingVisual(vect(0,0,0), false);
        }
        ReplayVehicleFadeUntil = Level.TimeSeconds + ReplayVehicleFadeDuration;
        VehicleProp = none;
        if (ReplayVehicleClass != "") {
            VehicleProp = CreateReplayProp(class<Vehicle>(DynamicLoadObject(ReplayVehicleClass, class'Class', true)));
        }
    }
    if (FadingVehicleProp != none) {
        if (Level.TimeSeconds >= ReplayVehicleFadeUntil || bHidden) {
            FadingVehicleProp.Destroy();
            FadingVehicleProp = none;
        } else {
            FadingVehicleProp.UpdateAppearance(tint,
                opacity*(ReplayVehicleFadeUntil - Level.TimeSeconds)/ReplayVehicleFadeDuration);
        }
    }
    if (VehicleProp != none) {
        VehicleProp.MoveReplayVehicle(Location, Rotation, Velocity, ReplayCycle);
        VehicleProp.UpdateAppearance(tint, opacity);
        VehicleProp.UpdateDrivingVisual(Velocity, bViewingGhost);
    }
    if (ReplayWeaponClass != RenderedWeaponClass) {
        UpdateReplayWeapon();
    }
    if (WeaponProp != none) {
        WeaponProp.UpdateAppearance(tint, opacity);
    }
}

private simulated function UpdateReplayWeapon()
{
    local class<Weapon> weaponClass;
    local class<InventoryAttachment> attachmentClass;
    local class<xWeaponAttachment> xAttachmentClass;

    RenderedWeaponClass = ReplayWeaponClass;
    if (WeaponProp != none) {
        WeaponProp.Destroy();
        WeaponProp = none;
    }
    if (ReplayWeaponClass == "") {
        return;
    }
    weaponClass = class<Weapon>(DynamicLoadObject(ReplayWeaponClass, class'Class', true));
    if (weaponClass == none || weaponClass.default.AttachmentClass == none) {
        return;
    }
    attachmentClass = weaponClass.default.AttachmentClass;
    WeaponProp = CreateReplayProp(attachmentClass);
    if (WeaponProp != none) {
        if (!AttachToBone(WeaponProp, attachmentClass.default.AttachmentBone)) {
            WeaponProp.Destroy();
            WeaponProp = none;
            return;
        }
        WeaponProp.SetRelativeLocation(attachmentClass.default.RelativeLocation);
        WeaponProp.SetRelativeRotation(attachmentClass.default.RelativeRotation);
        xAttachmentClass = class<xWeaponAttachment>(attachmentClass);
        bReplayHeavyWeapon = xAttachmentClass != none && xAttachmentClass.default.bHeavy;
    }
}

private simulated function BTClient_GhostProp CreateReplayProp(class<Actor> visualClass)
{
    local BTClient_GhostProp prop;

    if (visualClass != none) {
        prop = Spawn(class'BTClient_GhostProp', self,, Location, Rotation);
        if (prop != none && !prop.SetVisualClass(visualClass)) {
            prop.Destroy();
            prop = none;
        }
    }
    return prop;
}

simulated function RemoveSkins()
{
    if (BodySkinMaterial.Blend != none && Skins.Length > 0 && Skins[0] == BodySkinMaterial.Blend) {
        Skins[0] = BodySkin;
    }
    if (HeadSkinMaterial.Blend != none && Skins.Length > 1 && Skins[1] == HeadSkinMaterial.Blend) {
        Skins[1] = HeadSkin;
    }

    FreeSkinBlend(BodySkinMaterial);
    FreeSkinBlend(HeadSkinMaterial);
    BodySkin = none;
    HeadSkin = none;
}

simulated function Destroyed()
{
    super.Destroyed();

    if (VehicleProp != none) {
        VehicleProp.Destroy();
    }
    if (FadingVehicleProp != none) {
        FadingVehicleProp.Destroy();
    }
    if (WeaponProp != none) {
        WeaponProp.Destroy();
    }
    if (BodySkinMaterial.Blend != none || HeadSkinMaterial.Blend != none) {
        RemoveSkins();
    }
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
    local vector hitLocation, hitNormal, endLocation;
    local float replayEyeHeight;

    if (ReplayCameraViewer != viewer) {
        ReplayCameraViewer = viewer;
        bLastViewerBehindView = viewer.bBehindView;
        bReplayCameraOverridden = viewer.bBehindView;
    } else if (bLastViewerBehindView != viewer.bBehindView) {
        bLastViewerBehindView = viewer.bBehindView;
        bReplayCameraOverridden = true;
    }
    if (viewer.bBehindView) {
        return false;
    }

    viewActor = self;
    replayEyeHeight = BaseEyeHeight;
    if (bReplayCrouched) {
        replayEyeHeight = FMin(0.8*CrouchHeight, CrouchHeight - 10.0);
    }
    cameraLocation = Location + vect(0,0,1)*replayEyeHeight;
    cameraRotation = ReplayViewRotation;
    if (bWatchReplay && bReplayBehindView && !bReplayCameraOverridden) {
        // Keep the viewer's camera preference intact and clip this recorded viewpoint against the map.
        viewActor = viewer;
        endLocation = cameraLocation - viewer.CameraDist*Default.CollisionRadius*Vector(cameraRotation);
        if (Trace(hitLocation, hitNormal, endLocation, cameraLocation, false, vect(8,8,8)) != none) {
            cameraLocation = hitLocation;
        } else {
            cameraLocation = endLocation;
        }
    }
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

    config = class'BTClient_Config'.static.FindSavedData();
    opacity = GetProximityOpacity(player, config);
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

// On-foot spectators use player camera behavior. Vehicle replays and unpossessed ghosts must not trigger player volumes.
simulated function bool IsPlayerPawn()
{
    return ReplayVehicleClass == "" && (Role != ROLE_Authority || Controller != none);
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
    PulseTint=(R=0,G=0,B=230,A=255)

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

    bGameRelevant=true
    bAlwaysRelevant=false
    bAcceptsProjectors=false
    bCollideActors=false
    bBlockActors=false
    bBlockPlayers=false
    bProjTarget=false
    bBlockZeroExtentTraces=false
    bBlockKarma=false
    bCanTeleport=false
    bCanPickupInventory=false
    bIgnoreTerminalVelocity=true
    bIgnoreForces=true
    bIgnoreOutOfWorld=true
    bIgnoreVehicles=true
    bSimulateGravity=true
    bNoVelocityUpdate=true
    bCanWalkOffLedges=true
    bSimGravityDisabled=true
    bServerMoveSetPawnRot=false
    // Smooth, but no animations :(
    // bInterpolating=true
}
