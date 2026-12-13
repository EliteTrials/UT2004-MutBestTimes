//==============================================================================
// BTClient_TrailerMenu.uc (C) 2005-2009 Eliot and .:..:. All Rights Reserved
/* Tasks:
            User-Friendly Trailer configuration menu
*/
//  Coded by Eliot
//  Updated @ XX/XX/2009
//==============================================================================
Class BTClient_TrailerMenu Extends FloatingWindow;

var automated GUIButton b_Save, b_Reset;
var automated BTGUI_ColorSlider s_Red[2], s_Green[2], s_Blue[2];
var automated GUILabel l_TrailerColor[2];
var editconst ColorModifier SlideColor[6];
var automated GUISectionBackground sbg_render;
var automated GUIImage TrailerBounds;
var editconst BTClient_TrailerInfo myTrailerInfo;
var automated GUIEditBox TrailerTex;
var() vector Trailer_Offset;
var() int Incr;
var int A;

// Used for saving.
var editconst bool bCanSave;

var float LastSaveTime;

Function InitializeTrailer()
{
    local Pawn P;
    local BTClient_TrailerInfo TrailerHandler;

    myTrailerInfo = none;
    P = PlayerOwner().Pawn;
    if( P != None )
    {
        foreach P.DynamicActors( class'BTClient_TrailerInfo', TrailerHandler )
        {
            if( TrailerHandler.Pawn == P )
            {
                myTrailerInfo = TrailerHandler;
                break;
            }
        }
    }

    if( myTrailerInfo == none )
    {
        Controller.CloseMenu( true );
    }
}

Function Opened( GUIComponent Sender )
{
    InitializeTrailer();

    // Setup color for sliders...
    SlideColor[0] = ColorModifier(PlayerOwner().Level.ObjectPool.AllocateObject( Class'ColorModifier' ));
    SlideColor[0].Material = s_Red[0].FillImage;
    SlideColor[0].Color.R = 255;
    SlideColor[0].Color.G = 0;
    SlideColor[0].Color.B = 0;
    SlideColor[3].Color.A = 255;
    s_Red[0].FillImage = SlideColor[0];

    SlideColor[1] = ColorModifier(PlayerOwner().Level.ObjectPool.AllocateObject( Class'ColorModifier' ));
    SlideColor[1].Material = s_Green[0].FillImage;
    SlideColor[1].Color.R = 0;
    SlideColor[1].Color.G = 255;
    SlideColor[1].Color.B = 0;
    SlideColor[3].Color.A = 255;
    s_Green[0].FillImage = SlideColor[1];

    SlideColor[2] = ColorModifier(PlayerOwner().Level.ObjectPool.AllocateObject( Class'ColorModifier' ));
    SlideColor[2].Material = s_Blue[0].FillImage;
    SlideColor[2].Color.R = 0;
    SlideColor[2].Color.G = 0;
    SlideColor[2].Color.B = 255;
    SlideColor[3].Color.A = 255;
    s_Blue[0].FillImage = SlideColor[2];

    // Second one
    SlideColor[3] = ColorModifier(PlayerOwner().Level.ObjectPool.AllocateObject( Class'ColorModifier' ));
    SlideColor[3].Material = s_Red[1].FillImage;
    SlideColor[3].Color.R = 255;
    SlideColor[3].Color.G = 0;
    SlideColor[3].Color.B = 0;
    SlideColor[3].Color.A = 255;
    s_Red[1].FillImage = SlideColor[3];

    SlideColor[4] = ColorModifier(PlayerOwner().Level.ObjectPool.AllocateObject( Class'ColorModifier' ));
    SlideColor[4].Material = s_Green[1].FillImage;
    SlideColor[4].Color.R = 0;
    SlideColor[4].Color.G = 255;
    SlideColor[4].Color.B = 0;
    SlideColor[3].Color.A = 255;
    s_Green[1].FillImage = SlideColor[4];

    SlideColor[5] = ColorModifier(PlayerOwner().Level.ObjectPool.AllocateObject( Class'ColorModifier' ));
    SlideColor[5].Material = s_Blue[1].FillImage;
    SlideColor[5].Color.R = 0;
    SlideColor[5].Color.G = 0;
    SlideColor[5].Color.B = 255;
    SlideColor[3].Color.A = 255;
    s_Blue[1].FillImage = SlideColor[5];
    Super.Opened(Sender);

    InitializePreview();
}

