class BTClient_STY_Spinner extends STY2Spinner;

#exec texture import name=BTSpinnerIdle file="Resources/BTSpinnerIdle.tga" mips=off LODSet=5
#exec texture import name=BTSpinnerHover file="Resources/BTSpinnerHover.tga" mips=off LODSet=5
#exec texture import name=BTSpinnerPressed file="Resources/BTSpinnerPressed.tga" mips=off LODSet=5
#exec texture import name=BTSpinnerDisabled file="Resources/BTSpinnerDisabled.tga" mips=off LODSet=5

defaultproperties
{
    KeyName="BTSpinner"
    Images(0)=Texture'BTSpinnerIdle'
    Images(1)=Texture'BTSpinnerHover'
    Images(2)=Texture'BTSpinnerIdle'
    Images(3)=Texture'BTSpinnerPressed'
    Images(4)=Texture'BTSpinnerDisabled'
}
