unit FSMPDarkMenus;

{ Delphi 5 adapter for the local Windows-theme menu renderer.
  Only this VCL's menus are registered. No process theme policy is changed. }

interface

uses Windows, Menus;

procedure RestoreDarkMenuItems(ParentItem: TMenuItem);
procedure RefreshLightRadioMenus;
procedure TraceDarkMenuState(const Phase: string; Dark, EMIDI, Control: TMenuItem);
procedure RegisterDarkEditMenu(Wnd: HWND);
function CallDarkEditContextMenu(Proc: Pointer; Wnd: HWND;
  WParam: WPARAM; LParam: LPARAM): LRESULT;
procedure InitializeDarkMenus(MainMenuOwner: HWND = 0);
procedure ShutdownDarkMenus;

implementation

uses Messages, Classes, SysUtils, Graphics, Controls, Forms,
  ImgList, Themes, UxTheme, FSMPDarkMode;

const
  MenuSubclassID = $46534D4D;
  MenuBackgroundPart = 9;
  MenuBorderPart = 10;
  MenuCheckPart = 11;
  MenuCheckBackgroundPart = 12;
  MenuGutterPart = 13;
  MenuItemPart = 14;
  MenuSeparatorPart = 15;
  MenuArrowPart = 16;
  SizingMargins = 3601;
  ContentMargins = 3602;
  ItemTypeMask = $0100;
  ItemStateMask = $0001;
  ItemIDMask = $0002;
  ItemSubMenuMask = $0004;
  ItemDataMask = $0020;
  ItemStringMask = $0040;
  NativeBitmap = $0004;
  NativeOwnerDraw = $0100;
  NativeSeparator = $0800;
  NativeRadioCheck = $0200;
  NativeDisabled = $0003;
  NativeChecked = $0008;
  NativeDefault = $1000;
  NativeMenuBreaks = $0060;
  UninitMenuPopup = $0125;

type
  TNativeMenuInfo = record
    Size, Mask, Style, MaxHeight: DWORD;
    Background: HBRUSH;
    HelpID, Data: DWORD;
  end;
  TNativeItemInfo = record
    Size, Mask, ItemType, State, ID: UINT;
    SubMenu: HMENU;
    CheckedBitmap, UncheckedBitmap: HBITMAP;
    Data: DWORD;
    Text: PChar;
    TextLength: UINT;
    Bitmap: HBITMAP;
  end;
  TSetSubclass = function(Wnd: HWND; Proc: Pointer; ID, Data: DWORD): BOOL; stdcall;
  TRemoveSubclass = function(Wnd: HWND; Proc: Pointer; ID: DWORD): BOOL; stdcall;
  TDefSubclass = function(Wnd: HWND; Msg: UINT; WParam: WPARAM;
    LParam: LPARAM): LRESULT; stdcall;
  TGetMenuInfo = function(Menu: HMENU; var Info: TNativeMenuInfo): BOOL; stdcall;
  TSetMenuInfo = function(Menu: HMENU; const Info: TNativeMenuInfo): BOOL; stdcall;
  TGetItemInfo = function(Menu: HMENU; Item: UINT; ByPosition: BOOL;
    var Info: TNativeItemInfo): BOOL; stdcall;
  TSetItemInfo = function(Menu: HMENU; Item: UINT; ByPosition: BOOL;
    const Info: TNativeItemInfo): BOOL; stdcall;
  TNativeGUIInfo = record
    Size, Flags: DWORD;
    Active, Focus, Capture, MenuOwner, MoveSize, Caret: HWND;
    CaretRect: TRect;
  end;
  TReadGUIInfo = function(Thread: DWORD; var Info: TNativeGUIInfo): BOOL; stdcall;
  PNativeReturnMessage = ^TNativeReturnMessage;
  TNativeReturnMessage = record
    Result: LRESULT;
    Param: LPARAM;
    WParam: WPARAM;
    Msg: UINT;
    Wnd: HWND;
  end;
  TNativePopup = class
    Wnd: HWND;
    Menu: HMENU;
  end;
  PNativeEditContext = ^TNativeEditContext;
  TNativeEditContext = record
    Edit: HWND;
    Root: HMENU;
    Hook: HHOOK;
    Popups: TList;

    DiscoveryBusy, OwnerVerified: Boolean;
  end;
  TMenuAccess = class(TMenu);
  TMenuItemAccess = class(TMenuItem);
  TLocalMenu = class;
  TLocalItem = class
    Parent: TLocalMenu;
    OriginalType, OriginalData, ID, Position: DWORD;
    SubMenu: HMENU;
    OriginalText, Caption, Shortcut: string;
    Component: TMenuItem;
    ColumnWidth: Integer;
  end;
  TLocalMenu = class
    Handle: HMENU;
    Original: TNativeMenuInfo;
    Brush: HBRUSH;
    Items: TList;
    Root: TMenu;
    Measured, Legacy: Boolean;
    LegacyFont: TFont;
    MeasureFont: HFONT;
    MeasureDPI: Integer;
    constructor Create;
    destructor Destroy; override;
  end;
  TMenuMetrics = record
    Check, Gutter, Arrow, Separator: TSize;
    CheckMargins, GutterMargins, ItemMargins, BorderMargins: TMargins;
  end;

var
  LocalMenus, OwnerWindows, RestoredRadioMenus: TList;
  ShuttingDown: Boolean;
  SetSubclass: TSetSubclass;
  RemoveSubclass: TRemoveSubclass;
  DefSubclass: TDefSubclass;
  ReadMenuInfo: TGetMenuInfo;
  WriteMenuInfo: TSetMenuInfo;
  ReadItemInfo: TGetItemInfo;
  WriteItemInfo: TSetItemInfo;
  ReadGUIInfo: TReadGUIInfo;
  MenuTraceStarted: Boolean;
  MenuTraceFile: THandle;
  MenuTraceIDs: array[0..2] of UINT;
  MenuTraceHandles: array[0..2] of HMENU;
  MenuTraceNames: array[0..2] of string;

threadvar
  NativeEditContext: PNativeEditContext;

constructor TLocalMenu.Create;
begin
  inherited Create;
  Items := TList.Create;
end;

destructor TLocalMenu.Destroy;
var I: Integer;
begin
  for I := 0 to Items.Count - 1 do TObject(Items[I]).Free;
  Items.Free;
  LegacyFont.Free;
  if Brush <> 0 then DeleteObject(Brush);
  inherited Destroy;
end;

function FindLocalMenu(Handle: HMENU): TLocalMenu;
var I: Integer;
begin
  Result := nil;
  for I := 0 to LocalMenus.Count - 1 do
    if TLocalMenu(LocalMenus[I]).Handle = Handle then
    begin
      Result := TLocalMenu(LocalMenus[I]);
      Exit;
    end;
end;

function FindLocalItem(Data: DWORD): TLocalItem;
var I, J: Integer; Menu: TLocalMenu;
begin
  Result := nil;
  for I := 0 to LocalMenus.Count - 1 do
  begin
    Menu := TLocalMenu(LocalMenus[I]);
    for J := 0 to Menu.Items.Count - 1 do
      if DWORD(Menu.Items[J]) = Data then
      begin
        Result := TLocalItem(Menu.Items[J]);
        Exit;
      end;
  end;
end;

{ Temporary diagnostic for the dark-to-light menu corruption.
  Never create or rebuild a menu just to inspect it. }
procedure MenuTraceLine(const S: string);
var Line: string; Written: DWORD;
begin
  if MenuTraceFile = INVALID_HANDLE_VALUE then Exit;
  Line := IntToStr(Integer(GetTickCount)) + ' ' + S + #13#10;
  WriteFile(MenuTraceFile, PChar(Line)^, Length(Line), Written, nil);
end;

function MenuTraceTarget(Handle: HMENU): Integer;
var I, J: Integer; ItemID: UINT;
begin
  Result := -1;
  if (MenuTraceFile = INVALID_HANDLE_VALUE) or (Handle = 0) then Exit;
  for I := 0 to GetMenuItemCount(Handle) - 1 do
  begin
    ItemID := GetMenuItemID(Handle, I);
    for J := Low(MenuTraceIDs) to High(MenuTraceIDs) do
      if (MenuTraceIDs[J] <> 0) and (MenuTraceIDs[J] = ItemID) then
      begin
        MenuTraceHandles[J] := Handle;
        Result := J;
        Exit;
      end;
  end;
end;

procedure TraceNativeMenu(const Phase: string; Handle: HMENU);
var Target, I, N: Integer; Info: TNativeItemInfo; MenuInfo: TNativeMenuInfo;
  S: string; Text, OldText: array[0..1023] of Char;
  Item: TLocalItem;
begin
  Target := MenuTraceTarget(Handle);
  if Target < 0 then Exit;
  MenuTraceLine(Phase + ' ' + MenuTraceNames[Target] +
    ' handle=' + IntToHex(Integer(Handle), 8) +
    ' count=' + IntToStr(GetMenuItemCount(Handle)) +
    ' active=' + IntToStr(Ord(DarkModeNativeActive)) +
    ' pref=' + IntToStr(DarkModePreference) +
    ' tracked=' + IntToStr(Ord(FindLocalMenu(Handle) <> nil)));
  if Assigned(ReadMenuInfo) then
  begin
    FillChar(MenuInfo, SizeOf(MenuInfo), 0);
    MenuInfo.Size := SizeOf(MenuInfo);
    MenuInfo.Mask := $0002 or $0010;
    if ReadMenuInfo(Handle, MenuInfo) then
      MenuTraceLine('  style=' + IntToHex(Integer(MenuInfo.Style), 8) +
        ' brush=' + IntToHex(Integer(MenuInfo.Background), 8));
  end;
  if not Assigned(ReadItemInfo) then Exit;
  for I := 0 to GetMenuItemCount(Handle) - 1 do
  begin
    FillChar(Info, SizeOf(Info), 0);
    Info.Size := SizeOf(Info);
    Info.Mask := ItemTypeMask or ItemStateMask or ItemIDMask or
      ItemDataMask or ItemStringMask;
    FillChar(Text, SizeOf(Text), 0);
    Info.Text := Text;
    Info.TextLength := SizeOf(Text) - 1;
    if not ReadItemInfo(Handle, I, True, Info) then
    begin
      MenuTraceLine('  pos=' + IntToStr(I) + ' GetMenuItemInfo FAILED');
      Continue;
    end;
    FillChar(OldText, SizeOf(OldText), 0);
    N := GetMenuString(Handle, I, OldText, SizeOf(OldText), MF_BYPOSITION);
    S := '  pos=' + IntToStr(I) + ' id=' + IntToStr(Integer(Info.ID)) +
      ' type=' + IntToHex(Integer(Info.ItemType), 8) +
      ' state=' + IntToHex(Integer(Info.State), 8) +
      ' data=' + IntToHex(Integer(Info.Data), 8) +
      ' string[' + IntToStr(Integer(Info.TextLength)) + ']="' +
      string(PChar(@Text[0])) + '" GetMenuString[' + IntToStr(N) +
      ']="' + string(PChar(@OldText[0])) + '"';
    Item := FindLocalItem(Info.Data);
    if Item <> nil then
      S := S + ' savedType=' + IntToHex(Integer(Item.OriginalType), 8) +
        ' savedData=' + IntToHex(Integer(Item.OriginalData), 8) +
        ' savedText="' + Item.OriginalText + '" caption="' + Item.Caption + '"';
    MenuTraceLine(S);
  end;
end;

procedure TraceDarkMenuState(const Phase: string; Dark, EMIDI, Control: TMenuItem);
var I, J: Integer; Targets: array[0..2] of TMenuItem; It: TMenuItem;
  TempPath: array[0..MAX_PATH] of Char; L: DWORD; FileName: string;
begin
  Targets[0] := Dark;
  Targets[1] := EMIDI;
  Targets[2] := Control;
  if not MenuTraceStarted then
  begin
    MenuTraceStarted := True;
    L := GetTempPath(SizeOf(TempPath), TempPath);
    if (L = 0) or (L >= SizeOf(TempPath)) then
      FileName := ExtractFilePath(ParamStr(0))
    else FileName := string(PChar(@TempPath[0]));
    FileName := FileName + 'FSMP-MenuTrace.log';
    MenuTraceFile := CreateFile(PChar(FileName), GENERIC_WRITE, FILE_SHARE_READ,
      nil, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    MenuTraceLine('FSMP x86 menu diagnostic 2');
    for I := Low(Targets) to High(Targets) do
      if (Targets[I] <> nil) and (Targets[I].Count <> 0) then
      begin
        MenuTraceIDs[I] := Targets[I][0].Command;
        MenuTraceNames[I] := Targets[I].Name;
      end;
  end;
  if MenuTraceFile = INVALID_HANDLE_VALUE then Exit;
  MenuTraceLine(Phase + ' active=' + IntToStr(Ord(DarkModeNativeActive)) +
    ' pref=' + IntToStr(DarkModePreference));
  for I := Low(Targets) to High(Targets) do
    if Targets[I] <> nil then
    begin
      for J := 0 to Targets[I].Count - 1 do
      begin
        It := Targets[I][J];
        MenuTraceLine('  VCL ' + It.Name + ' id=' + IntToStr(It.Command) +
          ' checked=' + IntToStr(Ord(It.Checked)) +
          ' enabled=' + IntToStr(Ord(It.Enabled)) +
          ' radio=' + IntToStr(Ord(It.RadioItem)) +
          ' default=' + IntToStr(Ord(It.Default)) +
          ' caption="' + It.Caption + '"');
      end;
      if MenuTraceHandles[I] <> 0 then
        TraceNativeMenu(Phase, MenuTraceHandles[I]);
    end;
end;

function ContainsMenu(Item: TMenuItem; Handle: HMENU): Boolean;
var I: Integer;
begin
  Result := False;
  if Item.Count = 0 then Exit;
  if Item.Handle = Handle then
  begin
    Result := True;
    Exit;
  end;
  for I := 0 to Item.Count - 1 do
    if ContainsMenu(Item[I], Handle) then
    begin
      Result := True;
      Exit;
    end;
end;

function FindVCLMenu(Handle: HMENU): TMenu;
var I: Integer; Menu: TMenu;
begin
  Result := nil;
  for I := 0 to PopupList.Count - 1 do
  begin
    Menu := TPopupMenu(PopupList[I]);
    if ContainsMenu(Menu.Items, Handle) then
    begin
      Result := Menu;
      Exit;
    end;
  end;
  for I := 0 to Screen.FormCount - 1 do
  begin
    Menu := Screen.Forms[I].Menu;
    if (Menu <> nil) and ContainsMenu(Menu.Items, Handle) then
    begin
      Result := Menu;
      Exit;
    end;
  end;
end;

{ The Win32 item info of an entirely radio-item popup can be perfectly
  restored yet the native light menu paints blank rows. Remember only the
  affected shape of VCL popup, and let the VCL repopulate it once when
  returning to native light drawing. Do not retain TMenuItem pointers. }
procedure RememberRestoredRadioMenu(Menu: TLocalMenu);
var I: Integer; Item: TLocalItem;
begin
  if ShuttingDown or (Menu.Root = nil) or not IsMenu(Menu.Handle) then Exit;
  if (Menu.Items.Count = 0) or
    (Menu.Items.Count <> GetMenuItemCount(Menu.Handle)) then Exit;
  for I := 0 to Menu.Items.Count - 1 do
  begin
    Item := TLocalItem(Menu.Items[I]);
    if (Item.Component = nil) or (Item.SubMenu <> 0) or
      ((Item.OriginalType and NativeRadioCheck) = 0) or
      ((Item.OriginalType and
        (NativeOwnerDraw or NativeBitmap or NativeSeparator)) <> 0) then Exit;
  end;
  { Discard handles for dynamic menus that the VCL already destroyed. }
  for I := RestoredRadioMenus.Count - 1 downto 0 do
    if not IsMenu(HMENU(RestoredRadioMenus[I])) then RestoredRadioMenus.Delete(I);
  if RestoredRadioMenus.IndexOf(Pointer(Menu.Handle)) < 0 then
    RestoredRadioMenus.Add(Pointer(Menu.Handle));
end;

procedure RefreshLightRadioMenu(Handle: HMENU);
var Index, I: Integer; Root: TMenu; ParentItem: TMenuItem;
begin
  if ShuttingDown or DarkModeNativeActive or LegacyMenuAvailable then Exit;
  Index := RestoredRadioMenus.IndexOf(Pointer(Handle));
  if Index < 0 then Exit;
  if FindLocalMenu(Handle) <> nil then Exit; { still temporarily owner-drawn }
  RestoredRadioMenus.Delete(Index);
  if not IsMenu(Handle) then Exit;
  Root := FindVCLMenu(Handle);
  if Root = nil then Exit;
  if Root.Items.Handle = Handle then ParentItem := Root.Items
  else ParentItem := Root.FindItem(Handle, fkHandle);
  if (ParentItem = nil) or (ParentItem.Count = 0) then Exit;
  { Check the current VCL objects, since a dynamic popup may have changed
    or a native HMENU value may have been reused in the meantime. }
  for I := 0 to ParentItem.Count - 1 do
    if ParentItem[I].Visible and
      (not ParentItem[I].RadioItem or (ParentItem[I].Count <> 0) or
        Assigned(ParentItem[I].OnDrawItem) or
        Assigned(ParentItem[I].OnMeasureItem)) then Exit;
  TraceNativeMenu('before VCL radio menu rebuild', Handle);
  { A child MenuChanged(True) asks its parent to rebuild the actual menu
    entries without changing any Caption, Checked, Visible or Tag value.
    The existing VCL components and command IDs remain intact. }
  TMenuItemAccess(ParentItem[0]).MenuChanged(True);
  TraceNativeMenu('after VCL radio menu rebuild', Handle);
end;

procedure RefreshLightRadioMenus;
var I: Integer; Handle: HMENU;
begin
  if ShuttingDown or DarkModeNativeActive or LegacyMenuAvailable then Exit;
  { The user can also change the preference from inside an active menu.
    In that case defer rebuilding until the next WM_INITMENUPOPUP. }
  if LocalMenus.Count <> 0 then Exit;
  for I := RestoredRadioMenus.Count - 1 downto 0 do
  begin
    Handle := HMENU(RestoredRadioMenus[I]);
    RefreshLightRadioMenu(Handle);
  end;
end;

function RestoreMenu(Menu: TLocalMenu): Boolean;
var I: Integer; Info: TNativeItemInfo; Item: TLocalItem;
begin
  Result := True;
  TraceNativeMenu('Restore enter', Menu.Handle);
  if IsMenu(Menu.Handle) then
  begin
    for I := 0 to GetMenuItemCount(Menu.Handle) - 1 do
    begin
      FillChar(Info, SizeOf(Info), 0);
      Info.Size := SizeOf(Info);
      Info.Mask := ItemDataMask;
      if not ReadItemInfo(Menu.Handle, I, True, Info) then
      begin
        Result := False;
        Continue;
      end;
      Item := FindLocalItem(Info.Data);
      if (Item <> nil) and (Item.Parent = Menu) then
      begin
        Info.Mask := ItemTypeMask or ItemDataMask;
        Info.ItemType := Item.OriginalType;
        Info.Data := Item.OriginalData;
        { Restore the original native text as well as the type and item data.
          Older VCL menu-state updates may rely on the native string, not
          the TMenuItem.Caption cached by our owner-draw renderer. Keep
          the original accelerator and tab-separated shortcut intact.
          Do not change the type-data of existing owner-draw/bitmap items. }
        if (Item.OriginalType and
          (NativeOwnerDraw or NativeBitmap or NativeSeparator)) = 0 then
        begin
          Info.Mask := Info.Mask or ItemStringMask;
          Info.Text := PChar(Item.OriginalText);
          Info.TextLength := Length(Item.OriginalText);
        end;
        if not WriteItemInfo(Menu.Handle, I, True, Info) then Result := False;
      end;
    end;
    if not WriteMenuInfo(Menu.Handle, Menu.Original) then Result := False;
  end;
  TraceNativeMenu('Restore result=' + IntToStr(Ord(Result)), Menu.Handle);
  if Result then
  begin
    RememberRestoredRadioMenu(Menu);
    LocalMenus.Remove(Menu);
    Menu.Free;
  end;
end;

procedure RestoreDarkMenuItems(ParentItem: TMenuItem);
var Menu: TLocalMenu;
begin
  if ShuttingDown or (ParentItem = nil) then Exit;
  if LocalMenus.Count = 0 then Exit;
  Menu := FindLocalMenu(ParentItem.Handle);
  if Menu <> nil then RestoreMenu(Menu);
end;

function BackgroundColor: COLORREF;
var Sample: TBitmap;
begin
  Result := DarkModeSysColor(COLOR_MENU);
  Sample := TBitmap.Create;
  try
    Sample.Width := 8;
    Sample.Height := 8;
    if DrawThemeBackground(ThemeServices.Theme[teMenu], Sample.Canvas.Handle,
      MenuBackgroundPart, 0, Rect(0, 0, 8, 8), nil) = S_OK then
    begin
      if GetPixel(Sample.Canvas.Handle, 4, 4) <> CLR_INVALID then
        Result := GetPixel(Sample.Canvas.Handle, 4, 4);
    end;
  finally
    Sample.Free;
  end;
end;

procedure AssignLegacyMenuFont(Font: TFont);
var LF: TLogFont; Style: TFontStyles;
begin
  if QueryLegacyMenuFont(LF) then
  begin
    Font.Name := string(PChar(@LF.lfFaceName[0]));
    Font.Height := LF.lfHeight;
    Font.Charset := TFontCharset(LF.lfCharSet);
    Style := [];
    if LF.lfWeight >= FW_BOLD then Include(Style, fsBold);
    if LF.lfItalic <> 0 then Include(Style, fsItalic);
    if LF.lfUnderline <> 0 then Include(Style, fsUnderline);
    if LF.lfStrikeOut <> 0 then Include(Style, fsStrikeOut);
    Font.Style := Style;
    case LF.lfPitchAndFamily and $F of
      VARIABLE_PITCH: Font.Pitch := fpVariable;
      FIXED_PITCH: Font.Pitch := fpFixed;
    else Font.Pitch := fpDefault;
    end;
  end
  else if (Application <> nil) and (Application.MainForm <> nil) then
    Font.Assign(Application.MainForm.Font)
  else
  begin
    Font.Name := 'Tahoma';
    Font.Size := 8;
    Font.Style := [];
    Font.Charset := DEFAULT_CHARSET;
    Font.Pitch := fpDefault;
  end;
end;

procedure PrepareMenu(Handle: HMENU; NativeEdit: Boolean = False);
var
  Menu: TLocalMenu;
  Root: TMenu;
  Item: TLocalItem;
  Info: TNativeItemInfo;
  MenuInfo: TNativeMenuInfo;
  I, Tab: Integer;
  Text: array[0..4095] of Char;
begin
  if not DarkModeNativeActive then
  begin
    { Legacy context-menu replacements are ordinary FSMP VCL popups.
      Do not convert an undiscovered native EDIT menu on this backend. }
    if NativeEdit or not LegacyMenuAvailable then Exit;
  end
  else
  begin
    if not ThemeServices.ThemesEnabled then Exit;
    if ThemeServices.Theme[teMenu] = 0 then Exit;
  end;
  Root := FindVCLMenu(Handle);
  if (Root = nil) and not NativeEdit then Exit;
  Menu := FindLocalMenu(Handle);
  if (Menu <> nil) and not RestoreMenu(Menu) then Exit;
  Menu := TLocalMenu.Create;
  Menu.Handle := Handle;
  Menu.Root := Root;
  Menu.Legacy := not DarkModeNativeActive;
  if Menu.Legacy then
  begin
    Menu.LegacyFont := TFont.Create;
    AssignLegacyMenuFont(Menu.LegacyFont);
  end;
  Menu.Original.Size := SizeOf(Menu.Original);
  Menu.Original.Mask := $0002 or $0010; { MIM_STYLE / MIM_BACKGROUND }
  if not ReadMenuInfo(Handle, Menu.Original) then
  begin
    Menu.Free;
    Exit;
  end;
  if Menu.Legacy then Menu.Brush := CreateSolidBrush(DarkModeSysColor(COLOR_MENU))
  else Menu.Brush := CreateSolidBrush(BackgroundColor);
  MenuInfo := Menu.Original;
  MenuInfo.Background := Menu.Brush;
  MenuInfo.Style := MenuInfo.Style or $80000000; { MNS_NOCHECK }
  if (Menu.Brush = 0) or not WriteMenuInfo(Handle, MenuInfo) then
  begin
    Menu.Free;
    Exit;
  end;
  LocalMenus.Add(Menu);
  for I := 0 to GetMenuItemCount(Handle) - 1 do
  begin
    FillChar(Info, SizeOf(Info), 0);
    Info.Size := SizeOf(Info);
    Info.Mask := ItemTypeMask or ItemStateMask or ItemIDMask or
      ItemSubMenuMask or ItemDataMask or ItemStringMask;
    Text[0] := #0;
    Text[High(Text)] := #0;
    Info.Text := Text;
    Info.TextLength := SizeOf(Text) - 1;
    if not ReadItemInfo(Handle, I, True, Info) then Continue;
    { Do not convert an unusually long native string if it might have been
      truncated by the fixed buffer; it could not be restored losslessly. }
    if ((Info.ItemType and (NativeOwnerDraw or NativeBitmap or NativeSeparator)) = 0) and
      (Info.TextLength >= SizeOf(Text) - 1) then Continue;
    Item := TLocalItem.Create;
    Item.Parent := Menu;
    if Root <> nil then
    begin
      if Info.SubMenu <> 0 then Item.Component := Root.FindItem(Info.SubMenu, fkHandle)
      else Item.Component := Root.FindItem(Info.ID, fkCommand);
    end;
    if (Item.Component <> nil) and (Assigned(Item.Component.OnDrawItem) or
      Assigned(Item.Component.OnMeasureItem)) then
    begin
      Item.Free;
      Continue;
    end;
    if ((Info.ItemType and NativeOwnerDraw) <> 0) and (Item.Component = nil) then
    begin
      Item.Free;
      Continue;
    end;
    Item.OriginalType := Info.ItemType;
    Item.OriginalData := Info.Data;
    Item.ID := Info.ID;
    Item.Position := I;
    Item.SubMenu := Info.SubMenu;
    Item.OriginalText := Text;
    Item.Caption := Item.OriginalText;
    if Item.Component <> nil then
    begin
      Item.Caption := Item.Component.Caption;
      if (Item.Component.ShortCut <> 0) and (Item.Component.Count = 0) then
        Item.Shortcut := ShortCutToText(Item.Component.ShortCut);
    end;
    Tab := Pos(#9, Item.Caption);
    if Tab <> 0 then
    begin
      Item.Shortcut := Copy(Item.Caption, Tab + 1, Length(Item.Caption));
      SetLength(Item.Caption, Tab - 1);
    end;
    Info.Mask := ItemTypeMask or ItemDataMask;
    Info.ItemType := Info.ItemType or NativeOwnerDraw;
    Info.Data := DWORD(Item);
    if WriteItemInfo(Handle, I, True, Info) then Menu.Items.Add(Item)
    else Item.Free;
  end;
end;

procedure SelectFont(Canvas: TCanvas; Item: TLocalItem; State: UINT);
begin
  if Item.Parent.Legacy then Canvas.Font.Assign(Item.Parent.LegacyFont)
  else Canvas.Font.Assign(Screen.MenuFont);
  if (State and NativeDefault) <> 0 then
    Canvas.Font.Style := Canvas.Font.Style + [fsBold];
end;

function CurrentState(Item: TLocalItem): UINT;
var Info: TNativeItemInfo; I: Integer;
begin
  Result := 0;
  FillChar(Info, SizeOf(Info), 0);
  Info.Size := SizeOf(Info);
  Info.Mask := ItemStateMask or ItemDataMask;
  if ReadItemInfo(Item.Parent.Handle, Item.Position, True, Info) and
    (Info.Data = DWORD(Item)) then
  begin
    Result := Info.State;
    Exit;
  end;
  for I := 0 to GetMenuItemCount(Item.Parent.Handle) - 1 do
  begin
    FillChar(Info, SizeOf(Info), 0);
    Info.Size := SizeOf(Info);
    Info.Mask := ItemStateMask or ItemDataMask;
    if ReadItemInfo(Item.Parent.Handle, I, True, Info) and (Info.Data = DWORD(Item)) then
    begin
      Result := Info.State;
      Exit;
    end;
  end;
end;

function TextWidth(Canvas: TCanvas; const Text: string; Legacy: Boolean): Integer;
var W: WideString; R: TRect;
begin
  W := WideString(Text);
  R := Rect(0, 0, 0, 0);
  if not Legacy then
    if GetThemeTextExtent(ThemeServices.Theme[teMenu], Canvas.Handle, MenuItemPart, 1,
      PWideChar(W), Length(W), DT_SINGLELINE or DT_EXPANDTABS or DT_CALCRECT,
      nil, R) = S_OK then
    begin
      Result := R.Right - R.Left;
      Exit;
    end;
  if Legacy then SelectObject(Canvas.Handle, Canvas.Font.Handle);
  Windows.DrawText(Canvas.Handle, PChar(Text), Length(Text), R,
    DT_SINGLELINE or DT_EXPANDTABS or DT_CALCRECT);
  Result := R.Right - R.Left;
end;

procedure MeasureColumns(Menu: TLocalMenu; Canvas: TCanvas);
var First, Last, I, CaptionWidth, ShortcutWidth, W, DPI: Integer; Item: TLocalItem;
begin
  if Menu.Legacy then Canvas.Font.Assign(Menu.LegacyFont)
  else Canvas.Font.Assign(Screen.MenuFont);
  DPI := GetDeviceCaps(Canvas.Handle, LOGPIXELSY);
  if Menu.Measured and (Menu.MeasureFont = Canvas.Font.Handle) and
    (Menu.MeasureDPI = DPI) then Exit;
  Menu.MeasureFont := Canvas.Font.Handle;
  Menu.MeasureDPI := DPI;
  First := 0;
  while First < Menu.Items.Count do
  begin
    Last := First;
    while (Last + 1 < Menu.Items.Count) and
      ((TLocalItem(Menu.Items[Last + 1]).OriginalType and NativeMenuBreaks) = 0) do Inc(Last);
    CaptionWidth := 0;
    ShortcutWidth := 0;
    for I := First to Last do
    begin
      Item := TLocalItem(Menu.Items[I]);
      if (Item.OriginalType and NativeSeparator) <> 0 then Continue;
      SelectFont(Canvas, Item, CurrentState(Item));
      W := TextWidth(Canvas, Item.Caption, Menu.Legacy);
      if W > CaptionWidth then CaptionWidth := W;
      W := TextWidth(Canvas, Item.Shortcut, Menu.Legacy);
      if W > ShortcutWidth then ShortcutWidth := W;
    end;
    W := CaptionWidth;
    if ShortcutWidth <> 0 then Inc(W, GetSystemMetrics(SM_CXMENUCHECK) + ShortcutWidth);
    for I := First to Last do TLocalItem(Menu.Items[I]).ColumnWidth := W;
    First := Last + 1;
  end;
  Menu.Measured := True;
end;

procedure GetMetrics(DC: HDC; var M: TMenuMetrics);
var Theme: HTHEME;
begin
  FillChar(M, SizeOf(M), 0);
  Theme := ThemeServices.Theme[teMenu];
  GetThemePartSize(Theme, DC, MenuCheckPart, 1, nil, TS_TRUE, M.Check);
  GetThemePartSize(Theme, DC, MenuGutterPart, 0, nil, TS_TRUE, M.Gutter);
  GetThemePartSize(Theme, DC, MenuArrowPart, 1, nil, TS_TRUE, M.Arrow);
  GetThemePartSize(Theme, DC, MenuSeparatorPart, 0, nil, TS_TRUE, M.Separator);
  GetThemeMargins(Theme, DC, MenuCheckPart, 1, ContentMargins, nil, M.CheckMargins);
  GetThemeMargins(Theme, DC, MenuGutterPart, 0, SizingMargins, nil, M.GutterMargins);
  GetThemeMargins(Theme, DC, MenuItemPart, 1, SizingMargins, nil, M.ItemMargins);
  if GetThemeMargins(Theme, DC, MenuBorderPart, 0, SizingMargins, nil,
    M.BorderMargins) <> S_OK then
  begin
    M.BorderMargins.cyTopHeight := GetSystemMetrics(SM_CYBORDER);
    M.BorderMargins.cyBottomHeight := M.BorderMargins.cyTopHeight;
  end;
end;

function ItemImages(Item: TLocalItem): TCustomImageList;
begin
  Result := nil;
  if Item.Parent.Root <> nil then
    Result := TMenuAccess(Item.Parent.Root).Images;
  if (Result <> nil) and ((Item.Component = nil) or
    (Item.Component.ImageIndex < 0) or (Item.Component.ImageIndex >= Result.Count)) then
    Result := nil;
end;

procedure GetLocalLegacyMetrics(Item: TLocalItem; Canvas: TCanvas;
  var Metrics: TLegacyMenuMetrics);
var Images: TCustomImageList; W, H: Integer;
begin
  W := 0;
  H := 0;
  { Reserve the same image-list column for checked and unchecked rows. }
  Images := nil;
  if Item.Parent.Root <> nil then Images := TMenuAccess(Item.Parent.Root).Images;
  if Images <> nil then
  begin
    W := Images.Width;
    H := Images.Height;
  end;
  if (Item.Component <> nil) and not Item.Component.Bitmap.Empty then
  begin
    if W < Item.Component.Bitmap.Width then W := Item.Component.Bitmap.Width;
    if H < Item.Component.Bitmap.Height then H := Item.Component.Bitmap.Height;
  end;
  GetLegacyMenuMetrics(Canvas.Handle, W, H, Canvas.TextHeight('Wg'), Metrics);
end;

procedure MeasureItem(Item: TLocalItem; var Measure: TMeasureItemStruct);
var Canvas: TCanvas; DC: HDC; M: TMenuMetrics; W, H, Minimum: Integer;
  LM: TLegacyMenuMetrics;
  Images: TCustomImageList;
begin
  DC := GetDC(0);
  if DC = 0 then Exit;
  Canvas := TCanvas.Create;
  try
    Canvas.Handle := DC;
    MeasureColumns(Item.Parent, Canvas);
    SelectFont(Canvas, Item, CurrentState(Item));
    if Item.Parent.Legacy then
    begin
      GetLocalLegacyMetrics(Item, Canvas, LM);
      Measure.itemWidth := LM.GutterWidth + LM.ArrowWidth + 4 * LM.Padding +
        Item.ColumnWidth;
      if (Item.OriginalType and NativeSeparator) <> 0 then
        Measure.itemHeight := LM.SeparatorHeight
      else Measure.itemHeight := LM.RowHeight;
      Exit;
    end;
    GetMetrics(DC, M);
    Images := ItemImages(Item);
    if Images <> nil then
    begin
      if Images.Width > M.Check.cx then M.Check.cx := Images.Width;
      if Images.Height > M.Check.cy then M.Check.cy := Images.Height;
    end;
    W := M.Check.cx + M.CheckMargins.cxLeftWidth + M.CheckMargins.cxRightWidth +
      M.Gutter.cx + M.GutterMargins.cxLeftWidth + M.GutterMargins.cxRightWidth +
      M.ItemMargins.cxLeftWidth + M.ItemMargins.cxRightWidth + M.Arrow.cx +
      Item.ColumnWidth + GetSystemMetrics(SM_CXMENUSIZE);
    if (Item.OriginalType and NativeSeparator) <> 0 then
    begin
      H := M.Separator.cy + M.BorderMargins.cyTopHeight + M.BorderMargins.cyBottomHeight;
      Inc(W, M.Separator.cx);
    end
    else
    begin
      H := M.Check.cy + M.CheckMargins.cyTopHeight + M.CheckMargins.cyBottomHeight;
      if H < Canvas.TextHeight('Wg') then H := Canvas.TextHeight('Wg');
      Minimum := GetSystemMetrics(SM_CYMENU) + 2 * GetSystemMetrics(SM_CYBORDER);
      if H < Minimum then H := Minimum;
    end;
    Measure.itemWidth := W;
    Measure.itemHeight := H;
  finally
    Canvas.Handle := 0;
    Canvas.Free;
    ReleaseDC(0, DC);
  end;
end;

procedure DrawLegacyItem(Item: TLocalItem; const Draw: TDrawItemStruct);
var Canvas: TCanvas; M: TLegacyMenuMetrics; R, GlyphRect, TextRect, ArrowRect: TRect;
  NativeState, Flags, ShortcutFlags: UINT;
  Enabled, Selected, RTL, Checked, HasBitmap: Boolean;
  Saved, Kind: Integer;
  Images: TCustomImageList;
  Foreground, Background: COLORREF;
begin
  Saved := SaveDC(Draw.hDC);
  if Saved = 0 then Exit;
  Canvas := TCanvas.Create;
  try
    Canvas.Handle := Draw.hDC;
    NativeState := CurrentState(Item);
    Enabled := (NativeState and NativeDisabled) = 0;
    Selected := (Draw.itemState and ODS_SELECTED) <> 0;
    Checked := (NativeState and NativeChecked) <> 0;
    RTL := (Item.OriginalType and $2000) <> 0; { MFT_RIGHTORDER }
    SelectFont(Canvas, Item, NativeState);
    GetLocalLegacyMetrics(Item, Canvas, M);
    R := Draw.rcItem;
    IntersectClipRect(Draw.hDC, R.Left, R.Top, R.Right, R.Bottom);
    PaintLegacyMenuRow(Draw.hDC, R, M, Selected, Enabled,
      (Item.OriginalType and NativeSeparator) <> 0, RTL,
      GlyphRect, TextRect, ArrowRect, Foreground, Background);
    if (Item.OriginalType and NativeSeparator) <> 0 then Exit;
    Images := ItemImages(Item);
    HasBitmap := (Item.Component <> nil) and not Item.Component.Bitmap.Empty;
    if Checked then
    begin
      if (Images <> nil) or HasBitmap then
        PaintLegacyMenuIconCheck(Draw.hDC, GlyphRect, Selected)
      else
      begin
        Kind := 0;
        if (Item.OriginalType and NativeRadioCheck) <> 0 then Kind := 1;
        PaintLegacyMenuGlyph(Draw.hDC, GlyphRect, Kind, Foreground, Background);
      end;
    end;
    if Images <> nil then
      Images.Draw(Canvas, GlyphRect.Left + (GlyphRect.Right - GlyphRect.Left - Images.Width) div 2,
        GlyphRect.Top + (GlyphRect.Bottom - GlyphRect.Top - Images.Height) div 2,
        Item.Component.ImageIndex, Enabled)
    else if HasBitmap then
      Canvas.Draw(GlyphRect.Left + (GlyphRect.Right - GlyphRect.Left - Item.Component.Bitmap.Width) div 2,
        GlyphRect.Top + (GlyphRect.Bottom - GlyphRect.Top - Item.Component.Bitmap.Height) div 2,
        Item.Component.Bitmap);
    Canvas.Font.Color := Foreground;
    Canvas.Brush.Style := bsClear;
    { TCanvas.Handle materializes its font; the Windows-supplied menu DC
      can otherwise retain a stock font after drawing an image. }
    SelectObject(Canvas.Handle, Canvas.Font.Handle);
    SetBkMode(Draw.hDC, TRANSPARENT);
    SetTextColor(Draw.hDC, Foreground);
    Flags := DT_SINGLELINE or DT_EXPANDTABS or DT_VCENTER;
    ShortcutFlags := DT_RIGHT or DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX;
    if RTL then
    begin
      Flags := Flags or DT_RIGHT or DT_RTLREADING;
      ShortcutFlags := DT_LEFT or DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_RTLREADING;
    end;
    if (Draw.itemState and $0100) <> 0 then Flags := Flags or $00100000;
    Windows.DrawText(Draw.hDC, PChar(Item.Caption), Length(Item.Caption), TextRect, Flags);
    if (Item.Shortcut <> '') and (Item.SubMenu = 0) then
      Windows.DrawText(Draw.hDC, PChar(Item.Shortcut), Length(Item.Shortcut), TextRect, ShortcutFlags);
    if Item.SubMenu <> 0 then
    begin
      if RTL then Kind := 3 else Kind := 2;
      PaintLegacyMenuGlyph(Draw.hDC, ArrowRect, Kind, Foreground, Background);
    end;
  finally
    Canvas.Handle := 0;
    Canvas.Free;
    RestoreDC(Draw.hDC, Saved);
    if Item.SubMenu <> 0 then
      ExcludeClipRect(Draw.hDC, Draw.rcItem.Left, Draw.rcItem.Top,
        Draw.rcItem.Right, Draw.rcItem.Bottom);
  end;
end;

procedure DrawItem(Item: TLocalItem; const Draw: TDrawItemStruct);
var
  Canvas: TCanvas;
  Theme: HTHEME;
  M: TMenuMetrics;
  R, CheckRect, GlyphRect, GutterRect, TextRect, ArrowRect: TRect;
  State, CheckState, Saved: Integer;
  NativeState, Flags: UINT;
  Enabled, Selected: Boolean;
  W: WideString;
  Images: TCustomImageList;
begin
  if Item.Parent.Legacy then
  begin
    DrawLegacyItem(Item, Draw);
    Exit;
  end;
  Saved := SaveDC(Draw.hDC);
  if Saved = 0 then Exit;
  Canvas := TCanvas.Create;
  try
    Canvas.Handle := Draw.hDC;
    NativeState := CurrentState(Item);
    Enabled := (NativeState and NativeDisabled) = 0;
    Selected := (Draw.itemState and ODS_SELECTED) <> 0;
    SelectFont(Canvas, Item, NativeState);
    Theme := ThemeServices.Theme[teMenu];
    GetMetrics(Draw.hDC, M);
    R := Draw.rcItem;
    IntersectClipRect(Draw.hDC, R.Left, R.Top, R.Right, R.Bottom);
    DrawThemeBackground(Theme, Draw.hDC, MenuBackgroundPart, 0, R, nil);
    CheckRect := Rect(R.Left, R.Top, R.Left + M.Check.cx + 2 * M.CheckMargins.cxRightWidth,
      R.Top + M.Check.cy + 2 * M.CheckMargins.cyBottomHeight);
    GlyphRect := CheckRect;
    Images := ItemImages(Item);
    if Images <> nil then
    begin
      if Images.Width > M.Check.cx then Inc(GlyphRect.Right, Images.Width - M.Check.cx);
      if Images.Height > M.Check.cy then Inc(GlyphRect.Bottom, Images.Height - M.Check.cy);
      OffsetRect(CheckRect, (GlyphRect.Right - CheckRect.Right) div 2,
        (GlyphRect.Bottom - CheckRect.Bottom) div 2);
    end;
    GutterRect := GlyphRect;
    Inc(GutterRect.Right, M.Gutter.cx + M.CheckMargins.cxLeftWidth + M.GutterMargins.cxLeftWidth);
    DrawThemeBackground(Theme, Draw.hDC, MenuGutterPart, 0, GutterRect, nil);
    if Enabled then State := 1 else State := 3;
    if Selected then
    begin
      if Enabled then State := 2 else State := 4;
      DrawThemeBackground(Theme, Draw.hDC, MenuItemPart, State, R, nil);
    end;
    if (Item.OriginalType and NativeSeparator) <> 0 then
    begin
      R.Left := GutterRect.Right + 1;
      GetThemeMargins(Theme, Draw.hDC, MenuSeparatorPart, 0, SizingMargins, nil, M.ItemMargins);
      Dec(R.Bottom, M.ItemMargins.cyBottomHeight);
      DrawThemeBackground(Theme, Draw.hDC, MenuSeparatorPart, 0, R, nil);
      Exit;
    end;
    if (NativeState and NativeChecked) <> 0 then
    begin
      if Enabled then CheckState := 2 else CheckState := 1;
      DrawThemeBackground(Theme, Draw.hDC, MenuCheckBackgroundPart, CheckState, CheckRect, nil);
      if Images = nil then
      begin
        if (Item.OriginalType and NativeRadioCheck) <> 0 then CheckState := 3 else CheckState := 1;
        if not Enabled then Inc(CheckState);
        DrawThemeBackground(Theme, Draw.hDC, MenuCheckPart, CheckState, CheckRect, nil);
      end;
    end;
    if Images <> nil then
      Images.Draw(Canvas, GlyphRect.Left + ((GlyphRect.Right - GlyphRect.Left) - Images.Width) div 2,
        GlyphRect.Top + ((GlyphRect.Bottom - GlyphRect.Top) - Images.Height) div 2,
        Item.Component.ImageIndex, Enabled)
    else if (Item.Component <> nil) and not Item.Component.Bitmap.Empty then
      Canvas.Draw(GlyphRect.Left, GlyphRect.Top, Item.Component.Bitmap);
    TextRect := R;
    TextRect.Left := GutterRect.Right + M.ItemMargins.cxLeftWidth;
    Dec(TextRect.Right, M.Arrow.cx);
    Flags := DT_SINGLELINE or DT_EXPANDTABS or DT_VCENTER;
    if (Draw.itemState and $0100) <> 0 then Flags := Flags or $00100000; { ODS_NOACCEL / DT_HIDEPREFIX }
    W := WideString(Item.Caption);
    DrawThemeText(Theme, Draw.hDC, MenuItemPart, State, PWideChar(W), Length(W), Flags, 0, TextRect);
    if (Item.Shortcut <> '') and (Item.SubMenu = 0) then
    begin
      W := WideString(Item.Shortcut);
      Dec(TextRect.Right, M.ItemMargins.cxLeftWidth);
      DrawThemeText(Theme, Draw.hDC, MenuItemPart, State, PWideChar(W), Length(W),
        DT_RIGHT or DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX, 0, TextRect);
    end;
    if Item.SubMenu <> 0 then
    begin
      ArrowRect := Draw.rcItem;
      ArrowRect.Left := ArrowRect.Right - M.Arrow.cx;
      ArrowRect.Top := ArrowRect.Top + ((ArrowRect.Bottom - ArrowRect.Top) - M.Arrow.cy) div 2;
      ArrowRect.Bottom := ArrowRect.Top + M.Arrow.cy;
      if Enabled then State := 1 else State := 2;
      DrawThemeBackground(Theme, Draw.hDC, MenuArrowPart, State, ArrowRect, nil);
    end;
  finally
    Canvas.Handle := 0;
    Canvas.Free;
    RestoreDC(Draw.hDC, Saved);
    { Prevent Windows from overlaying its ordinary light submenu arrow. }
    if Item.SubMenu <> 0 then
      ExcludeClipRect(Draw.hDC, Draw.rcItem.Left, Draw.rcItem.Top,
        Draw.rcItem.Right, Draw.rcItem.Bottom);
  end;
end;

function MenuCharacter(Menu: TLocalMenu; Key: Char): LRESULT;
var
  I, J, Matches, First, Next, Highlighted: Integer;
  Info: TNativeItemInfo;
  Item: TLocalItem;
  Mnemonic: Boolean;
begin
  Result := 0;
  First := -1;
  Next := -1;
  Highlighted := -1;
  Matches := 0;
  for I := 0 to GetMenuItemCount(Menu.Handle) - 1 do
  begin
    FillChar(Info, SizeOf(Info), 0);
    Info.Size := SizeOf(Info);
    Info.Mask := ItemStateMask or ItemDataMask;
    if not ReadItemInfo(Menu.Handle, I, True, Info) then Continue;
    if (Info.State and $0080) <> 0 then Highlighted := I; { MFS_HILITE }
  end;
  for I := 0 to GetMenuItemCount(Menu.Handle) - 1 do
  begin
    FillChar(Info, SizeOf(Info), 0);
    Info.Size := SizeOf(Info);
    Info.Mask := ItemStateMask or ItemDataMask;
    if not ReadItemInfo(Menu.Handle, I, True, Info) then Continue;
    if (Info.State and NativeDisabled) <> 0 then Continue;
    Item := FindLocalItem(Info.Data);
    if Item = nil then Continue;
    Mnemonic := False;
    J := 1;
    while J < Length(Item.Caption) do
    begin
      if Item.Caption[J] = '&' then
      begin
        Inc(J);
        if Item.Caption[J] <> '&' then
          if AnsiCompareText(Copy(Item.Caption, J, 1), string(Key)) = 0 then
            Mnemonic := True;
      end;
      Inc(J);
    end;
    if Mnemonic then
    begin
      Inc(Matches);
      if First < 0 then First := I;
      if (I > Highlighted) and (Next < 0) then Next := I;
    end;
  end;
  if Matches = 1 then Result := First or (2 shl 16) { MNC_EXECUTE }
  else if Matches > 1 then
  begin
    if Next < 0 then Next := First;
    Result := Next or (3 shl 16); { MNC_SELECT }
  end;
end;

function MenuOwnerProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM; ID, Data: DWORD): LRESULT; stdcall;
var Item: TLocalItem; Menu: TLocalMenu; I, Target: Integer;
begin
  if ShuttingDown then
  begin
    Result := DefSubclass(Wnd, Msg, WParam, LParam);
    Exit;
  end;
  if Msg = WM_MENUCHAR then
  begin
    Menu := FindLocalMenu(HMENU(LParam));
    if Menu <> nil then
    begin
      Result := MenuCharacter(Menu, Char(LoWord(WParam)));
      if Result <> 0 then Exit;
    end;
  end;
  if Msg = WM_INITMENUPOPUP then
  begin
    TraceNativeMenu('WM_INITMENUPOPUP enter', HMENU(WParam));
    { Restore an already tracked popup before the VCL's OnPopup/state
      updates, even when the new dark-mode preference is Disabled. }
    Menu := FindLocalMenu(HMENU(WParam));
    if Menu <> nil then RestoreMenu(Menu);
    { Fallback for menus that were active during a mode change. }
    RefreshLightRadioMenu(HMENU(WParam));
    Result := DefSubclass(Wnd, Msg, WParam, LParam);
    TraceNativeMenu('WM_INITMENUPOPUP after VCL', HMENU(WParam));
    PrepareMenu(HMENU(WParam), Data = 1);
    TraceNativeMenu('WM_INITMENUPOPUP after Prepare', HMENU(WParam));
    Exit;
  end;
  if Msg = WM_MEASUREITEM then
    if (LParam <> 0) and (PMeasureItemStruct(LParam)^.CtlType = ODT_MENU) then
    begin
      Item := FindLocalItem(PMeasureItemStruct(LParam)^.itemData);
      if Item <> nil then
      begin
        MeasureItem(Item, PMeasureItemStruct(LParam)^);
        Result := 1;
        Exit;
      end;
    end;
  if Msg = WM_DRAWITEM then
    if (LParam <> 0) and (PDrawItemStruct(LParam)^.CtlType = ODT_MENU) then
    begin
      Item := FindLocalItem(PDrawItemStruct(LParam)^.itemData);
      Target := MenuTraceTarget(HMENU(PDrawItemStruct(LParam)^.hwndItem));
      if (Target >= 0) and
        (PDrawItemStruct(LParam)^.itemID = MenuTraceIDs[Target]) then
        MenuTraceLine('WM_DRAWITEM ' + MenuTraceNames[Target] +
          ' data=' + IntToHex(Integer(PDrawItemStruct(LParam)^.itemData), 8) +
          ' local=' + IntToStr(Ord(Item <> nil)));
      if Item <> nil then
      begin
        DrawItem(Item, PDrawItemStruct(LParam)^);
        Result := 1;
        Exit;
      end;
    end;
  if Msg = UninitMenuPopup then
  begin
    TraceNativeMenu('WM_UNINITMENUPOPUP enter', HMENU(WParam));
    Menu := FindLocalMenu(HMENU(WParam));
    if Menu <> nil then RestoreMenu(Menu);
    Result := DefSubclass(Wnd, Msg, WParam, LParam);
    TraceNativeMenu('WM_UNINITMENUPOPUP after VCL', HMENU(WParam));
    Exit;
  end;
  if Msg = WM_EXITMENULOOP then
  begin
    for I := Low(MenuTraceHandles) to High(MenuTraceHandles) do
      TraceNativeMenu('WM_EXITMENULOOP before VCL', MenuTraceHandles[I]);
    Result := DefSubclass(Wnd, Msg, WParam, LParam);
    for I := Low(MenuTraceHandles) to High(MenuTraceHandles) do
      TraceNativeMenu('WM_EXITMENULOOP after VCL', MenuTraceHandles[I]);
    Exit;
  end;
  if Msg = WM_NCDESTROY then
  begin
    RemoveProp(Wnd, 'FSMP.NativeEditMenu');
    RemoveSubclass(Wnd, @MenuOwnerProc, ID);
    OwnerWindows.Remove(Pointer(Wnd));
  end;
  Result := DefSubclass(Wnd, Msg, WParam, LParam);
end;

procedure InitializeDarkMenus(MainMenuOwner: HWND);
var Module: HMODULE; I: Integer;

  procedure AddOwner(Wnd: HWND);
  var SavedThunk: Boolean;
  begin
    if (Wnd = 0) or (OwnerWindows.IndexOf(Pointer(Wnd)) >= 0) then Exit;
    SavedThunk := False;
    if (Wnd = PopupList.Window) and (GetProp(Wnd, 'FSMP.MenuOwnerThunk') = 0) then
    begin
      { Delphi 5 DeallocateHWnd must free its own MakeObjectInstance thunk,
        never the comctl32 procedure installed by SetWindowSubclass. }
      if not SetProp(Wnd, 'FSMP.MenuOwnerThunk',
        THandle(GetWindowLong(Wnd, GWL_WNDPROC))) then Exit;
      SavedThunk := True;
    end;
    if SetSubclass(Wnd, @MenuOwnerProc, MenuSubclassID, 0) then
      OwnerWindows.Add(Pointer(Wnd))
    else if SavedThunk then RemoveProp(Wnd, 'FSMP.MenuOwnerThunk');
  end;

begin
  if ShuttingDown or not DarkModeAvailable then Exit;
  if not Assigned(SetSubclass) then
  begin
    Module := GetModuleHandle('comctl32.dll');
    SetSubclass := GetProcAddress(Module, 'SetWindowSubclass');
    if not Assigned(SetSubclass) then SetSubclass := GetProcAddress(Module, PChar(410));
    RemoveSubclass := GetProcAddress(Module, 'RemoveWindowSubclass');
    if not Assigned(RemoveSubclass) then RemoveSubclass := GetProcAddress(Module, PChar(412));
    DefSubclass := GetProcAddress(Module, 'DefSubclassProc');
    if not Assigned(DefSubclass) then DefSubclass := GetProcAddress(Module, PChar(413));
    Module := GetModuleHandle('user32.dll');
    ReadMenuInfo := GetProcAddress(Module, 'GetMenuInfo');
    WriteMenuInfo := GetProcAddress(Module, 'SetMenuInfo');
    ReadItemInfo := GetProcAddress(Module, 'GetMenuItemInfoA');
    WriteItemInfo := GetProcAddress(Module, 'SetMenuItemInfoA');
    ReadGUIInfo := GetProcAddress(Module, 'GetGUIThreadInfo');
  end;
  if not (Assigned(SetSubclass) and Assigned(RemoveSubclass) and Assigned(DefSubclass) and
    Assigned(ReadMenuInfo) and Assigned(WriteMenuInfo) and Assigned(ReadItemInfo) and
    Assigned(WriteItemInfo)) then Exit;
  AddOwner(PopupList.Window);
  { A newly created form may not be found by a previous Screen.Forms scan.
    Explicitly register its HWND before its first WM_INITMENUPOPUP. }
  AddOwner(MainMenuOwner);
  for I := 0 to Screen.FormCount - 1 do
    if (Screen.Forms[I].Menu <> nil) and Screen.Forms[I].HandleAllocated then
      AddOwner(Screen.Forms[I].Handle);
end;

procedure RegisterDarkEditMenu(Wnd: HWND);
begin
  if ShuttingDown or (Wnd = 0) then Exit;
  if DarkModeLegacyAvailable then
  begin
    SetProp(Wnd, 'FSMP.LegacyEditMenu', 1);
    Exit;
  end;
  if not DarkModeAutoAvailable then Exit;
  InitializeDarkMenus;
  if not Assigned(SetSubclass) or (OwnerWindows = nil) then Exit;
  if OwnerWindows.IndexOf(Pointer(Wnd)) >= 0 then Exit;
  { Only this VCL's edit/memo HWNDs opt in to native popup rendering. }
  if SetSubclass(Wnd, @MenuOwnerProc, MenuSubclassID, 1) then
  begin
    OwnerWindows.Add(Pointer(Wnd));
    SetProp(Wnd, 'FSMP.NativeEditMenu', 1);
  end;
end;

function NativeMenuContains(Root, Menu: HMENU; Depth: Integer): Boolean;
var I: Integer; Child: HMENU;
begin
  Result := Root = Menu;
  if Result or (Depth >= 32) then Exit;
  for I := 0 to GetMenuItemCount(Root) - 1 do
  begin
    Child := GetSubMenu(Root, I);
    if Child <> 0 then
      if NativeMenuContains(Child, Menu, Depth + 1) then
      begin
        Result := True;
        Exit;
      end;
  end;
end;

procedure PrepareNativeMenuTree(Context: PNativeEditContext; Handle: HMENU;
  Wnd: HWND; Depth: Integer);
var Popup: TNativePopup; I: Integer; Child: HMENU;
begin
  if (Depth >= 32) or (Handle = 0) or not IsMenu(Handle) then Exit;
  if FindLocalMenu(Handle) = nil then
  begin
    Popup := TNativePopup.Create;
    Popup.Wnd := Wnd;
    Popup.Menu := Handle;
    Context^.Popups.Add(Popup);
    PrepareMenu(Handle, True);
  end;
  { Native edit submenus may suppress their initialization messages as well. }
  for I := 0 to GetMenuItemCount(Handle) - 1 do
  begin
    Child := GetSubMenu(Handle, I);
    if Child <> 0 then PrepareNativeMenuTree(Context, Child, 0, Depth + 1);
  end;
end;

function DiscoverNativePopup(Wnd: HWND; Data: LPARAM): BOOL; stdcall;
var
  Context: PNativeEditContext;
  ClassName: array[0..31] of Char;
  Handle: HMENU;
begin
  Result := True;
  Context := PNativeEditContext(Data);
  if (GetClassName(Wnd, ClassName, Length(ClassName)) = 0) or
    (lstrcmp(ClassName, '#32768') <> 0) then Exit;
  Handle := HMENU(SendMessage(Wnd, $01E1, 0, 0)); { MN_GETHMENU }
  if not Context^.OwnerVerified or (Handle = 0) or not IsMenu(Handle) then Exit;
  if Context^.Root = 0 then
  begin
    Context^.Root := Handle;
    PrepareNativeMenuTree(Context, Handle, Wnd, 0);
    Result := False;
  end;
end;

function NativeEditReturnHook(Code: Integer; WParam: WPARAM;
  LParam: LPARAM): LRESULT; stdcall;
var
  Context: PNativeEditContext;
  Call: PNativeReturnMessage;
  Popup: TNativePopup;
  Menu: TLocalMenu;
  Info: TNativeGUIInfo;
  I: Integer;
begin
  try
    Context := NativeEditContext;
    if (Code >= 0) and (Context <> nil) and not ShuttingDown and (LParam <> 0) then
    begin
      Call := PNativeReturnMessage(LParam);
      if Call^.Msg = WM_DESTROY then
      begin
        for I := 0 to Context^.Popups.Count - 1 do
        begin
          Popup := TNativePopup(Context^.Popups[I]);
          if (Popup.Wnd = Call^.Wnd) and (Popup.Menu <> 0) then
          begin
            Menu := FindLocalMenu(Popup.Menu);
            if Menu = nil then Popup.Menu := 0
            else if RestoreMenu(Menu) then Popup.Menu := 0;
          end;
        end;
      end;
      if (Call^.Wnd = Context^.Edit) and not Context^.DiscoveryBusy and
        (Context^.Root = 0) and Assigned(ReadGUIInfo) then
      begin
        FillChar(Info, SizeOf(Info), 0);
        Info.Size := SizeOf(Info);
        if ReadGUIInfo(GetCurrentThreadId, Info) then
        begin
          Context^.OwnerVerified := Info.MenuOwner = Context^.Edit;
          if Context^.OwnerVerified then
          begin
            Context^.DiscoveryBusy := True;
            try
              EnumThreadWindows(GetCurrentThreadId, @DiscoverNativePopup, Integer(Context));
            finally
              Context^.DiscoveryBusy := False;
            end;
          end;
        end;
      end;
    end;
  except
    { Never unwind an application exception through a Windows hook callback. }
  end;
  Result := CallNextHookEx(0, Code, WParam, LParam);
end;

{ Replace only the stock EDIT menu reached via the original VCL context
  dispatch. The VCL popup renderer handles the appearance; the EDIT control
  itself still implements all six editing operations. No discovery hook. }
function ShowLegacyEditContextMenu(Wnd: HWND; LParam: LPARAM): Boolean;
type
  TTrackCommand = function(Menu: HMENU; Flags: UINT; X, Y, Reserved: Integer;
    Owner: HWND; Bounds: PRect): UINT; stdcall;
var
  Popup: TPopupMenu;
  TrackCommand: TTrackCommand;
  Pt: TPoint;
  R: TRect;
  First, Last: DWORD;
  Style: Longint;
  Command: UINT;
  I: Integer;
  CanChange, Selected, Password: Boolean;
  Control: TWinControl;
  ControlClass: TClass;
  Item: TMenuItem;
  Local: TLocalMenu;
  MenuHandle: HMENU;

  procedure AddItem(const Caption: string; Msg: Integer; Enabled: Boolean);
  var Entry: TMenuItem;
  begin
    Entry := TMenuItem.Create(Popup);
    Entry.Caption := Caption;
    Entry.Tag := Msg;
    Entry.Enabled := Enabled;
    Popup.Items.Add(Entry);
  end;

begin
  Result := False;
  if ShuttingDown or not LegacyMenuAvailable or
    (GetProp(Wnd, 'FSMP.LegacyEditMenu') = 0) or not IsWindowEnabled(Wnd) then Exit;
  { VCL subclasses use class names like TEdit/TMemo, not necessarily EDIT.
    Registration is by TCustomEdit.CreateWnd. Leave RichEdit alone. }
  Control := FindControl(Wnd);
  if Control = nil then Exit;
  ControlClass := Control.ClassType;
  while ControlClass <> nil do
  begin
    if ControlClass.ClassName = 'TCustomRichEdit' then Exit;
    ControlClass := ControlClass.ClassParent;
  end;
  TrackCommand := GetProcAddress(GetModuleHandle('user32.dll'), 'TrackPopupMenu');
  if not Assigned(TrackCommand) then Exit;

  { Right click must activate the target, just as the default EDIT menu
    does. Use VCL focus so ActiveControl and OnEnter/OnExit are consistent.
    Query selection/undo state only after the control receives focus. }
  if GetFocus <> Wnd then
  begin
    if not Control.CanFocus then Exit;
    Control.SetFocus;
    { Focus events may recreate/destroy the edit or reject the focus change.
      Do not execute a context command against an invalid or unfocused HWND. }
    if not IsWindow(Wnd) or (FindControl(Wnd) <> Control) or
      (GetProp(Wnd, 'FSMP.LegacyEditMenu') = 0) or (GetFocus <> Wnd) then
    begin
      Result := True;
      Exit;
    end;
  end;

  Style := GetWindowLong(Wnd, GWL_STYLE);
  CanChange := (Style and ES_READONLY) = 0;
  Password := ((Style and ES_PASSWORD) <> 0) or
    (SendMessage(Wnd, $00D2, 0, 0) <> 0); { EM_GETPASSWORDCHAR }
  First := 0;
  Last := 0;
  SendMessage(Wnd, EM_GETSEL, Integer(@First), Integer(@Last));
  Selected := First <> Last;

  Pt.X := SmallInt(LoWord(DWORD(LParam)));
  Pt.Y := SmallInt(HiWord(DWORD(LParam)));
  if (Pt.X = -1) and (Pt.Y = -1) then
  begin
    { Shift+F10 / Apps key: anchor at the caret rather than (-1,-1). }
    if (GetFocus <> Wnd) or not GetCaretPos(Pt) then
    begin
      GetClientRect(Wnd, R);
      Pt.X := R.Left + 4;
      Pt.Y := R.Top + (R.Bottom - R.Top) div 2;
    end;
    Windows.ClientToScreen(Wnd, Pt);
  end;

  MenuHandle := 0;
  Popup := TPopupMenu.Create(nil);
  try
    AddItem('&Undo', EM_UNDO, CanChange and
      (SendMessage(Wnd, EM_CANUNDO, 0, 0) <> 0));
    AddItem('-', 0, True);
    AddItem('Cu&t', WM_CUT, CanChange and Selected and not Password);
    AddItem('&Copy', WM_COPY, Selected and not Password);
    AddItem('&Paste', WM_PASTE, CanChange and
      (IsClipboardFormatAvailable(CF_TEXT) or IsClipboardFormatAvailable(13)));
    AddItem('&Delete', WM_CLEAR, CanChange and Selected);
    AddItem('-', 0, True);
    AddItem('Select &All', EM_SETSEL, GetWindowTextLength(Wnd) <> 0);
    { WM_INITMENUPOPUP/MEASUREITEM/DRAWITEM still go to the VCL popup-list window.
      TPM_RETURNCMD avoids a delayed WM_COMMAND to a freed temporary menu. }
    InitializeDarkMenus;
    if OwnerWindows.IndexOf(Pointer(PopupList.Window)) < 0 then Exit;
    MenuHandle := Popup.Handle;
    Command := TrackCommand(MenuHandle, TPM_RIGHTBUTTON or $0100,
      Pt.X, Pt.Y, 0, PopupList.Window, nil);
    Result := True;
    if (Command <> 0) and IsWindow(Wnd) and
      (GetProp(Wnd, 'FSMP.LegacyEditMenu') <> 0) then
      for I := 0 to Popup.Items.Count - 1 do
      begin
        Item := Popup.Items[I];
        if (Item.Command = Command) and Item.Enabled then
        begin
          if Item.Tag = EM_SETSEL then SendMessage(Wnd, EM_SETSEL, 0, -1)
          else if Item.Tag <> 0 then SendMessage(Wnd, UINT(Item.Tag), 0, 0);
          Break;
        end;
      end;
  finally
    if MenuHandle <> 0 then
    begin
      Local := FindLocalMenu(MenuHandle);
      if Local <> nil then RestoreMenu(Local);
    end;
    Popup.Free;
  end;
end;

function CallDarkEditContextMenu(Proc: Pointer; Wnd: HWND;
  WParam: WPARAM; LParam: LPARAM): LRESULT;
var
  Context: TNativeEditContext;
  Previous: PNativeEditContext;
  Popup: TNativePopup;
  Menu: TLocalMenu;
  I: Integer;
begin
  if ShowLegacyEditContextMenu(Wnd, LParam) then
  begin
    Result := 0;
    Exit;
  end;
  if ShuttingDown or not DarkModeNativeActive or not ThemeServices.ThemesEnabled or
    (GetProp(Wnd, 'FSMP.NativeEditMenu') = 0) then
  begin
    Result := CallWindowProc(Proc, Wnd, WM_CONTEXTMENU, WParam, LParam);
    Exit;
  end;
  FillChar(Context, SizeOf(Context), 0);
  Context.Edit := Wnd;
  Context.Popups := TList.Create;
  Previous := NativeEditContext;
  NativeEditContext := @Context;
  try
    { WH_CALLWNDPROCRET, only on the current thread and only for this native call. }
    Context.Hook := SetWindowsHookEx(12, @NativeEditReturnHook, 0, GetCurrentThreadId);
    Result := CallWindowProc(Proc, Wnd, WM_CONTEXTMENU, WParam, LParam);
  finally
    if Context.Hook <> 0 then UnhookWindowsHookEx(Context.Hook);
    NativeEditContext := Previous;
    for I := Context.Popups.Count - 1 downto 0 do
    begin
      Popup := TNativePopup(Context.Popups[I]);
      if not ShuttingDown and (Popup.Menu <> 0) then
      begin
        Menu := FindLocalMenu(Popup.Menu);
        if Menu <> nil then RestoreMenu(Menu);
      end;
      Popup.Free;
    end;
    Context.Popups.Free;
  end;
end;

procedure ShutdownDarkMenus;
var I: Integer; Menu: TLocalMenu; Wnd: HWND;
begin
  if ShuttingDown then Exit;
  ShuttingDown := True;
  { Unregister while the VCL and the popup owner still exist. A failed
    unregister must not let late destruction callbacks access freed lists. }
  while OwnerWindows.Count <> 0 do
  begin
    I := OwnerWindows.Count - 1;
    Wnd := HWND(OwnerWindows[I]);
    OwnerWindows.Delete(I);
    if IsWindow(Wnd) then RemoveSubclass(Wnd, @MenuOwnerProc, MenuSubclassID);
  end;
  for I := LocalMenus.Count - 1 downto 0 do
  begin
    Menu := TLocalMenu(LocalMenus[I]);
    RestoreMenu(Menu);
  end;
  FreeAndNil(OwnerWindows);
  FreeAndNil(LocalMenus);
  FreeAndNil(RestoredRadioMenus);
end;

initialization
  MenuTraceFile := INVALID_HANDLE_VALUE;
  ShuttingDown := False;
  LocalMenus := TList.Create;
  OwnerWindows := TList.Create;
  RestoredRadioMenus := TList.Create;

finalization
  ShutdownDarkMenus;
  if MenuTraceFile <> INVALID_HANDLE_VALUE then CloseHandle(MenuTraceFile);

end.
