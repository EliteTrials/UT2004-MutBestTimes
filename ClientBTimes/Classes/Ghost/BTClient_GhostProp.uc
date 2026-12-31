// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_GhostProp extends Actor;

const GroundSampleInterval = 0.045;
const RadiansToRotationUnits = 10430.378;
const MinSupportNormalZ = 0.35;

var() const FadeColor PulseMaterial;

var private Actor Body;
var private BTClient_GhostProp VehicleMotion;
var private ONSVehicle VehicleBody;
var private array<BTClient_GhostProp> VehicleAttachments;
var private float FlashUntil, LastVehicleUpdate, NextGroundSample;
var private sound EngineSound;
var private bool bDrivingVisual, bHasVehiclePosition, bFollowsFlightPath, bWheelSupported;
var private bool bCanReplayWallRide;
var private vector LastVehicleTarget, GroundNormal, SweepExtent;
var private vector WallSupportNormal;
var private float NextWallSample;
var private array<vector> GroundProbeOffsets;
var private float GroundProbeDepth;
var private int LastVehicleCycle;

struct ReplaySkin
{
    var Combiner Combined;
    var ColorModifier Tint;
    var FinalBlend Blend;
};

var private array<ReplaySkin> ReplaySkins;

struct ReplayWheel
{
    var name Bone;
    var EAxis RollAxis;
    var vector Offset;
    var float Radius, RotationUnits, Travel, Suspension, TargetSuspension, SupportProjection;
};

var private array<ReplayWheel> ReplayWheels;

