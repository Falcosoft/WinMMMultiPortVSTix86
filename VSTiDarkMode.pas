unit VSTiDarkMode;

interface

uses Forms;

procedure InitializePluginDarkMode;
procedure RefreshPluginDarkMode;
function FinishPluginEditorOpen(Editor: TForm): Boolean;

implementation

uses Windows, Messages, Controls, Graphics, Themes, StdCtrls, ComCtrls, CommCtrl,
  FSMPDarkMode, FSMPDarkMenus, Classes;

var
  Prepared, Refreshing: Boolean;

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
    if RefreshDarkMode then RefreshPluginForms;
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