Function Closed( GUIComponent Sender, bool bCancelled )
{
    local int i;

    ReleasePreviewActors();
    ReleaseSliderColors();
    Super.Closed(Sender,bCancelled);
}

event Free()
{
    ReleasePreviewActors();
    ReleaseSliderColors();
    super.Free();
}

private function ReleasePreviewActors()
{
    if (IsTrailerInfoUsable()) {
        myTrailerInfo.DestroyPreviewCopy();
    }
    myTrailerInfo = none;
}

private function ReleaseSliderColors()
{
    local PlayerController player;
    local LevelInfo previewLevel;
    local int i;

    player = PlayerOwner();
    if (player != none) {
        if (!player.bDeleteMe) {
            previewLevel = player.Level;
        }
    }

    for (i = 0; i < 6; ++i) {
        if (SlideColor[i] == none) {
            continue;
        }
        if (previewLevel != none) {
            if (!previewLevel.bLevelChange) {
                SlideColor[i].Material = SlideColor[i].Default.Material;
                SlideColor[i].Color = SlideColor[i].Default.Color;
                previewLevel.ObjectPool.FreeObject(SlideColor[i]);
            }
        }
        SlideColor[i] = none;
    }
}

private function BTClient_PreviewTrailer GetPreviewTrailer()
{
    if (!IsTrailerInfoUsable()) {
        myTrailerInfo = none;
        return none;
    }
    return myTrailerInfo.GetPreviewCopy();
}

private function bool IsTrailerInfoUsable()
{
    if (myTrailerInfo == none) {
        return false;
    }
    if (myTrailerInfo.bDeleteMe) {
        return false;
    }
    if (myTrailerInfo.Level == none) {
        return false;
    }
    return !myTrailerInfo.Level.bLevelChange;
}

// Update ini config
Function SaveData()
{
    local BTClient_PreviewTrailer preview;

    PlayerOwner().ServerMutate
    (
        "SetTrailerColor"
        @ s_Red[0].Value
        @ s_Green[0].Value
        @ s_Blue[0].Value
        @ s_Red[1].Value
        @ s_Green[1].Value
        @ s_Blue[1].Value
    );

    preview = GetPreviewTrailer();
    if (preview == none) {
        return;
    }

    if (myTrailerInfo.RankSkin.TrailerTexture != string(preview.Skins[0])) {
        PlayerOwner().ServerMutate("SetTrailerTexture " $ string(preview.Skins[0]));
    }
}

Function UpdateSliderValues( color newvalue[2] )
{
    local int i;

    for( i = 0; i < 2; ++ i )
    {
        s_Red[i].SetValue( newvalue[i].R );
        s_Green[i].SetValue( newvalue[i].G );
        s_Blue[i].SetValue( newvalue[i].B );
    }
    UpdateSliderColors();
}

Function UpdateTrailer()
{
    local BTClient_PreviewTrailer preview;
    local int i;

    preview = GetPreviewTrailer();
    if (preview == none) {
        return;
    }

    for( i = 0; i < 2; ++ i )
    {
        preview.mColorRange[i].R = s_Red[i].Value;
        preview.mColorRange[i].G = s_Green[i].Value;
        preview.mColorRange[i].B = s_Blue[i].Value;
    }
}

Function UpdateSliderColors()
{
    SlideColor[0].Color.R = s_Red[0].Value;
    SlideColor[1].Color.G = s_Green[0].Value;
    SlideColor[2].Color.B = s_Blue[0].Value;
    SlideColor[3].Color.R = s_Red[1].Value;
    SlideColor[4].Color.G = s_Green[1].Value;
    SlideColor[5].Color.B = s_Blue[1].Value;
}

