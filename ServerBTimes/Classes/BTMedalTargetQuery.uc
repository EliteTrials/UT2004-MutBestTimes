class BTMedalTargetQuery extends Info;

const PAGE_SIZE = 12;
const QUERY_BUDGET = 24;
const SNAPSHOT_LIFETIME = 120.0;

var BTMedalTarget Target;
var private BTClient_ClientReplication Client;
var private array<BTClient_ClientReplication.sMedalTargetRow> Results;
var private int Revision, RequestId, Page, Cursor, UnpinnedCount;
var private byte TargetTier, Difficulty;
var private bool bPinnedOnly, bBuilding;
var private float ExpiresAt;

final function RequestPage(int id, int pageIndex, byte tier, byte category, bool bPinned)
{
    Client = BTClient_ClientReplication(Owner);
    if (Client == none || Target == none) {
        Destroy();
        return;
    }

    RequestId = id;
    Page = Max(0, pageIndex);
    if (pageIndex < 0 || bBuilding || Level.TimeSeconds >= ExpiresAt
        || tier != TargetTier || category != Difficulty || bPinned != bPinnedOnly) {
        TargetTier = tier;
        Difficulty = category;
        bPinnedOnly = bPinned;
        StartBuild();
    } else {
        SendPage();
    }
}

private function StartBuild()
{
    Page = 0;
    Revision = Target.Revision;
    Cursor = 0;
    Results.Length = 0;
    UnpinnedCount = 0;
    bBuilding = true;
    SetTimer(0.025, true);
}

event Timer()
{
    local int count, limit;
    local BTClient_ClientReplication.sMedalTargetRow row;

    if (Client == none || Client.bDeleteMe) {
        Destroy();
        return;
    }
    if (!bBuilding) {
        Destroy();
        return;
    }
    if (Revision != Target.Revision) {
        StartBuild();
    }

    count = Target.GetPersonalRecordCount(Client.myPlayerSlot);
    limit = Min(count, Cursor + QUERY_BUDGET);
    while (Cursor < limit) {
        if (Target.BuildTarget(Client.myPlayerSlot, Cursor, row)
            && (TargetTier == 0 || row.TargetTier == TargetTier)
            && (Difficulty == 0 || row.Difficulty == Difficulty)
            && (!bPinnedOnly || row.bPinned)) {
            InsertResult(row);
        }
        ++Cursor;
    }
    if (Cursor >= count) {
        bBuilding = false;
        SendPage();
    }
}

private function InsertResult(BTClient_ClientReplication.sMedalTargetRow row)
{
    local int first, last, middle;
    local int gap, otherGap;

    gap = Round((row.PersonalTime - row.TargetTime)*100.0);
    last = Results.Length;
    while (first < last) {
        middle = (first + last)/2;
        otherGap = Round((Results[middle].PersonalTime - Results[middle].TargetTime)*100.0);
        if (otherGap < gap || (otherGap == gap && Results[middle].MapIndex < row.MapIndex)) {
            first = middle + 1;
        } else {
            last = middle;
        }
    }
    Results.Insert(first, 1);
    Results[first] = row;
}

final function UpdatePinState(int mapIndex, string mapName, bool bPinned)
{
    local int i;

    for (i = 0; i < Results.Length; ++i) {
        if (Results[i].MapIndex == mapIndex && Results[i].MapName == mapName) {
            if (Results[i].bPinned != bPinned) {
                Results[i].bPinned = bPinned;
                if (bPinnedOnly) {
                    UnpinnedCount += 1 - 2*int(bPinned);
                }
            }
            break;
        }
    }
    if (!bBuilding) {
        KeepSnapshot();
    }
}

private function SendPage()
{
    local int i, first, end;

    Page = Clamp(Page, 0, Max(0, Results.Length - 1)/PAGE_SIZE);
    first = Page*PAGE_SIZE;
    end = Min(first + PAGE_SIZE, Results.Length);
    Client.ClientBeginMedalTargetPage(
        RequestId,
        Page,
        Max(1, (Results.Length + PAGE_SIZE - 1)/PAGE_SIZE),
        Results.Length - UnpinnedCount);
    for (i = first; i < end; ++i) {
        // Keep unpinned slots in the snapshot so later pages keep their original offsets.
        if (!bPinnedOnly || Results[i].bPinned) {
            Client.ClientAddMedalTargetRow(RequestId, Results[i]);
        }
    }
    Client.ClientEndMedalTargetPage(RequestId);
    KeepSnapshot();
}

private function KeepSnapshot()
{
    ExpiresAt = Level.TimeSeconds + SNAPSHOT_LIFETIME;
    SetTimer(SNAPSHOT_LIFETIME, false);
}

defaultproperties
{
    RemoteRole=ROLE_None
}