simulated final function bool SetVisualClass(class<Actor> visualClass)
{
    local Material skin;
    local Combiner combined;
    local FinalBlend blend;
    local ColorModifier tint;
    local int i, skinCount;
    local SVehicleWheel wheel;
    local class<SVehicle> vehicleClass;
    local class<ONSVehicle> onsClass, replayClass;

    if (visualClass == none) {
        return false;
    }
    onsClass = class<ONSVehicle>(visualClass);
    replayClass = GetReplayVehicleClass(onsClass);
    if (replayClass != none) {
        VehicleBody = Spawn(replayClass, self,, Location, Rotation);
        if (VehicleBody != none) {
            VehicleBody.KSetBlockKarma(true);
            VehicleBody.SetPhysics(PHYS_Karma);
            VehicleBody.bCollideWorld = true;
        }
    }

    Body = self;
    if (VehicleBody != none) {
        Body = VehicleBody;
    } else if (visualClass.default.StaticMesh != none && visualClass.default.DrawType == DT_StaticMesh) {
        SetStaticMesh(visualClass.default.StaticMesh);
        SetDrawType(DT_StaticMesh);
    } else if (visualClass.default.Mesh != none) {
        LinkMesh(visualClass.default.Mesh);
        SetDrawType(DT_Mesh);
    } else {
        return false;
    }

    if (VehicleBody == none) {
        SetDrawScale(visualClass.default.DrawScale);
        SetDrawScale3D(visualClass.default.DrawScale3D);
        PrePivot = visualClass.default.PrePivot;
        Body.Skins = visualClass.default.Skins;
    }
    if (onsClass != none && onsClass.default.RedSkin != none && (Body.Skins.Length == 0 || Body.Skins[0] == none)) {
        Body.Skins[0] = onsClass.default.RedSkin;
    }
    FillReplaySkinSlots();
    skinCount = Body.Skins.Length;
    ReplaySkins.Length = skinCount;
    for (i = 0; i < skinCount; ++i) {
        skin = Body.Skins[i];
        if (FinalBlend(skin) != none) {
            skin = FinalBlend(skin).Material;
        }
        if (Shader(skin) != none) {
            skin = Shader(skin).Diffuse;
        }
        if (skin == none) {
            continue;
        }

        combined = Combiner(Level.ObjectPool.AllocateObject(class'Combiner'));
        combined.Material1 = PulseMaterial;
        combined.Material2 = skin;
        combined.Mask = none;
        combined.InvertMask = false;
        combined.Modulate2X = false;
        combined.Modulate4X = false;
        combined.CombineOperation = CO_ADD;
        combined.AlphaOperation = AO_USE_MASK;
        // D3D9 can retry the source bitmap under the existing tint and blend.
        combined.FallbackMaterial = skin;

        tint = ColorModifier(Level.ObjectPool.AllocateObject(class'ColorModifier'));
        tint.Material = combined;
        tint.Color = class'HUD'.default.WhiteColor;
        tint.AlphaBlend = true;
        tint.RenderTwoSided = false;
        tint.FallbackMaterial = none;

        blend = FinalBlend(Level.ObjectPool.AllocateObject(class'FinalBlend'));
        blend.FrameBufferBlending = FB_Brighten;
        blend.ZWrite = true;
        blend.ZTest = true;
        blend.AlphaTest = false;
        blend.AlphaRef = 0;
        blend.TwoSided = false;
        blend.Material = tint;
        blend.FallbackMaterial = none;

        Body.Skins[i] = blend;
        ReplaySkins[i].Combined = combined;
        ReplaySkins[i].Tint = tint;
        ReplaySkins[i].Blend = blend;
    }
    vehicleClass = class<SVehicle>(visualClass);
    if (vehicleClass != none) {
        ReplayWheels.Length = vehicleClass.default.Wheels.Length;
        for (i = 0; i < ReplayWheels.Length; ++i) {
            wheel = vehicleClass.default.Wheels[i];
            if (VehicleBody != none) {
                wheel = VehicleBody.Wheels[i];
            }
            if (wheel != none) {
                ReplayWheels[i].Bone = wheel.BoneName;
                ReplayWheels[i].RollAxis = wheel.BoneRollAxis;
                ReplayWheels[i].Radius = FMax(1.0, wheel.WheelRadius);
                if (VehicleBody != none) {
                    ReplayWheels[i].Offset = wheel.WheelPosition;
                } else {
                    ReplayWheels[i].Offset = (Body.GetBoneCoords(wheel.BoneName).Origin - Body.Location) << Body.Rotation;
                }
                if (class<ONSWheeledCraft>(visualClass) != none) {
                    ReplayWheels[i].Travel = class<ONSWheeledCraft>(visualClass).default.WheelSuspensionMaxRenderTravel;
                }
            }
        }
    }
    if (class<Vehicle>(visualClass) != none) {
        bCanReplayWallRide = ClassIsChildOf(visualClass, class'ONSWheeledCraft');
        bFollowsFlightPath = ClassIsChildOf(visualClass, class'ONSChopperCraft') || ClassIsChildOf(visualClass, class'ONSPlaneCraft');
        SweepExtent.X = FClamp(visualClass.default.CollisionRadius, 8.0, 48.0);
        SweepExtent.Y = SweepExtent.X;
        SweepExtent.Z = FClamp(visualClass.default.CollisionHeight, 8.0, 24.0);
    }
    if (onsClass != none) {
        EngineSound = onsClass.default.IdleSound;
    }
    if (VehicleBody != none) {
        if (ONSHoverCraft(VehicleBody) != none) {
            GroundProbeOffsets = ONSHoverCraft(VehicleBody).ThrusterOffsets;
            GroundProbeDepth = ONSHoverCraft(VehicleBody).HoverCheckDist;
        } else if (ONSTreadCraft(VehicleBody) != none) {
            GroundProbeOffsets = ONSTreadCraft(VehicleBody).ThrusterOffsets;
            GroundProbeDepth = ONSTreadCraft(VehicleBody).HoverCheckDist;
        }
        AddVehicleAttachments();
    }
    return true;
}

