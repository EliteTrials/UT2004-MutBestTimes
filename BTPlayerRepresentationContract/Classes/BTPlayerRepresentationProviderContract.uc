class BTPlayerRepresentationProviderContract extends Actor
    abstract;

simulated function bool MeasurePlayerPresentation(
    Canvas C,
    PlayerReplicationInfo PRI,
    string PlayerName,
    Font PlayerFont,
    Color TextColor,
    float TextScale,
    float MaxWidth,
    float MaxHeight,
    name ContextId,
    out float DesiredWidth,
    out float DesiredHeight)
{
    return false;
}

simulated function bool RenderPlayerPresentation(
    Canvas C,
    PlayerReplicationInfo PRI,
    string PlayerName,
    Font PlayerFont,
    Color TextColor,
    float TextScale,
    float X,
    float Y,
    float MaxWidth,
    float MaxHeight,
    name ContextId,
    out float RenderedWidth,
    out float RenderedHeight)
{
    return false;
}

defaultproperties
{
    RemoteRole=ROLE_None
    bHidden=true
    bAlwaysRelevant=false
    bCollideActors=false
    bBlockActors=false
    bBlockPlayers=false
    bCollideWorld=false
}
