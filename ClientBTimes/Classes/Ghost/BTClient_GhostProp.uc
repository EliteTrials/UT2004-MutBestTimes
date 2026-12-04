// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_GhostProp extends Actor;

var() const FadeColor PulseMaterial;

var private array<ColorModifier> SkinTints;
var private float FlashUntil, LastDriveUpdate;
var private sound EngineSound;
var private bool bDrivingVisual, bHasVehiclePosition;
var private vector LastVehicleTarget;
var private int LastVehicleCycle;

struct ReplayWheel
{
    var name Bone;
    var EAxis RollAxis;
    var float Radius, RotationUnits;
};

var private array<ReplayWheel> ReplayWheels;

simulated final function bool SetVisualClass(class<Actor> visualClass)
{
    local Material skin;
    local Combiner combined;
    local FinalBlend blend;
    local ColorModifier tint;
    local int i, skinCount;
    local Material fallbackSkin;
    local SVehicleWheel wheel;
    local class<SVehicle> vehicleClass;
    local class<ONSVehicle> onsClass;

    if (visualClass == none) {
        return false;
    }
    if (visualClass.default.StaticMesh != none && visualClass.default.DrawType == DT_StaticMesh) {
        SetStaticMesh(visualClass.default.StaticMesh);
        SetDrawType(DT_StaticMesh);
    } else if (visualClass.default.Mesh != none) {
        LinkMesh(visualClass.default.Mesh);
        SetDrawType(DT_Mesh);
    } else {
        return false;
    }

    SetDrawScale(visualClass.default.DrawScale);
    SetDrawScale3D(visualClass.default.DrawScale3D);
    PrePivot = visualClass.default.PrePivot;
    Skins = visualClass.default.Skins;
    if (Skins.Length == 0) {
        Skins.Length = 1;
    }
    onsClass = class<ONSVehicle>(visualClass);
    if (onsClass != none && Skins[0] == none && onsClass.default.RedSkin != none) {
        Skins[0] = onsClass.default.RedSkin;
    }
    if (ClassIsChildOf(visualClass, class'ONSHoverBike') && (Skins.Length < 2 || Skins[1] == none)) {
        Skins[1] = Material(DynamicLoadObject("VMVehicles-TX.HoverBikeGroup.hoverFANSrotator", class'Material', true));
    }
    skinCount = Skins.Length;
    SkinTints.Length = skinCount;
    for (i = 0; i < skinCount; ++i) {
        skin = Skins[i];
        if (FinalBlend(skin) != none) {
            skin = FinalBlend(skin).Material;
        }
        if (Shader(skin) != none) {
            skin = Shader(skin).Diffuse;
        }
        if (skin == none) {
            skin = Texture'Engine.WhiteTexture';
        }

        combined = new(self) class'Combiner';
        combined.Material1 = PulseMaterial;
        combined.Material2 = skin;
        combined.CombineOperation = CO_ADD;
        combined.AlphaOperation = AO_USE_MASK;
        combined.FallbackMaterial = skin;

        tint = new(self) class'ColorModifier';
        tint.Material = combined;
        tint.AlphaBlend = true;
        tint.RenderTwoSided = false;
        tint.FallbackMaterial = skin;

        blend = new(self) class'FinalBlend';
        blend.FrameBufferBlending = FB_Brighten;
        blend.ZWrite = true;
        blend.ZTest = true;
        blend.AlphaTest = false;
        blend.TwoSided = false;
        blend.Material = tint;

        Skins[i] = blend;
        SkinTints[i] = tint;
    }
    if (class<Vehicle>(visualClass) != none) {
        // Vehicle cylinders can be sized for interaction rather than the chassis.
        SetCollisionSize(
            FClamp(visualClass.default.CollisionRadius, 8.0, 48.0),
            FClamp(visualClass.default.CollisionHeight, 8.0, 24.0)
        );
        bCollideWorld = true;
        // KSetBlockKarma(true); // crashes lol v3374

        // Mesh materials can follow the slots overridden by the vehicle class.
        // Fill those slots too so the renderer cannot fall back to an opaque mesh material.
        fallbackSkin = Skins[0];
        Skins.Length = Max(skinCount, 32);
        for (i = skinCount; i < Skins.Length; ++i) {
            Skins[i] = fallbackSkin;
        }
        vehicleClass = class<SVehicle>(visualClass);
        if (vehicleClass != none) {
            ReplayWheels.Length = vehicleClass.default.Wheels.Length;
            for (i = 0; i < ReplayWheels.Length; ++i) {
                wheel = vehicleClass.default.Wheels[i];
                if (wheel != none) {
                    ReplayWheels[i].Bone = wheel.BoneName;
                    ReplayWheels[i].RollAxis = wheel.BoneRollAxis;
                    ReplayWheels[i].Radius = FMax(1.0, wheel.WheelRadius);
                }
            }
        }
        if (onsClass != none) {
            EngineSound = onsClass.default.IdleSound;
        }
    }
    return true;
}