private simulated function FillReplaySkinSlots()
{
    local array<string> paths;
    local Material skin;
    local int i;

    if (Body.Mesh == none) {
        return;
    }

    Split(GetStockReplaySkinPaths(Body.Mesh), "|", paths);
    for (i = 0; i < paths.Length; ++i) {
        if (paths[i] == "-" || (i < Body.Skins.Length && Body.Skins[i] != none)) {
            continue;
        }
        skin = Material(DynamicLoadObject(paths[i], class'Material', true));
        if (skin != none) {
            Body.Skins[i] = skin;
        }
    }
}

#include classes/BTGhostMaterialSlots.uci

private static function class<ONSVehicle> GetReplayVehicleClass(class<ONSVehicle> vehicleClass)
{
    switch (vehicleClass) {
        case class'ONSHoverBike': return class'BTGhostVehicleManta';
        case class'ONSAttackCraft': return class'BTGhostVehicleRaptor';
        case class'ONSRV': return class'BTGhostVehicleScorpion';
        case class'ONSPRV': return class'BTGhostVehicleHellbender';
        case class'ONSHoverTank': return class'BTGhostVehicleGoliath';
        case class'ONSMobileAssaultStation': return class'BTGhostVehicleLeviathan';
        case class'ONSBomber': return class'BTGhostVehicleBomber';
    }
    return none;
}

private simulated function AddVehicleAttachments()
{
    local int i;
    local class<ONSWeaponPawn> seatClass;

    for (i = 0; i < VehicleBody.DriverWeapons.Length; ++i) {
        AddVehicleAttachment(VehicleBody.DriverWeapons[i].WeaponClass, VehicleBody.DriverWeapons[i].WeaponBone);
    }
    for (i = 0; i < VehicleBody.PassengerWeapons.Length; ++i) {
        seatClass = VehicleBody.PassengerWeapons[i].WeaponPawnClass;
        if (seatClass != none) {
            AddVehicleAttachment(seatClass.default.GunClass, VehicleBody.PassengerWeapons[i].WeaponBone);
        }
    }
}

private simulated function AddVehicleAttachment(class<ONSWeapon> weaponClass, name bone)
{
    local BTClient_GhostProp attachment;

    if (weaponClass == none || bone == '') {
        return;
    }
    attachment = Spawn(class'BTClient_GhostProp', self,, Body.Location, Body.Rotation);
    if (attachment == none) {
        return;
    }
    if (!attachment.SetVisualClass(weaponClass) || !Body.AttachToBone(attachment, bone)) {
        attachment.Destroy();
        return;
    }
    VehicleAttachments[VehicleAttachments.Length] = attachment;
}

