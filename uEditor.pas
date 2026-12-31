unit uEditor;

interface

uses
  Windows, Forms, unitMidiGlobals, DAudioEffectX, Messages, ExtCtrls, Classes,
  Graphics, StdCtrls, Controls, uPlugin, DVstTemplate, DAEffectX, DVstUtils,
  Dyn_opl3emu, Shellapi, Buttons,
  Math, Menus, ComCtrls, themes, UxTheme, MyTrackBar, MMSystem;

type

  TScrollBar = class(StdCtrls.TScrollBar)
    procedure WMLButtonDblClk(var Message: TWMLButtonDblClk); message WM_LBUTTONDBLCLK;
  end;

  TPluginEditorWindow = class(TForm)
    Label2: TLabel;
    Label5: TLabel;
    par0: TScrollBar;
    lbltrans: TLabel;
    cbOutputPortA: TComboBox;
    cbOutputPortB: TComboBox;
    cbOutputPortC: TComboBox;
    cbOutputPortD: TComboBox;
    Button1: TButton;
    Label1: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label6: TLabel;
    cbApiA: TComboBox;
    cbApiB: TComboBox;
    cbApiC: TComboBox;
    cbApiD: TComboBox;
    Label7: TLabel;
    cbChsA: TComboBox;
    cbChsB: TComboBox;
    cbChsC: TComboBox;
    cbChsD: TComboBox;
    Label8: TLabel;
    UpDown1: TUpDown;
    Edit1: TEdit;
    Label9: TLabel;
    Edit2: TEdit;
    UpDown2: TUpDown;
    Edit3: TEdit;
    UpDown3: TUpDown;
    Edit4: TEdit;
    UpDown4: TUpDown;
    MyTrackBar1: TMyTrackBar;
    Label10: TLabel;
    MyTrackBar2: TMyTrackBar;
    MyTrackBar3: TMyTrackBar;
    MyTrackBar4: TMyTrackBar;
    Shape1: TShape;
    Shape2: TShape;
    Shape3: TShape;
    Shape4: TShape;
    PopupMenu1: TPopupMenu;
    RemoveSynth1: TMenuItem;
    cbActualChs: TComboBox;
    Label11: TLabel;
    Label12: TLabel;
    cbResetType: TComboBox;
    procedure Label5Click(Sender: TObject);
    procedure Label6Click(Sender: TObject);
    procedure par0Change(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure tbVolumeEnter(Sender: TObject);
    procedure cbOutputPortAChange(Sender: TObject);
    procedure Button1Click(Sender: TObject);
    procedure cbApiAChange(Sender: TObject);
    procedure MyTrackBar1Change(Sender: TObject);
    procedure Edit1Change(Sender: TObject);
    procedure cbChsAChange(Sender: TObject);
    procedure RemoveSynth1Click(Sender: TObject);
    procedure cbActualChsChange(Sender: TObject);
    procedure cbActualChsDropDown(Sender: TObject);
  private
    FEffect: APlugin;
    //IsBankNotify: boolean;
    procedure OnEditorOpen(var Msg: TMessage); message WM_EDITOROPEN;
    procedure WMUPDATECONTROLS(var message: tmessage); message WM_UPDATECONTROLS;
    procedure WMMIDIMSG(var message: tmessage); message WM_MIDIMSG;

  public
    property Effect: APlugin read FEffect write FEffect;
    procedure UpdateControls;
  end;

implementation

uses
  sysutils, ChanMaskEdit;

{$R *.DFM}

procedure TPluginEditorWindow.UpdateControls;
begin
  if Assigned(Effect) then
  begin

  end;
end;

procedure TPluginEditorWindow.WMUPDATECONTROLS(var message: tmessage);
begin
  if assigned(effect) then
  begin
    effect.justAdjust := true;
    //UpdateControls;
    OnEditorOpen(message);
    effect.justAdjust := false;
  end;
end;

procedure TPluginEditorWindow.OnEditorOpen(var Msg: TMessage);
var
  count: integer;
  i: integer;
  outcaps: tagMIDIOUTCAPS;
begin
  color := clBtnFace;
  Effect := APlugin(Msg.WParam);
  Effect.EditorHandle := Handle;
  Effect.EditorNeedsUpdate := true;

  UpDown1.height := 23;
  UpDown2.height := 23;
  UpDown3.height := 23;
  UpDown4.height := 23;

  UpDown1.Width := 18;
  UpDown2.Width := 18;
  UpDown3.Width := 18;
  UpDown4.Width := 18;

  UpDown1.Top := 34;
  UpDown2.Top := 90;
  UpDown3.Top := 146;
  UpDown4.Top := 202;

  count := midiOutGetNumDevs;

  if (count > 0) and (cbOutputPortA.Items.Count <> count) then
  begin
    cbOutputPortA.Items.Clear;
    cbOutputPortB.Items.Clear;
    cbOutputPortC.Items.Clear;
    cbOutputPortD.Items.Clear;

    for i := 0 to Count - 1 do
    begin
      MidiOutGetDevCaps(i, @outcaps, sizeof(outcaps));
      cbOutputPortA.Items.Add(outcaps.szPname);
      cbOutputPortB.Items.Add(outcaps.szPname);
      cbOutputPortC.Items.Add(outcaps.szPname);
      cbOutputPortD.Items.Add(outcaps.szPname);
    end;
  end;

    if Effect.PortA.Handle <> 0 then cbOutputPortA.ItemIndex := Effect.PortA.GetPortNum;
    cbApiA.ItemIndex := integer(Effect.PortA.UseRealtime);
    MyTrackBar1.Position := round((Effect.PortA.Volume) * 100);
    if Effect.PortA.ChanMask = $5555 then  cbChsA.ItemIndex := 5
    else if Effect.PortA.ChanMask = $AAAA then cbChsA.ItemIndex := 4
    else if Effect.PortA.ChanMask = $FFFF then cbChsA.ItemIndex := Effect.PortA.MidiPort - 1
    else cbChsA.ItemIndex := 6;  

    if Effect.PortB.Handle <> 0 then cbOutputPortB.ItemIndex := Effect.PortB.GetPortNum;
    cbApiB.ItemIndex := integer(Effect.PortB.UseRealtime);
    MyTrackBar2.Position := round((Effect.PortB.Volume) * 100);
    if Effect.PortB.ChanMask = $5555 then  cbChsB.ItemIndex := 5
    else if Effect.PortB.ChanMask = $AAAA then cbChsB.ItemIndex := 4
    else if Effect.PortB.ChanMask = $FFFF then cbChsB.ItemIndex := Effect.PortB.MidiPort - 1
    else cbChsB.ItemIndex := 6;

    if Effect.PortC.Handle <> 0 then cbOutputPortC.ItemIndex := Effect.PortC.GetPortNum;
    cbApiC.ItemIndex := integer(Effect.PortC.UseRealtime);
    MyTrackBar3.Position := round((Effect.PortC.Volume) * 100);
    if Effect.PortC.ChanMask = $5555 then  cbChsC.ItemIndex := 5
    else if Effect.PortC.ChanMask = $AAAA then cbChsC.ItemIndex := 4
    else if Effect.PortC.ChanMask = $FFFF then cbChsC.ItemIndex := Effect.PortC.MidiPort - 1
    else cbChsC.ItemIndex := 6;

    if Effect.PortD.Handle <> 0 then cbOutputPortD.ItemIndex := Effect.PortD.GetPortNum;
    cbApiD.ItemIndex := integer(Effect.PortD.UseRealtime);
    MyTrackBar4.Position := round((Effect.PortD.Volume) * 100);
    if Effect.PortD.ChanMask = $5555 then  cbChsD.ItemIndex := 5
    else if Effect.PortD.ChanMask = $AAAA then cbChsD.ItemIndex := 4
    else if Effect.PortD.ChanMask = $FFFF then cbChsD.ItemIndex := Effect.PortD.MidiPort - 1
    else cbChsD.ItemIndex := 6;

    try
        Effect.justAdjust := true;
        UpDown1.Position := Effect.PortA.Delay;
        UpDown2.Position := Effect.PortB.Delay;
        UpDown3.Position := Effect.PortC.Delay;
        UpDown4.Position := Effect.PortD.Delay;
    finally
        Effect.justAdjust := false;
    end;

  if Win32Platform = VER_PLATFORM_WIN32_NT then
  begin
    UpDown1.Enabled := cbApiA.ItemIndex = 0;
    Edit1.Enabled := cbApiA.ItemIndex = 0;
    UpDown2.Enabled := cbApiB.ItemIndex = 0;
    Edit2.Enabled := cbApiB.ItemIndex = 0;
    UpDown3.Enabled := cbApiC.ItemIndex = 0;
    Edit3.Enabled := cbApiC.ItemIndex = 0;
    UpDown4.Enabled := cbApiD.ItemIndex = 0;
    Edit4.Enabled := cbApiD.ItemIndex = 0;
  end
  else
  begin
    cbApiA.Enabled := false;
    cbApiB.Enabled := false;
    cbApiC.Enabled := false;
    cbApiD.Enabled := false;
    UpDown1.Enabled := false;
    Edit1.Enabled := false;
    UpDown2.Enabled := false;
    Edit2.Enabled := false;
    UpDown3.Enabled := false;
    Edit3.Enabled := false;
    UpDown4.Enabled := false;
    Edit4.Enabled := false;
  end;
end;

procedure TPluginEditorWindow.Label5Click(Sender: TObject);
begin
  shellexecute(handle, 'open', 'http://falcosoft.hu/', nil, nil, sw_shownormal);
end;

procedure TPluginEditorWindow.Label6Click(Sender: TObject);
begin
  shellexecute(handle, 'open', 'http://www.vogons.org/', nil, nil, sw_shownormal);
end;

procedure TPluginEditorWindow.par0Change(Sender: TObject);
begin
  if assigned(effect) then
  begin
    //Effect.setParameter((Sender as TScrollbar).Tag, (Sender as TScrollbar).Position / 24);
    //Effect.setParameterAutomated((Sender as TScrollbar).Tag, (Sender as TScrollbar).Position / 24);
    if not effect.justAdjust then
      Effect.setParameterEx(0, par0.Position - 12);
  end;
  lbltrans.Caption := 'Transpose: ' + inttostr(par0.Position - 12);
end;

procedure TPluginEditorWindow.FormCreate(Sender: TObject);
begin
  color := clBtnFace;
  cbResetType.ItemIndex := 0;
  if Win32Platform = VER_PLATFORM_WIN32_NT then
  begin
    cbApiA.ItemIndex := 0;
    cbApiB.ItemIndex := 0;
    cbApiC.ItemIndex := 0;
    cbApiD.ItemIndex := 0;
    cbChsA.ItemIndex := 0;
    cbChsB.ItemIndex := 0;
    cbChsC.ItemIndex := 0;
    cbChsD.ItemIndex := 0;
  end
  else
  begin
    cbApiA.Items[0] := 'Not Supported';
    cbApiB.Items[0] := 'Not Supported';
    cbApiC.Items[0] := 'Not Supported';
    cbApiD.Items[0] := 'Not Supported';

    UpDown1.Enabled := false;
    Edit1.Enabled := false;
    UpDown2.Enabled := false;
    Edit2.Enabled := false;
    UpDown3.Enabled := false;
    Edit3.Enabled := false;
    UpDown4.Enabled := false;
    Edit4.Enabled := false; 

    cbApiA.ItemIndex := 1;
    cbApiB.ItemIndex := 1;
    cbApiC.ItemIndex := 1;
    cbApiD.ItemIndex := 1;
    cbChsA.ItemIndex := 0;
    cbChsB.ItemIndex := 0;
    cbChsC.ItemIndex := 0;
    cbChsD.ItemIndex := 0;
  end;
end;

procedure TPluginEditorWindow.WMMIDIMSG(var message: tmessage);
//var
//  ActivePorts: set of Byte;
begin
 { ActivePorts := [];
  if (message.WParam and $000000FF) <> 0 then ActivePorts := ActivePorts + [1];
  if (message.WParam and $0000FF00) <> 0 then ActivePorts := ActivePorts + [2];
  if (message.WParam and $00FF0000) <> 0 then ActivePorts := ActivePorts + [3];
  if (message.WParam and $FF000000) <> 0 then ActivePorts := ActivePorts + [4];

  if (Effect.PortA.MidiPort in ActivePorts) and (Effect.PortA.Handle <> 0) then
    Shape1.Brush.Color := clLime
  else
    Shape1.Brush.Color := 0;
  if (Effect.PortB.MidiPort in ActivePorts) and (Effect.PortB.Handle <> 0) then
    Shape2.Brush.Color := clLime
  else
    Shape2.Brush.Color := 0;
  if (Effect.PortC.MidiPort in ActivePorts) and (Effect.PortC.Handle <> 0) then
    Shape3.Brush.Color := clLime
  else
    Shape3.Brush.Color := 0;
  if (Effect.PortD.MidiPort in ActivePorts) and (Effect.PortD.Handle <> 0) then
    Shape4.Brush.Color := clLime
  else
    Shape4.Brush.Color := 0; }
end;

procedure TPluginEditorWindow.tbVolumeEnter(Sender: TObject);
begin
  TMyTrackBar(Sender).Perform($128, 65537, 0);
end;

{ TScrollBar }

procedure TScrollBar.WMLButtonDblClk(var Message: TWMLButtonDblClk);
begin
  position := max div 2;
end;

procedure TPluginEditorWindow.cbOutputPortAChange(Sender: TObject);
var
  res: DWORD;
  errorstr: array[0..255] of Char;
begin
  if assigned(effect) then
  begin
    EnterCriticalSection(Effect.RenderCritSect);
    try
      case TComboBox(Sender).Tag of
        1:
          begin
            Effect.PortA.Close;
            res := Effect.PortA.Init(TComboBox(Sender).itemindex, 500, 100000, Boolean(cbApiA.ItemIndex));
            if res <> MMSYSERR_NOERROR then
            begin
              TComboBox(Sender).itemindex := -1;
              midiOutGetErrorText(res, errorstr, 255);
              raise Exception.Create('MidiOut Error: ' + errorstr);
            end;
            Effect.PortA.Reset;
          end;
        2:
          begin
            Effect.PortB.Close;
            res := Effect.PortB.Init(TComboBox(Sender).itemindex, 500, 100000, Boolean(cbApiB.ItemIndex));
            if res <> MMSYSERR_NOERROR then
            begin
              TComboBox(Sender).itemindex := -1;
              midiOutGetErrorText(res, errorstr, 255);
              raise Exception.Create('MidiOut Error: ' + errorstr);
            end;
            Effect.PortB.Reset;
          end;
        3:
          begin

            Effect.PortC.Close;
            res := Effect.PortC.Init(TComboBox(Sender).itemindex, 500, 100000, Boolean(cbApiC.ItemIndex));
            if res <> MMSYSERR_NOERROR then
            begin
              TComboBox(Sender).itemindex := -1;
              midiOutGetErrorText(res, errorstr, 255);
              raise Exception.Create('MidiOut Error: ' + errorstr);
            end;
            Effect.PortC.Reset;
          end;
        4:
          begin
            Effect.PortD.Close;
            res := Effect.PortD.Init(TComboBox(Sender).itemindex, 500, 100000, Boolean(cbApiD.ItemIndex));
            if res <> MMSYSERR_NOERROR then
            begin
              TComboBox(Sender).itemindex := -1;
              midiOutGetErrorText(res, errorstr, 255);
              raise Exception.Create('MidiOut Error: ' + errorstr);
            end;
            Effect.PortD.Reset;
          end;
      end;
    finally
      LeaveCriticalSection(Effect.RenderCritSect);
    end;
  end;
end;

procedure TPluginEditorWindow.Button1Click(Sender: TObject);
begin
  if not assigned(Effect) then Exit;
  Effect.MidiReset(cbResetType.ItemIndex);
end;

procedure TPluginEditorWindow.cbApiAChange(Sender: TObject);
begin
  if not assigned(Effect) then Exit;
  case TComboBox(Sender).Tag of
    1:
      begin
        if Effect.PortA.Handle <> 0 then cbOutputPortAChange(cbOutputPortA);
        if Win32Platform = VER_PLATFORM_WIN32_NT then
        begin
          UpDown1.Enabled := cbApiA.ItemIndex = 0;
          Edit1.Enabled := cbApiA.ItemIndex = 0;
        end
        else
        begin
          UpDown1.Enabled := false;
          Edit1.Enabled := false;
        end;
      end;
    2:
      begin
        if Effect.PortB.Handle <> 0 then cbOutputPortAChange(cbOutputPortB);
        if Win32Platform = VER_PLATFORM_WIN32_NT then
        begin
          UpDown2.Enabled := cbApiB.ItemIndex = 0;
          Edit2.Enabled := cbApiB.ItemIndex = 0;
        end
        else
        begin
          UpDown2.Enabled := false;
          Edit2.Enabled := false;
        end;
      end;
    3:
      begin
        if Effect.PortC.Handle <> 0 then cbOutputPortAChange(cbOutputPortC);
        if Win32Platform = VER_PLATFORM_WIN32_NT then
        begin
          UpDown3.Enabled := cbApiC.ItemIndex = 0;
          Edit3.Enabled := cbApiC.ItemIndex = 0;
        end
        else
        begin
          UpDown3.Enabled := false;
          Edit3.Enabled := false;
        end;
      end;
    4:
      begin
        if Effect.PortD.Handle <> 0 then cbOutputPortAChange(cbOutputPortD);
        if Win32Platform = VER_PLATFORM_WIN32_NT then
        begin
          UpDown4.Enabled := cbApiD.ItemIndex = 0;
          Edit4.Enabled := cbApiD.ItemIndex = 0;
        end
        else
        begin
          UpDown4.Enabled := false;
          Edit4.Enabled := false;
        end;
      end;
  end;

end;

procedure TPluginEditorWindow.MyTrackBar1Change(Sender: TObject);
begin
  if not assigned(Effect) or Effect.justAdjust then Exit;
  case TMyTrackBar(Sender).Tag of
    1: Effect.PortA.Volume := (MyTrackBar1.Position / 100);
    2: Effect.PortB.Volume := (MyTrackBar2.Position / 100);
    3: Effect.PortC.Volume := (MyTrackBar3.Position / 100);
    4: Effect.PortD.Volume := (MyTrackBar4.Position / 100);
  end;
end;

procedure TPluginEditorWindow.Edit1Change(Sender: TObject);
begin
  if not assigned(Effect) or Effect.justAdjust then Exit;
  EnterCriticalSection(Effect.RenderCritSect);
  try
    case TEdit(Sender).Tag of
      1:
        begin
          Effect.PortA.Delay := UpDown1.Position;
          Effect.PortA.Reset;
        end;
      2:
        begin
          Effect.PortB.Delay := UpDown2.Position;
          Effect.PortB.Reset;
        end;
      3:
        begin
          Effect.PortC.Delay := UpDown3.Position;
          Effect.PortC.Reset;
        end;
      4:
        begin
          Effect.PortD.Delay := UpDown4.Position;
          Effect.PortD.Reset;
        end;
    end;
  finally
    LeaveCriticalSection(Effect.RenderCritSect);
  end;
end;

procedure TPluginEditorWindow.cbChsAChange(Sender: TObject);
begin
  EnterCriticalSection(Effect.RenderCritSect);
  Try
  case TComboBox(Sender).Tag of
    1:
      begin
        Effect.PortA.MidiPort := TComboBox(Sender).itemindex + 1;

        if Effect.PortA.MidiPort = 5 then
        begin
         Effect.PortA.MidiPort := 1;
         Effect.PortA.ChanMask := $AAAA;
        end
        else if Effect.PortA.MidiPort = 6 then
        begin
         Effect.PortA.MidiPort := 1;
         Effect.PortA.ChanMask := $5555;
        end
        else if Effect.PortA.MidiPort = 7 then
        begin
         Effect.PortA.MidiPort := 1;
         ChMaskForm := TChMaskForm.Create(self);
         try
          ChMaskForm.ChMask := Effect.PortA.CustomChanMask;
          ChMaskForm.Caption := 'Port A ' + ChMaskForm.Caption;
          ChMaskForm.Left := Mouse.CursorPos.x;
          ChMaskForm.Top := Mouse.CursorPos.y - 220;
          LeaveCriticalSection(Effect.RenderCritSect);
          ChMaskForm.ShowModal;
          EnterCriticalSection(Effect.RenderCritSect);
          if ChMaskForm.ModalResult = mrOk then Effect.PortA.CustomChanMask := ChMaskForm.ChMask;
          Effect.PortA.ChanMask := Effect.PortA.CustomChanMask;
         finally
          ChMaskForm.Free;
         end;
        end
        else
          Effect.PortA.ChanMask := $FFFF;


        Effect.PortA.Notes.Reset;
      end;
    2:
      begin
        Effect.PortB.MidiPort := TComboBox(Sender).itemindex + 1;

        if Effect.PortB.MidiPort = 5 then
        begin
         Effect.PortB.MidiPort := 1;
         Effect.PortB.ChanMask := $AAAA;
        end
        else if Effect.PortB.MidiPort = 6 then
        begin
         Effect.PortB.MidiPort := 1;
         Effect.PortB.ChanMask := $5555;
        end
        else if Effect.PortB.MidiPort = 7 then
        begin
         Effect.PortB.MidiPort := 1;
         ChMaskForm := TChMaskForm.Create(self);
         try
          ChMaskForm.ChMask := Effect.PortB.CustomChanMask;
          ChMaskForm.Caption := 'Port B ' + ChMaskForm.Caption;
          ChMaskForm.Left := Mouse.CursorPos.x;
          ChMaskForm.Top := Mouse.CursorPos.y - 220;
          LeaveCriticalSection(Effect.RenderCritSect);
          ChMaskForm.ShowModal;
          EnterCriticalSection(Effect.RenderCritSect);
          if ChMaskForm.ModalResult = mrOk then Effect.PortB.CustomChanMask := ChMaskForm.ChMask;
          Effect.PortB.ChanMask := Effect.PortB.CustomChanMask;
         finally
          ChMaskForm.Free;
         end;
        end
        else
          Effect.PortB.ChanMask := $FFFF;

        Effect.PortB.Notes.Reset;
      end;
    3:
      begin
        Effect.PortC.MidiPort := TComboBox(Sender).itemindex + 1;

        if Effect.PortC.MidiPort = 5 then
        begin
         Effect.PortC.MidiPort := 1;
         Effect.PortC.ChanMask := $AAAA;
        end
        else if Effect.PortC.MidiPort = 6 then
        begin
         Effect.PortC.MidiPort := 1;
         Effect.PortC.ChanMask := $5555;
        end
        else if Effect.PortC.MidiPort = 7 then
        begin
         Effect.PortC.MidiPort := 1;
         ChMaskForm := TChMaskForm.Create(self);
         try
          ChMaskForm.ChMask := Effect.PortC.CustomChanMask;
          ChMaskForm.Caption := 'Port C ' + ChMaskForm.Caption;
          ChMaskForm.Left := Mouse.CursorPos.x;
          ChMaskForm.Top := Mouse.CursorPos.y - 220;
          LeaveCriticalSection(Effect.RenderCritSect);
          ChMaskForm.ShowModal;
          EnterCriticalSection(Effect.RenderCritSect);
          if ChMaskForm.ModalResult = mrOk then Effect.PortC.CustomChanMask := ChMaskForm.ChMask;
          Effect.PortC.ChanMask := Effect.PortC.CustomChanMask;
         finally
          ChMaskForm.Free;
         end;
        end
        else
          Effect.PortC.ChanMask := $FFFF;

        Effect.PortC.Notes.Reset;
      end;
    4:
      begin
        Effect.PortD.MidiPort := TComboBox(Sender).itemindex + 1;

        if Effect.PortD.MidiPort = 5 then
        begin
         Effect.PortD.MidiPort := 1;
         Effect.PortD.ChanMask := $AAAA;
        end
        else if Effect.PortD.MidiPort = 6 then
        begin
         Effect.PortD.MidiPort := 1;
         Effect.PortD.ChanMask := $5555;
        end
        else if Effect.PortD.MidiPort = 7 then
        begin
         Effect.PortD.MidiPort := 1;
         ChMaskForm := TChMaskForm.Create(self);
         try
          ChMaskForm.ChMask := Effect.PortD.CustomChanMask;
          ChMaskForm.Caption := 'Port D ' + ChMaskForm.Caption;
          ChMaskForm.Left := Mouse.CursorPos.x;
          ChMaskForm.Top := Mouse.CursorPos.y - 220;
          LeaveCriticalSection(Effect.RenderCritSect);
          ChMaskForm.ShowModal;
          EnterCriticalSection(Effect.RenderCritSect);
          if ChMaskForm.ModalResult = mrOk then Effect.PortD.CustomChanMask := ChMaskForm.ChMask;
          Effect.PortD.ChanMask := Effect.PortD.CustomChanMask;
         finally
          ChMaskForm.Free;
         end;
        end
        else
          Effect.PortD.ChanMask := $FFFF;

        Effect.PortD.Notes.Reset;
      end;
  end;
  Effect.AllNotesOff;
  finally
    LeaveCriticalSection(Effect.RenderCritSect);
  end;
end;

procedure TPluginEditorWindow.RemoveSynth1Click(Sender: TObject);
begin
  EnterCriticalSection(Effect.RenderCritSect);
  try
    case PopupMenu1.PopupComponent.Tag of
      1:
        begin
          Effect.PortA.Close;
          cbOutputPortA.ItemIndex := -1;
          shape1.Brush.Color := 0;
        end;
      2:
        begin
          Effect.PortB.Close;
          cbOutputPortB.ItemIndex := -1;
          shape2.Brush.Color := 0;
        end;
      3:
        begin
          Effect.PortC.Close;
          cbOutputPortC.ItemIndex := -1;
          shape3.Brush.Color := 0;
        end;
      4:
        begin
          Effect.PortD.Close;
          cbOutputPortD.ItemIndex := -1;
          shape4.Brush.Color := 0;
        end;
    end;
  finally
    LeaveCriticalSection(Effect.RenderCritSect);
  end;
end;

procedure TPluginEditorWindow.cbActualChsChange(Sender: TObject);
begin
  EnterCriticalSection(Effect.RenderCritSect);
  Try
    Effect.AllNotesOff;
    Effect.PortA.Notes.Reset;
    Effect.PortB.Notes.Reset;
    Effect.PortC.Notes.Reset;
    Effect.PortD.Notes.Reset;
    Effect.SynthPort := cbActualChs.ItemIndex + 1;
    Effect.InChEdit := false;
  finally
    LeaveCriticalSection(Effect.RenderCritSect);
  end;
end;

procedure TPluginEditorWindow.cbActualChsDropDown(Sender: TObject);
begin
  Effect.InChEdit := True;
end;

end.

