class BTClient_CheckPointSetMessage extends CriticalEventPlus
    dependson(BTLevelCompletionEventInfo);

#exec audio import file="Resources/checkpoint.wav" name="CheckPoint" group="Sounds"

var localized string ReceiveString;

static simulated function ClientReceive(
    PlayerController P,
    optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1,
    optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject)
{
    local BTClient_ClientReplication client;
    local BTLevelCompletionEventInfo.sLevelCompletion notice;

    if (RelatedPRI_1 != P.PlayerReplicationInfo) {
        return;
    }

    client = class'BTClient_ClientReplication'.static.GetRep(P);
    if (client == none) {
        return;
    }
    notice.LevelName = default.ReceiveString;
    notice.Outcome = LCO_Checkpoint;
    notice.FinishTime = Switch*0.01 + 0.001;
    notice.bUsedCheckpoint = true;
    client.ClientShowLevelCompletion(notice, "");
}

defaultproperties
{
    ReceiveString="New Checkpoint"
}