simulated final function MoveReplayVehicle(vector targetLocation, rotator targetRotation, vector velocity, int replayCycle)
{
    local vector moveStart, destination, travel;
    local bool bResetPose, bFollowsRise;
    local float elapsed, blend, slopeVelocity;

    moveStart = Body.Location;
    bResetPose = !bHasVehiclePosition || replayCycle != LastVehicleCycle
        || VSize(targetLocation - LastVehicleTarget) > 384.0;
    elapsed = FClamp(Level.TimeSeconds - LastVehicleUpdate, 0.0, 0.1);
    LastVehicleUpdate = Level.TimeSeconds;
    if (bCanReplayWallRide && (bResetPose || Level.TimeSeconds >= NextWallSample)) {
        SampleWallSupport(targetLocation, targetRotation, velocity);
    }
    bFollowsRise = velocity.Z > 8.0 || targetLocation.Z > LastVehicleTarget.Z;
    if (!bResetPose && bWheelSupported && GroundNormal.Z > MinSupportNormalZ) {
        slopeVelocity = -(velocity.X*GroundNormal.X + velocity.Y*GroundNormal.Y)/GroundNormal.Z;
        bFollowsRise = velocity.Z > slopeVelocity + 80.0;
    }

    if (VehicleMotion == none) {
        // Stock SVehicles accept only PHYS_None and PHYS_Karma. An Actor integrates the fall.
        VehicleMotion = self;
        if (Body == self) {
            VehicleMotion = Spawn(class'BTClient_GhostProp', self,, moveStart);
        }
        if (VehicleMotion != none) {
            VehicleMotion.SetPhysics(PHYS_Falling);
        }
    }

    destination = targetLocation;
    if (!bResetPose) {
        blend = 1.0 - Exp(-20.0*elapsed);
        destination = moveStart + blend*(targetLocation - moveStart);
        if (VehicleMotion != none && !bFollowsFlightPath && WallSupportNormal == vect(0,0,0)) {
            // Gravity brings ground vehicles down between recorded samples. Rising samples can lift them.
            if (bFollowsRise) {
                destination.Z = FMax(destination.Z, VehicleMotion.Location.Z);
            } else {
                destination.Z = VehicleMotion.Location.Z;
            }
        }
        destination = SweepReplayMovement(moveStart, destination);
    }

    bWheelSupported = false;
    if (VehicleBody != none || ReplayWheels.Length > 0) {
        UpdateVehiclePose(destination, targetRotation, velocity, elapsed, bResetPose);
        if (!bResetPose && ReplayWheels.Length > 0) {
            destination = ApplyWheelSupport(destination, Body.Rotation);
        }
    } else {
        Body.SetRotation(targetRotation);
    }
    if (!bResetPose) {
        travel = destination - moveStart;
    }
    Body.Move(destination - moveStart);
    if (VehicleMotion != none) {
        VehicleMotion.Move(destination - VehicleMotion.Location);
        if (bResetPose || bFollowsFlightPath || WallSupportNormal != vect(0,0,0)) {
            VehicleMotion.Velocity = vect(0,0,0);
        }
        if (!bFollowsFlightPath && WallSupportNormal == vect(0,0,0)
            && bFollowsRise && (bResetPose || targetLocation != LastVehicleTarget) && velocity.Z > 8.0) {
            VehicleMotion.Velocity.Z = FMax(VehicleMotion.Velocity.Z, velocity.Z);
        }
    }
    LastVehicleTarget = targetLocation;
    LastVehicleCycle = replayCycle;
    bHasVehiclePosition = true;

    UpdateWheels(travel Dot vector(Body.Rotation), elapsed, bResetPose);
}

private simulated function vector SweepReplayMovement(vector start, vector destination)
{
    local vector hitLocation, hitNormal, slide, extent;

    extent = SweepExtent;
    if (start == destination || Trace(hitLocation, hitNormal, destination, start, false, extent) == none) {
        return destination;
    }

    if (ReplayWheels.Length > 0 && (hitNormal.Z > MinSupportNormalZ || (hitNormal Dot WallSupportNormal) > 0.8)) {
        // A wide, upright hull rests above an incline. Let the wheel contacts carry the chassis.
        extent = vect(4,4,4);
        if (Trace(hitLocation, hitNormal, destination, start, false, extent) == none) {
            return destination;
        }
    }

    // Test only world geometry, including movers, without sending Bump or Touch.
    StopVerticalMotion(hitNormal);
    slide = destination - hitLocation;
    slide -= FMin(0.0, slide Dot hitNormal)*hitNormal;
    destination = hitLocation + slide;
    if (Trace(slide, hitNormal, destination, hitLocation, false, extent) != none) {
        StopVerticalMotion(hitNormal);
        destination = slide;
    }
    return destination;
}

private simulated function StopVerticalMotion(vector hitNormal)
{
    if (VehicleMotion != none && Abs(hitNormal.Z) > 0.25 && hitNormal.Z*VehicleMotion.Velocity.Z < 0.0) {
        VehicleMotion.Velocity.Z = 0.0;
    }
}

