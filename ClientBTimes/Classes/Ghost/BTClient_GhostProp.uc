// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_GhostProp extends Actor;

var() const FadeColor PulseMaterial;

var private array<ColorModifier> SkinTints;
var private float FlashUntil;

simulated final function bool SetVisualClass(class<Actor> visualClass)
{
    local Material skin;
    local Combiner combined;
    local FinalBlend blend;
    local ColorModifier tint;
    local int i;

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
    SkinTints.Length = Skins.Length;
    for (i = 0; i < Skins.Length; ++i) {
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
        blend.FallbackMaterial = skin;

        Skins[i] = blend;
        SkinTints[i] = tint;
    }
    return true;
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
    bAcceptsProjectors=false
    bShadowCast=false
    bActorShadows=false
    RemoteRole=ROLE_None

    MaxLights=0
}
