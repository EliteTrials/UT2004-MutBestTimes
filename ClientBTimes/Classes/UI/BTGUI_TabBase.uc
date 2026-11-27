class BTGUI_TabBase extends UT2K4TabPanel;

const TrialTabFrameTop = 0.010;
const TrialTabFrameBottom = 0.950;
const TrialTabListWidth = 0.588;
const TrialTabDetailsLeft = 0.598;

function PostInitPanel();

function ShowPanel( bool bShow )
{
    super.ShowPanel( bShow );

    if( bShow && PlayerOwner().Level.NetMode == NM_Standalone )
    {
        PlayerOwner().SetPause( false );
    }
}