private simulated function UpdateVehiclePose(
    vector sampleLocation,
    rotator targetRotation,
    vector velocity,
    float elapsed,
    bool bResetPose)
{
    local vector forward, right, planarVelocity, supportNormal;
    local rotator heading, pose, current;
    local float blend;

    current = Body.Rotation;
    heading.Yaw = targetRotation.Yaw;
    if (ReplayWheels.Length > 0 || ONSTreadCraft(VehicleBody) != none) {
        planarVelocity = velocity;
        planarVelocity.Z = 0.0;
        if (!bResetPose) {
            heading.Yaw = current.Yaw;
        }
        if (VSize(planarVelocity) > 40.0) {
            if ((planarVelocity Dot vector(heading)) < 0.0) {
                planarVelocity *= -1.0;
            }
            heading = rotator(planarVelocity);
        }
    }
    blend = FMin(1.0, 12.0*elapsed);
    if (WallSupportNormal != vect(0,0,0)) {
        blend = FMin(1.0, 25.0*elapsed);
    }
    if (!bResetPose) {
        heading.Yaw = current.Yaw + int(blend*Normalize(heading - current).Yaw);
    }
    if (bResetPose || Level.TimeSeconds >= NextGroundSample) {
        SampleGround(sampleLocation, heading);
    }
    forward = vector(heading);
    right = vect(0,0,1) Cross forward;
    pose = heading;
    if (WallSupportNormal != vect(0,0,0)) {
        supportNormal = WallSupportNormal;
        forward = Normal(forward - (forward Dot supportNormal)*supportNormal);
        if (forward == vect(0,0,0)) {
            forward = Normal(right Cross supportNormal);
        }
        right = Normal(supportNormal Cross forward);
        pose = OrthoRotation(forward, right, supportNormal);
    } else if (GroundNormal.Z > 0.0) {
        forward.Z = -(forward Dot GroundNormal)/GroundNormal.Z;
        forward = Normal(forward);
        right = Normal(GroundNormal Cross forward);
        pose = OrthoRotation(forward, right, GroundNormal);
    } else if (ONSHoverCraft(VehicleBody) != none || ONSChopperCraft(VehicleBody) != none
        || ONSPlaneCraft(VehicleBody) != none) {
        pose.Pitch = int(FClamp(velocity.Z*3.0, -4096.0, 4096.0));
        pose.Roll = int(FClamp((velocity Dot right)*4.0, -4096.0, 4096.0));
    }
    if (!bResetPose) {
        pose.Pitch = current.Pitch + int(blend*Normalize(pose - current).Pitch);
        pose.Yaw = current.Yaw + int(blend*Normalize(pose - current).Yaw);
        pose.Roll = current.Roll + int(blend*Normalize(pose - current).Roll);
    }
    Body.SetRotation(pose);
}

private simulated function SampleWallSupport(vector replayLocation, rotator heading, vector velocity)
{
    local vector hitLocation, hitNormal, direction, nearestNormal, travelDirection;
    local float bestDistance, distance;
    local int i;

    NextWallSample = Level.TimeSeconds + GroundSampleInterval;
    bestDistance = 56.0;
    if (Trace(hitLocation, hitNormal, replayLocation - vect(0,0,62), replayLocation, false) != none
        && hitNormal.Z > 0.8) {
        // Prefer normal ground when driving close to a wall.
        bestDistance = FMin(bestDistance, (replayLocation - hitLocation).Z - 8.0);
    }
    heading.Pitch = 0;
    heading.Roll = 0;
    travelDirection = Normal(velocity);
    for (i = 0; i < 4; ++i) {
        direction = vector(heading);
        heading.Yaw += 16384;
        if (Trace(hitLocation, hitNormal, replayLocation + direction*80.0, replayLocation, false) == none
            || hitNormal.Z < -0.35 || hitNormal.Z > 0.8
            || Abs(hitNormal Dot travelDirection) > 0.45) {
            continue;
        }
        distance = (replayLocation - hitLocation) Dot hitNormal;
        if (distance > 4.0 && distance < bestDistance) {
            bestDistance = distance;
            nearestNormal = hitNormal;
        }
    }
    WallSupportNormal = nearestNormal;
}