simulated final function MoveReplayVehicle(vector targetLocation, int replayCycle)
{
    // A seek or discontinuous sample starts a new path. Regular motion sweeps against the world.
    if (!bHasVehiclePosition || replayCycle != LastVehicleCycle
        || VSize(targetLocation - LastVehicleTarget) > 384.0) {
        SetLocation(targetLocation);
    } else {
        Move(targetLocation - Location);
    }
    LastVehicleTarget = targetLocation;
    LastVehicleCycle = replayCycle;
    bHasVehiclePosition = true;
}

simulated final function UpdateDrivingVisual(vector velocity, bool bAudible)
{
    local float speed, elapsed, forwardTravel;
    local rotator wheelRotation;
    local int i, angle;
    local bool bMoving;

    elapsed = FClamp(Level.TimeSeconds - LastDriveUpdate, 0.0, 0.1);
    LastDriveUpdate = Level.TimeSeconds;
    speed = VSize(velocity);
    bMoving = speed > 8.0;
    if (bMoving != bDrivingVisual) {
        bDrivingVisual = bMoving;
        if (bMoving && HasAnim('Drive')) {
            LoopAnim('Drive');
        } else if (!bMoving) {
            if (HasAnim('Idle')) {
                LoopAnim('Idle');
            } else if (HasAnim('Drive')) {
                StopAnimating();
            }
        }
    }

    if (bMoving && bAudible && !bHidden && EngineSound != none) {
        AmbientSound = EngineSound;
        SoundPitch = byte(FClamp(64.0 + speed*0.06, 64.0, 128.0));
    } else {
        AmbientSound = none;
    }
    if (!bMoving || elapsed <= 0.0) {
        return;
    }

    forwardTravel = (velocity Dot vector(Rotation))*elapsed;
    for (i = 0; i < ReplayWheels.Length; ++i) {
        if (ReplayWheels[i].Bone == '') {
            continue;
        }
        ReplayWheels[i].RotationUnits = (ReplayWheels[i].RotationUnits
            + forwardTravel*10430.378/ReplayWheels[i].Radius) % 65536.0;
        angle = int(ReplayWheels[i].RotationUnits);
        wheelRotation = rot(0,0,0);
        switch (ReplayWheels[i].RollAxis) {
            case AXIS_X:
                wheelRotation.Roll = angle;
                break;
            case AXIS_Y:
                wheelRotation.Pitch = -angle;
                break;
            case AXIS_Z:
                wheelRotation.Yaw = -angle;
                break;
        }
        SetBoneRotation(ReplayWheels[i].Bone, wheelRotation, 0, 1.0);
    }
}

simulated final function UpdateAppearance(color tint, float opacity)
{
    local int i;

    bHidden = opacity <= 0.0;
    AmbientGlow = 90;
    if (Level.TimeSeconds < FlashUntil) {
        AmbientGlow = 255;
    }
    tint.A = byte(168.0*opacity);
    for (i = 0; i < SkinTints.Length; ++i) {
        SkinTints[i].Color = tint;
    }
}

simulated final function FlashFire(byte fireMode)
{
    FlashUntil = Level.TimeSeconds + 0.08 + 0.04*fireMode;
}

defaultproperties
{
    Begin object Class=FadeColor name=oFadeColor
        FadePeriod=0.33
        ColorFadeType=FC_Sinusoidal
        Color1=(R=0,G=0,B=30,A=255)
        Color2=(R=0,G=0,B=230,A=255)
    End Object
    PulseMaterial=oFadeColor

    DrawType=DT_None
    bHidden=true
    bGameRelevant=true
    bCollideActors=false
    bCollideWorld=false
    bBlockActors=false
    bBlockPlayers=false
    bBlockZeroExtentTraces=false
    bBlockNonZeroExtentTraces=false
    bBlockKarma=false
    bAcceptsProjectors=false
    bShadowCast=false
    bActorShadows=false
    RemoteRole=ROLE_None

    MaxLights=0
}
