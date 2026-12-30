class BTMapAuthorPlayerName extends Actor
    dependson(BTPlayerRepresentation);

static final function bool MeasurePlayerName(
    Canvas C,
    PlayerReplicationInfo PRI,
    string PlayerName,
    Font PlayerFont,
    Color TextColor,
    float TextScale,
    float AvailableWidth,
    float AvailableHeight,
    out float DesiredWidth,
    out float DesiredHeight)
{
    return class'BTPlayerRepresentation'.static.MeasurePlayerPresentation(
        C, PRI, PlayerName, PlayerFont, TextColor, TextScale,
        AvailableWidth, AvailableHeight, 'MapLabel', DesiredWidth, DesiredHeight);
}

static final function bool DrawPlayerName(
    Canvas C,
    PlayerReplicationInfo PRI,
    string PlayerName,
    Font PlayerFont,
    Color TextColor,
    float TextScale,
    float X,
    float Y,
    float AvailableWidth,
    float AvailableHeight,
    out float RenderedWidth,
    out float RenderedHeight)
{
    return class'BTPlayerRepresentation'.static.RenderPlayerPresentation(
        C, PRI, PlayerName, PlayerFont, TextColor, TextScale, X, Y,
        AvailableWidth, AvailableHeight, 'MapLabel', RenderedWidth, RenderedHeight);
}

defaultproperties
{
    bHidden=true
    RemoteRole=ROLE_None
}