private simulated function SampleGround(vector sampleLocation, rotator heading)
{
    local int i;
    local vector point, hitLocation, hitNormal, supportNormal;

    NextGroundSample = Level.TimeSeconds + GroundSampleInterval;
    if (ReplayWheels.Length > 0 && Trace(hitLocation, hitNormal,
        sampleLocation - vect(0,0,96), sampleLocation + vect(0,0,16), false) != none && hitNormal.Z > MinSupportNormalZ) {
        supportNormal = hitNormal;
    }
    for (i = 0; i < GroundProbeOffsets.Length; ++i) {
        point = sampleLocation + (GroundProbeOffsets[i] >> heading);
        if (Trace(hitLocation, hitNormal, point - GroundProbeDepth*vect(0,0,1), point, false) != none
            && hitNormal.Z > MinSupportNormalZ) {
            supportNormal += hitNormal;
        }
    }
    GroundNormal = Normal(supportNormal);
}

private simulated function vector ApplyWheelSupport(vector candidate, rotator pose)
{
    local int i, contacts;
    local vector point, up, hitLocation, hitNormal, correctionDirection;
    local float distance, depth, lift, alignment;

    up = vect(0,0,1) >> pose;
    correctionDirection = vect(0,0,1);
    if (WallSupportNormal != vect(0,0,0)) {
        correctionDirection = WallSupportNormal;
        lift = -24.0;
    }
    for (i = 0; i < ReplayWheels.Length; ++i) {
        point = candidate + (ReplayWheels[i].Offset >> pose);
        depth = ReplayWheels[i].Radius + ReplayWheels[i].Travel;
        ReplayWheels[i].TargetSuspension = -ReplayWheels[i].Travel;
        ReplayWheels[i].SupportProjection = 0.0;
        if (Trace(hitLocation, hitNormal, point - depth*up, point + depth*up, false) != none
            && (hitNormal Dot correctionDirection) > MinSupportNormalZ && (hitNormal Dot up) > 0.35) {
            distance = ReplayWheels[i].Radius - ((point - hitLocation) Dot hitNormal);
            alignment = hitNormal Dot up;
            ReplayWheels[i].TargetSuspension = distance/alignment;
            ReplayWheels[i].SupportProjection = (hitNormal Dot correctionDirection)/alignment;
            bWheelSupported = bWheelSupported || distance >= -2.0;
            lift = FMax(lift, distance/(hitNormal Dot correctionDirection));
            ++contacts;
        }
    }
    if (contacts < 2) {
        lift = FMax(lift, 0.0);
    }
    if (lift != 0.0) {
        candidate += lift*correctionDirection;
        StopVerticalMotion(vect(0,0,1));
    }
    for (i = 0; i < ReplayWheels.Length; ++i) {
        ReplayWheels[i].TargetSuspension = FClamp(ReplayWheels[i].TargetSuspension - lift*ReplayWheels[i].SupportProjection,
            -ReplayWheels[i].Travel, ReplayWheels[i].Travel);
    }
    return candidate;
}

simulated final function UpdateDrivingVisual(vector velocity, bool bAudible)
{
    local float speed;
    local bool bMoving;

    speed = VSize(velocity);
    bMoving = speed > 8.0;
    if (bMoving != bDrivingVisual) {
        bDrivingVisual = bMoving;
        if (VehicleBody != none) {
            VehicleBody.bDriving = bMoving;
        }
        if (bMoving && Body.HasAnim('Drive')) {
            Body.LoopAnim('Drive');
        } else if (!bMoving) {
            if (Body.HasAnim('Idle')) {
                Body.LoopAnim('Idle');
            } else if (Body.HasAnim('Drive')) {
                Body.StopAnimating();
            }
        }
    }

    if (bMoving && bAudible && !Body.bHidden && EngineSound != none) {
        Body.AmbientSound = EngineSound;
        Body.SoundPitch = byte(FClamp(64.0 + speed*0.06, 64.0, 128.0));
    } else {
        Body.AmbientSound = none;
    }
}

