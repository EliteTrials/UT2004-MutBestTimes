class BTClient_LocalMessage extends CriticalEventPlus;

// Make a copy of the temporary ClientMessage
static function string GetString( optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1, optional PlayerReplicationInfo RelatedPRI_2,
    optional Object Source )
{
    // The HUD notification renderer treats pipes as line breaks.
    return Repl(BTClient_ClientReplication(Source).ClientMessage, "|", " / ");
}

static function RenderComplexMessage(
    Canvas C,
    out float XL,
    out float YL,
    optional string message,
    optional int messageSwitch,
    optional PlayerReplicationInfo receiver,
    optional PlayerReplicationInfo instigator,
    optional Object source)
{
    class'BTClient_Resources'.static.DrawScaledHUDNotification(C, message, XL, YL);
}

defaultproperties
{
    bComplexString=true
    bIsUnique=false
}
