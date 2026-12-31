//{$J-,H+,T-,P+,X+,B-,V-,O+,A+,W-,U-,R-,I-,Q-,D-,L-,Y-,C-}

library WinMM_MultiPortVsti;
// This is the main project, you normally should not change
// anything here! Press Ctrl-F12 to access the main files!


{$R *.res}
//{$R xpmanifest.res}
//{$R vstxml.res}

uses
  FastMM4,
  uPlugin in 'uPlugin.pas',
  uEditor in 'uEditor.pas' {PluginEditorWindow},
  DAEffect,
  ChanMaskEdit in 'ChanMaskEdit.pas' {ChMaskForm};

{$E dll}

var Effect : APlugin;
    Oome   : Boolean;

function Main(audioMaster: TAudioMasterCallbackFunc): PAEffect; cdecl; export;
begin
  IsMultiThread := True;
 // get vst version
 if audioMaster(nil, audioMasterVersion, 0, 0, nil, 0) = 0 then
 begin
  Result := nil;
  Exit;
 end;
 Effect := APlugin.Create(audioMaster);
 if not Assigned(Effect) then
 begin
  Result := nil;
  Exit;
 end;
 if oome then
 begin
  Effect.Free;
  Result := nil;
  Exit;
 end;
 Result := Effect.Effect;
end;

exports
Main name 'main',
Main name 'VSTPluginMain';

begin
end.
