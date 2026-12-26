// Destructive lifecycle fixture. Use only in a disposable loopback test install.
class BTPlayProbe extends Mutator;
var bool reloaded, enabled;
var int startMs, previousMs, phase, joined, stage, samples;
var float previousGame, clockSample;
var string lastState;
var MutBestTimes bt;

function PostBeginPlay()
{
    super.PostBeginPlay();
    enabled = Level.NetMode == NM_DedicatedServer
        && InStr(Level.GetLocalURL(), "ProbeOnly=1") >= 0;
    reloaded = InStr(Level.GetLocalURL(), "SecondLoad=1") >= 0;
}

// Short test only. The level clock is calendar time and can jump.
function int Wall()
{
    return ((Level.Hour*60+Level.Minute)*60+Level.Second)*1000+Level.Millisecond;
}

function Stall()
{
    local int i,j;
    local float x;
    for (i=0;i<440;i++)
        for (j=0;j<8000;j++)
            x = Sin(x+1.0);
}

function Tick(float dt)
{
    local int now,elapsed,age;
    local float c;
    local Controller ctrl;
    local PlayerController pc;
    local PlayerReplicationInfo pri;
    local BTClient_ClientReplication cr;
    local string report;
    if (!enabled) return;
    now=Wall();
    if (samples==0) {
        startMs=now;
        previousMs=now;
        previousGame=Level.TimeSeconds;
        Clock(clockSample);
        foreach AllActors(class'MutBestTimes',bt) break;
        Log("start"@now@bt@reloaded,'PlayProbe');
    }
    samples++;
    elapsed=now-startMs;
    if(elapsed<0) elapsed+=86400000;
    if (now-previousMs>=500 || now<previousMs) {
        UnClock(clockSample);
        c=clockSample;
        Log("sample"@elapsed@now@Level.TimeDilation@(Level.TimeSeconds-previousGame)@c@samples,'PlayProbe');
        previousMs=now;
        previousGame=Level.TimeSeconds;
        clockSample=0;
        Clock(clockSample);
    }
    if (phase==0 && elapsed>=2000) { Level.TimeDilation=0.5; phase++; }
    if (phase==1 && elapsed>=5000) { Level.TimeDilation=2.0; phase++; }
    if (phase==3) { Log("stall_end"@elapsed,'PlayProbe'); phase++; }
    if (phase==2 && elapsed>=8000) { Level.TimeDilation=1.0; phase++; Log("stall"@elapsed,'PlayProbe'); Stall(); }

    for(ctrl=Level.ControllerList;ctrl!=none;ctrl=ctrl.NextController) {
        pc=PlayerController(ctrl);
        if (pc==none || pc.Player==none || pc.PlayerReplicationInfo==none) continue;
        pri=pc.PlayerReplicationInfo;
        cr=class'BTClient_ClientReplication'.static.GetCRI(pri);
        report=string(pc.GetStateName())@"only="$pri.bOnlySpectator@"spec="$pri.bIsSpectator@"pawn="$(pc.Pawn!=none)@"bot="$pri.bBot;
        if(cr!=none) report=report@"slot="$cr.PlayerIndex@"brief="$cr.bBriefingSpawnPending@"level="$cr.PlayingLevel;
        if(bt!=none && bt.CheckPointHandler!=none) report=report@"practice="$bt.CheckPointHandler.IsCheckpointPractice(pc);
        if(report!=lastState) {Log("state"@elapsed@report,'PlayProbe');lastState=report;}
        if (cr==none || cr.PlayerIndex<0 || pri.bBot || bt==none) continue;
        if (reloaded) continue;
        if (joined==0) joined=elapsed+1;
        age=elapsed-joined;
        if(stage==0 && age>1500) {
            stage++;
            if(cr.bBriefingSpawnPending) class'BTTrialBriefing'.static.FinishArrival(bt,cr,true,false);
            else if(pc.Pawn==none) Level.Game.RestartPlayer(pc);
        }
        if(stage==1 && age>2300) {
            stage=10;
            Log("cp1"@elapsed@bt.CheckPointHandler.SetPersonalCheckpoint(pc,false),'PlayProbe');
        }
        if(stage==10 && age>2800) {
            stage=11;
            Log("cp2"@elapsed@bt.CheckPointHandler.SetPersonalCheckpoint(pc,false),'PlayProbe');
        }
        if(stage==11 && age>3200) {
            stage=12;
            Log("restore"@elapsed@bt.CheckPointHandler.RestoreCheckpointHistory(cr,1),'PlayProbe');
        }
        if(stage==12 && age>4200) {
            stage=2; Log("death"@elapsed,'PlayProbe');
            if(pc.Pawn!=none) pc.Pawn.Died(pc,class'DamageType',pc.Pawn.Location);
        }
        if(stage==2 && age>5500) { stage++; if(pc.Pawn==none) Level.Game.RestartPlayer(pc); }
        if(stage==3 && age>7500) { stage++; Log("spectate"@elapsed,'PlayProbe');pc.BecomeSpectator(); }
        if(stage==4 && age>10000) { stage++; Log("join"@elapsed,'PlayProbe');pc.BecomeActivePlayer(); }
        if(stage==5 && age>12000) { stage++; if(pc.Pawn==none) Level.Game.RestartPlayer(pc); }
        if(stage==7 && age>15600 && cr.bBriefingSpawnPending) {
            stage++;
            class'BTTrialBriefing'.static.FinishArrival(bt,cr,true,false);
        }
        if(stage==6 && age>14000) {
            stage++;
            Log("reconnect"@elapsed,'PlayProbe');
            pc.ClientTravel("127.0.0.1:19784?Name=Playprobe?SpectatorOnly=0",TRAVEL_Absolute,false);
        }
    }
    if(!reloaded && elapsed>23500 && stage<20) {
        stage=20;
        Log("travel"@elapsed,'PlayProbe');
        Level.ServerTravel("STR-TechChallenge-01-C?game=UT04TrialGame.UT04Trial_SoloGameInfo?Mutator=ServerBTimes.MutBestTimes,BTPlayProbe.BTPlayProbe?ProbeOnly=1?SecondLoad=1?NumBots=0?NoBots=1?QuickStart=1",false);
    }
}

function ServerTraveling(string url, bool bItems)
{
    if(enabled) Log("travel_hook"@Wall(),'PlayProbe');
    super.ServerTraveling(url,bItems);
}

function NotifyLogout(Controller exiting)
{
    if(enabled) Log("logout"@Wall()@exiting,'PlayProbe');
    super.NotifyLogout(exiting);
}
defaultproperties
{
    GroupName="BTPlayProbe"
    bAlwaysTick=True
}