private simulated function UpdateWheels(float forwardTravel, float elapsed, bool bResetPose)
{
    local rotator wheelRotation;
    local int i, angle;
    local float blend;

    blend = FMin(1.0, 16.0*elapsed);
    for (i = 0; i < ReplayWheels.Length; ++i) {
        if (ReplayWheels[i].Bone == '') {
            continue;
        }
        if (bResetPose) {
            ReplayWheels[i].RotationUnits = 0.0;
            ReplayWheels[i].Suspension = ReplayWheels[i].TargetSuspension;
        } else {
            ReplayWheels[i].RotationUnits = (ReplayWheels[i].RotationUnits
                + forwardTravel*RadiansToRotationUnits/ReplayWheels[i].Radius) % 65536.0;
            ReplayWheels[i].Suspension = Lerp(blend, ReplayWheels[i].Suspension, ReplayWheels[i].TargetSuspension);
        }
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
        Body.SetBoneRotation(ReplayWheels[i].Bone, wheelRotation, 0, 1.0);
        if (ReplayWheels[i].Travel > 0.0) {
            Body.SetBoneDirection(ReplayWheels[i].Bone, rot(0,0,0),
                ReplayWheels[i].Suspension*(vect(0,0,1) >> Body.Rotation), 1.0, 0);
        }
    }
}

simulated final function UpdateAppearance(color tint, float opacity)
{
    local int i;

    Body.bHidden = opacity <= 0.0;
    Body.AmbientGlow = 90;
    if (Level.TimeSeconds < FlashUntil) {
        Body.AmbientGlow = 255;
    }

    for (i = 0; i < ReplaySkins.Length; ++i) {
        if (ReplaySkins[i].Tint != none) {
            ReplaySkins[i].Tint.Color = tint;
        }
    }

    for (i = 0; i < VehicleAttachments.Length; ++i) {
        if (VehicleAttachments[i] != none) {
            VehicleAttachments[i].UpdateAppearance(tint, opacity);
        }
    }
}

simulated final function FlashFire(byte fireMode)
{
    FlashUntil = Level.TimeSeconds + 0.08 + 0.04*fireMode;
}

event FellOutOfWorld(eKillZType killType) {}

simulated function Destroyed()
{
    local int i;

    if (Body != none) {
        Body.Skins.Length = 0;
    }
    for (i = 0; i < ReplaySkins.Length; ++i) {
        if (ReplaySkins[i].Blend == none) {
            continue;
        }
        ReplaySkins[i].Blend.Material = none;
        ReplaySkins[i].Tint.Material = none;
        ReplaySkins[i].Combined.Material1 = none;
        ReplaySkins[i].Combined.Material2 = none;
        ReplaySkins[i].Combined.FallbackMaterial = none;
        Level.ObjectPool.FreeObject(ReplaySkins[i].Blend);
        Level.ObjectPool.FreeObject(ReplaySkins[i].Tint);
        Level.ObjectPool.FreeObject(ReplaySkins[i].Combined);
    }
    ReplaySkins.Length = 0;

    if (VehicleMotion != none && VehicleMotion != self) {
        VehicleMotion.Destroy();
    }
    for (i = 0; i < VehicleAttachments.Length; ++i) {
        if (VehicleAttachments[i] != none) {
            VehicleAttachments[i].Destroy();
        }
    }
    if (VehicleBody != none) {
        VehicleBody.Destroy();
    }
    Super.Destroyed();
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
    bIgnoreEncroachers=true
    bIgnoreOutOfWorld=true
    bCanTeleport=false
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