Function bool InternalOnClick( GUIComponent Sender )
{
    local BTClient_PreviewTrailer preview;
    local int i;

    if( PlayerOwner().Level.TimeSeconds-LastSaveTime > 0.5 )
        EnableComponent( b_Save );

    if( Sender == b_Save )
    {
        LastSaveTime = PlayerOwner().Level.TimeSeconds;
        SaveData();
        DisableComponent( b_Save );
        return True;
    }
    else if( Sender == b_Reset )
    {
        preview = GetPreviewTrailer();
        if (preview == none) {
            return false;
        }
        TrailerTex.SetText( "None" );
        preview.Skins[0] = Texture'SpeedTrailTex';
        for( i = 0; i < 2; i ++ )
        {
            s_Red[i].Value = 255;
            s_Green[i].Value = 255;
            s_Blue[i].Value = 255;
        }
        UpdateSliderColors();
        UpdateTrailer();
        return True;
    }
    return False;
}

Function InternalOnChange( GUIComponent Sender )
{
    local Material M;
    local BTClient_PreviewTrailer preview;

    if( Sender == TrailerTex )
    {
        preview = GetPreviewTrailer();
        if (preview == none) {
            return;
        }

        if( TrailerTex.GetText() == "None" )
            preview.Skins[0] = Texture'SpeedTrailTex';

        M = Material( DynamicLoadObject( TrailerTex.GetText(), Class'Material', True ) );
        if( M != None )     // Only apply if valid!
            preview.Skins[0] = M;

        return;
    }
    else if( Sender.IsA('GUISlider') )
    {
        UpdateSliderColors();
        UpdateTrailer();
        return;
    }
}

Function InitializePreview()
{
    local BTClient_PreviewTrailer preview;

    if (!IsTrailerInfoUsable()) {
        myTrailerInfo = none;
        return;
    }

    preview = myTrailerInfo.CreatePreviewCopy();
    if (preview != none) {
        preview.bHidden = true;
        preview.mColorRange[0] = myTrailerInfo.RankSkin.TrailerColor[0];
        preview.mColorRange[1] = myTrailerInfo.RankSkin.TrailerColor[1];
        preview.Skins[0] = Material(DynamicLoadObject(myTrailerInfo.RankSkin.TrailerTexture, class'Material', true));
        TrailerTex.SetText(myTrailerInfo.RankSkin.TrailerTexture);

        UpdateSliderValues(preview.mColorRange);
    }
}

Function UpdateTrailerOffset()
{
    if( A >= 0 && A < 20 )
        Trailer_Offset.Y += Incr;

    if( A > 19 && A < 40 )
        Trailer_Offset.Z += Incr;

    if( A > 39 && A < 60 )
        Trailer_Offset.Y -= Incr;

    if( A > 59 && A < 80 )
        Trailer_Offset.Z -= Incr;

    A ++;

    if( A == 80 )
        A = 0;
}

Function bool InternalOnDraw( Canvas C )
{
    local vector CamPos, X, Y, Z;
    local rotator CamRot;
    local BTClient_PreviewTrailer preview;

    preview = GetPreviewTrailer();
    if (preview == none) {
        return False;
    }

    C.GetCameraLocation( CamPos, CamRot );
    GetAxes( CamRot, X, Y, Z );
    UpdateTrailerOffset();
    preview.SetLocation(CamPos + (Trailer_Offset.X * X) + (Trailer_Offset.Y * Y) + (Trailer_Offset.Z * Z));
    C.DrawActorClipped(preview, False, TrailerBounds.ActualLeft(), TrailerBounds.ActualTop(), TrailerBounds.ActualWidth(), TrailerBounds.ActualHeight(), True);
    return True;
}

