//==============================================================================
// (C) 2005-2014 Eliot All Rights Reserved
//==============================================================================
class BTClient_RewardLocalMessage extends BTClient_PremLocalMessage;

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
    local BTClient_ClientReplication client;

    client = BTClient_ClientReplication(source);
    if (client != none) {
        C.CurY += FMax(0.0, client.CompletionRewardY - C.ClipY*default.PosY);
    }
    class'BTClient_Resources'.static.DrawScaledHUDNotification(C, message, XL, YL);
}

defaultproperties
{
    Lifetime=10
    bComplexString=true

    DrawColor=(R=128,G=0,B=255,A=255)
    FontSize=-1

    StackMode=SM_Down
    PosY=0.30
}
