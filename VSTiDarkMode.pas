unit VSTiDarkMode;

interface

uses Forms, Classes, DAEffect, DAEffectX;

function ConsumePluginDarkModeEvent(Event: PVstEvent): Boolean;
procedure CapturePluginDarkModeEvents(Events: PVstEvents);
procedure InitializePluginDarkMode;
procedure DetectPluginHost(const Vendor, Product: AnsiString);
procedure InstallPluginDarkModeMenu(Editor: TForm);
function PluginDarkModePreference: Integer;
procedure SetPluginDarkModePreference(Value: Integer);
procedure WritePluginDarkModeChunk(Stream: TStream);
procedure ReadPluginDarkModeChunk(Stream: TStream);
procedure RefreshPluginDarkMode;
function FinishPluginEditorOpen(Editor: TForm): Boolean;

implementation

uses Windows, Messages, Controls, Graphics, Themes, StdCtrls, ComCtrls, CommCtrl,
  FSMPDarkMode, FSMPDarkMenus, Menus, SysUtils;

const
  DarkModeChunkTag = $444F4D44;

type
  TPluginDarkModeMenu = class(TPopupMenu)
  private
    procedure UpdateItems(Sender: TObject);
    procedure SelectMode(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
  end;

var
  Prepared, Refreshing: Boolean;

procedure DetectPluginHost(const Vendor, Product: AnsiString);
begin
  if (AnsiCompareText(string(Vendor), 'Falcosoft') = 0) and
    (Pos('bassvst - midi player', AnsiLowerCase(string(Product))) = 1) then
    MarkPluginHostFSMP;
end;

function PluginDarkModePreference: Integer;
begin
  Result := DarkModePreference;
end;

procedure SetPluginDarkModePreference(Value: Integer);
begin
  SetDarkModePreference(Value);
end;

procedure WritePluginDarkModeChunk(Stream: TStream);
var
  Tag: DWORD;
  Mode: Longint;
begin
  Tag := DarkModeChunkTag;
  Mode := PluginDarkModePreference;
  Stream.Write(Tag, SizeOf(Tag));
  Stream.Write(Mode, SizeOf(Mode));
end;

procedure ReadPluginDarkModeChunk(Stream: TStream);
var
  SavedPosition: Longint;
  Tag: DWORD;
  Mode: Longint;
begin
  SetPluginDarkModePreference(dmpAuto);
  if Stream.Size < SizeOf(Tag) + SizeOf(Mode) then Exit;
  SavedPosition := Stream.Position;
  try
    Stream.Position := Stream.Size - SizeOf(Tag) - SizeOf(Mode);
    if Stream.Read(Tag, SizeOf(Tag)) <> SizeOf(Tag) then Exit;
    if Tag <> DarkModeChunkTag then Exit;
    if Stream.Read(Mode, SizeOf(Mode)) <> SizeOf(Mode) then Exit;
    SetPluginDarkModePreference(Mode);
  finally
    Stream.Position := SavedPosition;
  end;
end;

constructor TPluginDarkModeMenu.Create(AOwner: TComponent);
const
  Captions: array[0..2] of string =
    ('DarkMode - Auto', 'DarkMode - Enabled', 'DarkMode - Disabled');
var
  I: Integer;
  Item: TMenuItem;
begin
  inherited Create(AOwner);
  for I := dmpAuto to dmpDisabled do
  begin
    Item := TMenuItem.Create(Self);
    Item.Caption := Captions[I];
    Item.Tag := I;
    Item.RadioItem := True;
    Item.GroupIndex := 1;
    Item.OnClick := SelectMode;
    Items.Add(Item);
  end;
  OnPopup := UpdateItems;
end;

procedure TPluginDarkModeMenu.UpdateItems(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to Items.Count - 1 do
  begin
    Items[I].Enabled := PluginDarkModeManualAvailable;
    Items[I].Checked := Items[I].Tag = PluginDarkModePreference;
  end;
end;

procedure TPluginDarkModeMenu.SelectMode(Sender: TObject);
begin
  if not PluginDarkModeManualAvailable then Exit;
  RestoreDarkMenuItems(Items);
  SetPluginDarkModePreference(TMenuItem(Sender).Tag);
  RefreshPluginDarkMode;
end;

procedure InstallPluginDarkModeMenu(Editor: TForm);
begin
  if Editor = nil then Exit;
  if PluginDarkModeManualAvailable and (Editor.PopupMenu = nil) then
    Editor.PopupMenu := TPluginDarkModeMenu.Create(Editor);
  InitializeDarkMenus;
end;

procedure UpdatePluginDarkModeMenus;
var
  I: Integer;
  Form: TForm;
begin
  if PluginDarkModeManualAvailable then Exit;
  for I := 0 to Screen.FormCount - 1 do
  begin
    Form := Screen.Forms[I];
    if csDestroying in Form.ComponentState then Continue;
    if Form.PopupMenu is TPluginDarkModeMenu then
      Form.PopupMenu := nil;
  end;
end;

function ConsumePluginDarkModeEvent(Event: PVstEvent): Boolean;
var
  Syx: PVstMidiSysExEvent;
  Data: PAnsiChar;
begin
  Result := False;
  if Event = nil then Exit;
  if Event^.vtype <> kVstSysExType then Exit;
  Syx := PVstMidiSysExEvent(Event);
  if (Syx^.dumpBytes <> 6) or (Syx^.sysexDump = nil) then Exit;
  Data := PAnsiChar(Syx^.sysexDump);
  if (Byte(Data[0]) <> $F0) or (Byte(Data[1]) <> $66) or
    (Byte(Data[2]) <> $7D) or (Byte(Data[5]) <> $F7) then Exit;
  Result := True;
  QueueHostDarkMode(Byte(Data[3]), Byte(Data[4]));
end;

procedure CapturePluginDarkModeEvents(Events: PVstEvents);
var
  I: Integer;
begin
  if Events = nil then Exit;
  for I := 0 to Events^.numEvents - 1 do
    ConsumePluginDarkModeEvent(Events^.events[I]);
end;

procedure RefreshControl(Control: TControl);
var
  W: TWinControl;
  I, Position: Integer;
begin
  if csDestroying in Control.ComponentState then Exit;
  if Control is TWinControl then
  begin
    W := TWinControl(Control);
    if W.HandleAllocated then
    begin
      if W is TTrackBar then
      begin
        Position := SendMessage(W.Handle, TBM_GETPOS, 0, 0);
        W.Perform(CM_RECREATEWND, 0, 0);
        if W.HandleAllocated then
          SendMessage(W.Handle, TBM_SETPOS, 1, Position);
      end;
      if W.HandleAllocated then
        ApplyDarkMode(W, W.Handle);
    end;
    for I := 0 to W.ControlCount - 1 do
      RefreshControl(W.Controls[I]);
  end;
  Control.Invalidate;
end;

procedure RefreshPluginForms;
var
  I: Integer;
  Form: TForm;
begin
  Graphics.PaletteChanged;
  ThemeServices.UpdateThemes;
  InitializeDarkMenus;
  RefreshLightRadioMenus;
  { Screen belongs to this DLL's statically linked VCL, not the host or any
    separately loaded editor DLL. Only refresh this module's own forms. }
  for I := 0 to Screen.FormCount - 1 do
  begin
    Form := Screen.Forms[I];
    if csDestroying in Form.ComponentState then Continue;
    Form.Perform(CM_SYSCOLORCHANGE, 0, 0);
    RefreshControl(Form);
    if Form.HandleAllocated then
      RedrawWindow(Form.Handle, nil, 0,
        RDW_INVALIDATE or RDW_FRAME or RDW_ALLCHILDREN);
  end;
end;

procedure RefreshPluginDarkMode;
begin
  if not Prepared or Refreshing then Exit;
  Refreshing := True;
  try
    UpdatePluginDarkModeMenus;
    if RefreshDarkMode(RefreshPluginForms) then RefreshPluginForms;
  finally
    Refreshing := False;
  end;
end;

procedure RefreshVisibleScrollBars(Control: TWinControl);
var
  I: Integer;
begin
  if csDestroying in Control.ComponentState then Exit;
  if not Control.HandleAllocated then Exit;
  if not IsWindowVisible(Control.Handle) then Exit;
  if Control is StdCtrls.TScrollBar then RefreshDarkScrollBar(Control.Handle);
  for I := 0 to Control.ControlCount - 1 do
    if Control.Controls[I] is TWinControl then
      RefreshVisibleScrollBars(TWinControl(Control.Controls[I]));
end;

function FinishPluginEditorOpen(Editor: TForm): Boolean;
begin
  Result := False;
  if Editor = nil then Exit;
  if not Editor.HandleAllocated then Exit;
  if not IsWindowVisible(Editor.Handle) then Exit;
  if DarkModeActive then
  begin
    if GetCapture <> 0 then Exit;
    RefreshVisibleScrollBars(Editor);
  end;
  Result := True;
end;

procedure InitializePluginDarkMode;
begin
  if not Prepared then
  begin
    InitializeDarkMode;
    if DarkModeActive then RefreshPluginForms
    else if DarkModeAvailable then InitializeDarkMenus;
    Prepared := True;
  end
  else
    RefreshPluginDarkMode;
end;

end.
