// Independent of the record checkpoint. The saved per-PB mask is the retry ledger.
class BTMedalSync extends Info;

struct MedalEntry
{
    var int PlayerId, Mask;
    var string Guid;
};

var private MutBestTimes BT;
var private BTRecordSync Sync;
var private BTDiscordRecordNotifier Request;
var private array<MedalEntry> Sent;
var private string SentBoard, Body;
var private int Board, Row, Failures, AcceptedBatches;
var private bool bScanning, bWaiting, bDeferred;

final function Start(MutBestTimes mutator, bool forceAll)
{
    BT = mutator;
    Sync = BTRecordSync(Owner);
    if (forceAll)
    {
        BT.RDat.MedalResetBoard = 1;
        BT.RDatManager.MarkDirty();
        Board = 0;
        Row = 0;
    }
    if (!bScanning)
    {
        Board = 0;
        Row = 0;
        bScanning = true;
        SetTimer(0.25, true);
    }
}

final function string Status()
{
    return "Medal upload running=" $ bScanning @ "boards=" $ Board $ "/" $ BT.RDat.Rec.Length
        @ "deferred=" $ BT.RDat.DeferredAwards.Length @ "failures=" $ Failures;
}

private final function string Header()
{
    return "kind=medals&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128)
        $ "&server=" $ class'BTOnlineService'.static.EncodeField(Sync.ServerName(), 128)
        $ "&mode=" $ class'BTRecordSync'.static.ModeFor(SentBoard)
        $ "&map=" $ class'BTOnlineService'.static.EncodeField(SentBoard, 200) $ "&entries=";
}

private final function BuildBatch()
{
    local int budget, mask, i;
    local string entry;
    local MedalEntry item;
    local BTServer_RecordsData.sSoloRecord run;

    bDeferred = BT.RDat.DeferredAwards.Length > 0;
    if (bDeferred)
    {
        SentBoard = BT.RDat.DeferredAwards[0].BoardName;
        item.Guid = BT.RDat.DeferredAwards[0].Guid;
        item.Mask = BT.RDat.DeferredAwards[0].Mask;
        Sent[0] = item;
        Body = Header() $ item.Guid $ ":" $ item.Mask;
        return;
    }
    budget = 1024;
    while (Board < BT.RDat.Rec.Length && budget > 0)
    {
        // Reset a board once, immediately before scanning it. Map travel can resume
        // from the saved masks without forcing previously acknowledged boards again.
        if (BT.RDat.MedalResetBoard == Board + 1)
        {
            for (i = 0; i < BT.RDat.Rec[Board].PSRL.Length; ++i)
                BT.RDat.Rec[Board].PSRL[i].SyncedMedals = 0;
            ++BT.RDat.MedalResetBoard;
            BT.RDatManager.MarkDirty();
        }
        SentBoard = BT.RDat.Rec[Board].TMN;
        while (Row < BT.RDat.Rec[Board].PSRL.Length && budget-- > 0)
        {
            run = BT.RDat.Rec[Board].PSRL[Row];
            mask = class'BTServer_RecordsData'.static.GetEarnedMedalMask(run.Flags) & 63;
            if (mask != 0 && mask != run.SyncedMedals && class'BTRecordSync'.static.InvalidRowReason(BT.PDat, run) == "")
            {
                if (Body == "")
                    Body = Header();
                item.PlayerId = run.PLs;
                item.Guid = BT.PDat.Player[run.PLs - 1].PLID;
                item.Mask = mask;
                entry = Eval(Sent.Length > 0, ",", "") $ item.Guid $ ":" $ mask;
                if (Len(Body) + Len(entry) > 2036 || Sent.Length >= 48)
                    break;
                Body $= entry;
                Sent[Sent.Length] = item;
            }
            ++Row;
        }
        if (Body != "")
            return;
        ++Board;
        Row = 0;
    }
    if (Board >= BT.RDat.Rec.Length)
    {
        BT.RDat.MedalResetBoard = 0;
        bScanning = false;
    }
}

private final function Accepted()
{
    local int i, index, slot;
    if (bDeferred)
    {
        // A second deletion may have added awards while this request was in flight.
        if (BT.RDat.DeferredAwards.Length > 0 && BT.RDat.DeferredAwards[0].Mask == Sent[0].Mask)
            BT.RDat.DeferredAwards.Remove(0, 1);
    }
    else
    {
        index = BT.RDat.FindRecord(SentBoard);
        if (index >= 0)
        {
            for (i = 0; i < Sent.Length; ++i)
            {
                if (Sent[i].PlayerId > BT.PDat.Player.Length || !(BT.PDat.Player[Sent[i].PlayerId-1].PLID ~= Sent[i].Guid))
                    continue;
                slot = BT.RDat.FindRecordSlot(index, Sent[i].PlayerId);
                if (slot >= 0)
                    BT.RDat.Rec[index].PSRL[slot].SyncedMedals = byte(Sent[i].Mask);
            }
        }
    }
    BT.RDatManager.MarkDirty();
    ++AcceptedBatches;
    Failures = 0;
    Sent.Length = 0;
    Body = "";
    bWaiting = false;
    Request = none;
}

event Timer()
{
    if (bWaiting)
    {
        if (Request != none && !Request.bDeleteMe)
            return;
        bWaiting = false;
        ++Failures;
        Log("Medal upload retry scheduled for" @ SentBoard, 'BTRecordSync');
        SetTimer(FMin(300.0, 5.0 * (1 << Min(Failures, 6))), true);
        return;
    }
    SetTimer(0.25, true);
    if (!Sync.CanSendMedals())
        return;
    if (bScanning && Body == "")
        BuildBatch();
    if (!bScanning)
    {
        // Never save a partially applied record page for a medal checkpoint.
        if (AcceptedBatches > 0 && !Sync.bRunning)
        {
            if (!BT.SaveRecords())
            {
                SetTimer(30.0, true);
                return;
            }
            AcceptedBatches = 0;
        }
        if (AcceptedBatches == 0)
            SetTimer(0.0, false);
        return;
    }
    if (Sent.Length == 0)
        return;
    Request = Spawn(class'BTDiscordRecordNotifier', self);
    bWaiting = true;
    if (Request != none)
    {
        Request.OnBatchAccepted = Accepted;
        Request.Begin(Body, Sent.Length);
    }
}

event Destroyed()
{
    if (Request != none)
        Request.Destroy();
    super.Destroyed();
}

defaultproperties
{
    RemoteRole=ROLE_None
}