DefaultProperties
{
    Incr=6
    Trailer_Offset=(X=256.0,Y=-64,Z=-40.00);
    bCanSave=True
    bAllowedAsLast=True
    WinWidth=0.600000
    WinHeight=0.600000
    WinLeft=0.100000
    WinTop=0.100000
    WindowName="BestTimes Trailer Configuration"

    Begin Object class=GUIImage name=TrailerBoundsImage
        bScaleToParent=True
        bBoundToParent=True
        WinWidth=0.900000
        WinHeight=0.400000
        WinLeft=0.050000
        WinTop=0.050000
        Image=Material'2K4Menus.Controls.buttonSquare_b'
        ImageColor=(R=255,G=255,B=255,A=128)
        ImageRenderStyle=MSTY_Alpha
        ImageStyle=ISTY_Stretched
        RenderWeight=0.52
        DropShadow=Material'2K4Menus.Controls.Shadow'
        DropShadowX=4
        DropShadowY=4
        OnDraw=InternalOnDraw
    End Object
    TrailerBounds=TrailerBoundsImage

    Begin Object class=GUISectionBackground name=render
        Caption="Trailer Preview"
        WinWidth=0.90000
        WinHeight=0.400000
        WinLeft=0.050000
        WinTop=0.050000
        HeaderBase=Material'2K4Menus.NewControls.Display99'
    End Object
    sbg_render=render

    Begin Object class=GUIEditBox name=TrailerTexBox
        bScaleToParent=True
        bBoundToParent=True
        WinWidth=0.900000
        WinHeight=0.05
        WinLeft=0.050000
        WinTop=0.5
        OnChange=InternalOnChange
    End Object
    TrailerTex=TrailerTexBox

    Begin Object class=GUIButton name=ResetButton
        Caption="Reset"
        WinTop=0.900000
        WinLeft=0.050000
        WinWidth=0.130000
        WinHeight=0.050000
        OnClick=InternalOnClick
    End Object
    b_Reset=ResetButton

    Begin Object class=GUIButton name=SaveButton
        Caption="Save"
        StyleName="BTSecondaryButton"
        WinTop=0.900000
        WinLeft=0.825000
        WinWidth=0.130000
        WinHeight=0.050000
        OnClick=InternalOnClick
    End Object
    b_Save=SaveButton

    // Text for colors...
    Begin Object class=GUILabel name=ColorTitle
        Caption="Trailer Color Two"     // Actually one w/e
        TextColor=(R=255,G=255,B=255,A=255)
        WinTop=0.585000
        WinLeft=0.600000
    End Object
    l_TrailerColor(0)=ColorTitle

    Begin Object class=BTGUI_ColorSlider name=Red
        Value=0
        WinTop=0.645000
        WinLeft=0.600000
        MinValue=0
        MaxValue=255
        WinWidth=0.350000
        bIntSlider=True
        bShowCaption=True
        OnChange=InternalOnChange
    End Object
    s_Red(0)=Red

    Begin Object class=BTGUI_ColorSlider name=Green
        Value=0
        WinTop=0.705000
        WinLeft=0.600000
        MinValue=0
        MaxValue=255
        WinWidth=0.350000
        bIntSlider=True
        bShowCaption=True
        OnChange=InternalOnChange
    End Object
    s_Green(0)=Green

    Begin Object class=BTGUI_ColorSlider name=Blue
        Value=0
        WinTop=0.765000
        WinLeft=0.600000
        MinValue=0
        MaxValue=255
        WinWidth=0.350000
        bIntSlider=True
        bShowCaption=True
        bShowValueTooltip=True
        OnChange=InternalOnChange
    End Object
    s_Blue(0)=Blue

    // Text for colors...
    Begin Object class=GUILabel name=ColorTitleX
        Caption="Trailer Color One"
        TextColor=(R=255,G=255,B=255,A=255)
        WinTop=0.585000
        WinLeft=0.050000
    End Object
    l_TrailerColor(1)=ColorTitleX

    Begin Object class=BTGUI_ColorSlider name=RedX
        Value=255
        WinTop=0.645000
        WinLeft=0.050000
        MinValue=0
        MaxValue=255
        WinWidth=0.350000
        bIntSlider=True
        bShowCaption=True
        OnChange=InternalOnChange
    End Object
    s_Red(1)=RedX

    Begin Object class=BTGUI_ColorSlider name=GreenX
        Value=255
        WinTop=0.705000
        WinLeft=0.050000
        MinValue=0
        MaxValue=255
        WinWidth=0.350000
        bIntSlider=True
        bShowCaption=True
        OnChange=InternalOnChange
    End Object
    s_Green(1)=GreenX

    Begin Object class=BTGUI_ColorSlider name=BlueX
        Value=255
        WinTop=0.765000
        WinLeft=0.050000
        MinValue=0
        MaxValue=255
        WinWidth=0.350000
        bIntSlider=True
        bShowCaption=True
        bShowValueTooltip=True
        OnChange=InternalOnChange
    End Object
    s_Blue(1)=BlueX
}
