unit FSMPDarkMode;

{ Optional darkmodelib bridge. No VCL dependencies: Graphics uses this unit too.
  Native dark mode needs Windows 10 1809+ without older compatibility
  mode. NT 5.0+ otherwise uses the legacy DLL. Both use absolute paths.
  C++ bool is Delphi Boolean (one byte); exported functions use cdecl. }

interface

uses Windows, Classes, Messages, CommCtrl;

const
  dmpAuto = 0;
  dmpEnabled = 1;
  dmpDisabled = 2;
  WM_FSMP_FILEVIEW_REFRESH = WM_APP + $46F;

procedure SetDarkModePreference(Value: Integer);
function DarkModePreference: Integer;
function DarkModeAvailable: Boolean;
function DarkModeLegacyAvailable: Boolean;
function DarkModeAutoAvailable: Boolean;
function DarkModeNativeActive: Boolean;
procedure InitializeDarkMode;
type
  TDarkModeRefreshProc = procedure;

procedure MarkPluginHostFSMP;
function PluginDarkModeManualAvailable: Boolean;
procedure QueueHostDarkMode(Mode, Backend: Byte);
function RefreshDarkMode(BeforeBackendSwitch: TDarkModeRefreshProc = nil): Boolean;
function DarkModeActive: Boolean;
function DarkModeWineDetected: Boolean;
function DarkModeSysColor(Index: Integer): COLORREF;
function DarkModeListBackground(Control: TObject; DefaultColor: COLORREF): COLORREF;
function DarkModeThemeClass: PWideChar;
function DarkModeWindows11: Boolean;
{ Shared GDI popup layout for the two VCL menu adapters. }
type
  TLegacyMenuMetrics = record
    GlyphWidth, GlyphHeight, GutterWidth, ArrowWidth, Padding, RowHeight,
      SeparatorHeight: Integer;
  end;

function LegacyMenuAvailable: Boolean;
function QueryLegacyMenuFont(var LogFont: TLogFont): Boolean;
function LegacyMenuScale(DC: HDC; Pixels: Integer): Integer;
procedure GetLegacyMenuMetrics(DC: HDC; ImageWidth, ImageHeight,
  TextHeight: Integer; var M: TLegacyMenuMetrics);
procedure PaintLegacyMenuRow(DC: HDC; const Bounds: TRect;
  const M: TLegacyMenuMetrics; Selected, Enabled, Separator, RTL: Boolean;
  var GlyphRect, TextRect, ArrowRect: TRect; var Foreground, Background: COLORREF);
procedure PaintLegacyMenuIconCheck(DC: HDC; const Bounds: TRect; Selected: Boolean);
function PaintLegacyMenuGlyph(DC: HDC; const Bounds: TRect;
  Kind: Integer; Foreground, Background: COLORREF): Boolean;
function LegacyPushButtonAvailable: Boolean;
function PaintLegacyPushButton(DC: HDC; const Bounds: TRect;
  State: Integer; ClipRect: PRect): Boolean;
function PaintDarkPressedButton(DC: HDC; const Bounds: TRect;
  Checked: Boolean = False; Hot: Boolean = False): Boolean;
procedure AdjustDarkToolbarDraw(Wnd: HWND; Draw: PNMTBCustomDraw; var DrawResult: Longint);
procedure ApplyDarkMode(Control: TObject; Wnd: HWND);
procedure RefreshDarkScrollBar(Wnd: HWND);
procedure ApplyComboDropDownTheme(Wnd: HWND);
procedure ApplyDarkCommonDialog(Wnd: HWND; FontOrColor: Boolean = False;
  FileDialog: Boolean = False);
procedure QueueDarkFileDialogView(Wnd: HWND);
procedure ApplyDarkFileDialogView(Wnd: HWND);
function DrawDarkACMComboItem(DialogWnd: HWND; Draw: PDrawItemStruct): Boolean;
function FSMPMessageBox(Wnd: HWND; Text, Caption: PChar; Flags: UINT): Integer; stdcall;
function DrawDarkHeader(Wnd: HWND; Draw: PNMCustomDraw; var DrawResult: Longint;
  ImageOverride: HIMAGELIST = 0): Boolean;
function PaintDarkHeader(Wnd: HWND; DC: HDC; ImageOverride: HIMAGELIST = 0): Boolean;

implementation

uses SysUtils, UxTheme;

const
  PlaylistBackgroundColor = $00292623; { RGB(35, 38, 41) }

type
  TProcedure = procedure; cdecl;
  TCheck = function: Boolean; cdecl;
  TNativeConfigure = function(RequestNative: Boolean): Boolean; cdecl;
  TConfig = procedure(Mode: UINT); cdecl;
  TDefaults = procedure(UpdateObjects: Boolean); cdecl;
  TWindow = procedure(Wnd: HWND); cdecl;
  TLegacyPushButton = function(DC: HDC; Bounds: PRect; State: Integer;
    ClipRect: PRect): Boolean; cdecl;
  TLegacyMenuGlyph = function(DC: HDC; Bounds: PRect; Kind: Integer;
    Foreground, Background: COLORREF): Boolean; cdecl;
  TWindowTheme = procedure(Wnd: HWND; Theme: PWideChar); cdecl;
  TColor = function: COLORREF; cdecl;
  TBrush = function: HBRUSH; cdecl;
  TFileDialogSetSubclass = function(Wnd: HWND; Proc: Pointer;
    ID, RefData: DWORD): BOOL; stdcall;
  TFileDialogRemoveSubclass = function(Wnd: HWND; Proc: Pointer;
    ID: DWORD): BOOL; stdcall;
  TFileDialogDefSubclass = function(Wnd: HWND; Msg: UINT;
    WParam: WPARAM; LParam: LPARAM): Longint; stdcall;
  TFileDialogDrawText = function(DC: HDC; Text: PWideChar; Count: Integer;
    var Bounds: TRect; Flags: UINT): Integer; stdcall;
  TFileDialogGetComboInfo = function(Wnd: HWND; var Info: TComboBoxInfo): BOOL; stdcall;
  TSetColor = function(Color: COLORREF): COLORREF; cdecl;
  TSetSysColor = procedure(Index: Integer; Color: COLORREF); cdecl;
  TLegacyScrollBar = procedure(Wnd: HWND; Standalone: LongBool); cdecl;
  TThemeProperties = function: DWORD; stdcall;
  TThemeName = function: PWideChar; cdecl;
  TNtVersion = procedure(var Major, Minor, Build: DWORD); stdcall;
  { Native version structure uses Unicode even in the ANSI build. }
  TNativeVersionInfo = record
    Size, Major, Minor, Build, Platform: DWORD;
    CSDVersion: array[0..127] of WideChar;
  end;
  TRtlGetVersion = function(var Info: TNativeVersionInfo): Longint; stdcall;
  TCommonDialogHook = function(Wnd: HWND; Msg: UINT; WParam: WPARAM;
    LParam: LPARAM): UINT; stdcall;
  TDarkTaskDialog = function(Config, Button, RadioButton,
    Verification: Pointer): HRESULT; cdecl;
  TTaskDialogCallback32 = function(Wnd: HWND; Msg: UINT; WParam: WPARAM;
    LParam: LPARAM; RefData: Longint): HRESULT; stdcall;
  { TASKDIALOGCONFIG is packed by the Windows SDK. All pointers and handles
    here are 32-bit; this declaration is 96 bytes and is private to the bridge. }
  TTaskDialogConfig32 = packed record
    cbSize: UINT;
    hwndParent: HWND;
    hInstance: HINST;
    dwFlags: DWORD;
    dwCommonButtons: DWORD;
    pszWindowTitle: PWideChar;
    MainIcon: Pointer; { union: HICON or a PWideChar resource identifier }
    pszMainInstruction: PWideChar;
    pszContent: PWideChar;
    cButtons: UINT;
    pButtons: Pointer;
    nDefaultButton: Integer;
    cRadioButtons: UINT;
    pRadioButtons: Pointer;
    nDefaultRadioButton: Integer;
    pszVerificationText: PWideChar;
    pszExpandedInformation: PWideChar;
    pszExpandedControlText: PWideChar;
    pszCollapsedControlText: PWideChar;
    FooterIcon: Pointer;
    pszFooter: PWideChar;
    pfCallback: TTaskDialogCallback32;
    lpCallbackData: Longint;
    cxWidth: UINT;
  end;
  THighContrastInfo = record
    cbSize: UINT;
    dwFlags: DWORD;
    DefaultScheme: PChar;
  end;

var
  DarkLibrary: HMODULE;
  NativeWindowsBuild: DWORD;
  NativeDialogWindow, TaskDialogWindow: TWindow;
  EraseBackgroundWindow, RemoveComboExSubclass: TWindow;
  NativeCommonDialogHook: TCommonDialogHook;
  NativeDarkTaskDialog: TDarkTaskDialog;
  Initialized, Active, WasActive, LegacyBackend: Boolean;
  FollowsSharedState, OwnLibrary: Boolean;
  NativeBackendAllowed, LastNativeRequest: Boolean;
  PendingHostDarkMode, HostDarkModeState, PluginHostFSMP: Longint;
  WineDetectionDone, WineDetected: Boolean;
  FileDialogViewUpdating: Boolean;
  Preference: Integer;
  Init: TProcedure;
  Supported, IsEnabled: TCheck;
  ConfigureNative: TNativeConfigure;
  Configure: TConfig;
  Defaults: TDefaults;
  ExplorerTheme, TitleBar: TWindow;
  RegisterDarkScrollBar: TWindow;
  LegacyScrollBar: TLegacyScrollBar;
  RemoveLegacyScrollBar: TWindow;
  CheckRadioSubclass, RemoveCheckRadioSubclass: TWindow;
  PushButtonSubclass, RemovePushButtonSubclass: TWindow;
  LegacyPushButton: TLegacyPushButton;
  LegacyMenuGlyph: TLegacyMenuGlyph;
  ComboSubclass, RemoveComboSubclass: TWindow;
  UpDownSubclass, RemoveUpDownSubclass: TWindow;
  MenuBarSubclass, RemoveMenuBarSubclass: TWindow;
  ListViewSubclass, RemoveListViewSubclass: TWindow;
  OverrideSysColor: TSetSysColor;
  SetEdge, SetHotEdge, SetDisabledEdge: TSetColor;
  UpdateThemeObjects: TProcedure;
  ThemeProperties: TThemeProperties;
  ExperimentalTheme: TWindowTheme;
  ThemeName: TThemeName;
  DlgColor, CtrlColor, TextColor, DisabledColor, EdgeColor: TColor;
  CtrlBrush: TBrush;
  FileDialogSetWindowSubclass: TFileDialogSetSubclass;
  FileDialogRemoveWindowSubclass: TFileDialogRemoveSubclass;
  FileDialogDefSubclassProc: TFileDialogDefSubclass;
  FileDialogDrawTextW: TFileDialogDrawText;
  FileDialogGetComboInfo: TFileDialogGetComboInfo;

{ ACM's Attributes combo is owner-drawn (CBS_HASSTRINGS). Its tab-separated
  item text contains the format description and bitrate. The generic combo
  subclass delegates these rows back to ACM, whose painter uses a light fill.
  Handle only these rows in the ACM hook; retain the native list and selection. }
function DrawDarkACMComboItem(DialogWnd: HWND; Draw: PDrawItemStruct): Boolean;
var
  Style: Longint;
  TextLen, Copied, TabPos, SavedDC, RateWidth: Integer;
  Text, RateText: string;
  Background, Foreground: COLORREF;
  Brush: HBRUSH;
  Font: HFONT;
  TextRect, RateRect, MeasureRect: TRect;
  Disabled, Selected: Boolean;
begin
  Result := False;
  if not Active or LegacyBackend or (Draw = nil) then Exit;
  if (Draw^.CtlType <> ODT_COMBOBOX) or (Draw^.hDC = 0) then Exit;
  if (Draw^.hwndItem = 0) or (GetParent(Draw^.hwndItem) <> DialogWnd) then Exit;
  Style := GetWindowLong(Draw^.hwndItem, GWL_STYLE);
  if ((Style and (CBS_OWNERDRAWFIXED or CBS_OWNERDRAWVARIABLE)) = 0) or
    ((Style and CBS_HASSTRINGS) = 0) then Exit;

  Text := '';
  if Draw^.itemID <> UINT(-1) then
  begin
    TextLen := SendMessage(Draw^.hwndItem, CB_GETLBTEXTLEN, Draw^.itemID, 0);
    if (TextLen < 0) or (TextLen > 4096) then Exit;
    SetLength(Text, TextLen + 1);
    Copied := SendMessage(Draw^.hwndItem, CB_GETLBTEXT, Draw^.itemID,
      LPARAM(PChar(Text)));
    if (Copied < 0) or (Copied > TextLen) then Exit;
    SetLength(Text, Copied);
  end;
  RateText := '';
  TabPos := Pos(#9, Text);
  if TabPos <> 0 then
  begin
    RateText := Copy(Text, TabPos + 1, Length(Text));
    SetLength(Text, TabPos - 1);
  end;

  Disabled := ((Draw^.itemState and (ODS_DISABLED or ODS_GRAYED)) <> 0) or
    not IsWindowEnabled(Draw^.hwndItem);
  Selected := ((Draw^.itemState and ODS_SELECTED) <> 0) and not Disabled;
  Background := CtrlColor();
  Foreground := TextColor();
  if Selected then
  begin
    Background := GetSysColor(COLOR_HIGHLIGHT);
    Foreground := GetSysColor(COLOR_HIGHLIGHTTEXT);
  end
  else if Disabled then Foreground := DisabledColor();
  Brush := CreateSolidBrush(Background);
  if Brush = 0 then Exit;
  SavedDC := SaveDC(Draw^.hDC);
  if SavedDC = 0 then
  begin
    DeleteObject(Brush);
    Exit;
  end;
  try
    IntersectClipRect(Draw^.hDC, Draw^.rcItem.Left, Draw^.rcItem.Top,
      Draw^.rcItem.Right, Draw^.rcItem.Bottom);
    FillRect(Draw^.hDC, Draw^.rcItem, Brush);
    SetBkColor(Draw^.hDC, Background);
    SetTextColor(Draw^.hDC, Foreground);
    SetBkMode(Draw^.hDC, TRANSPARENT);
    Font := HFONT(SendMessage(Draw^.hwndItem, WM_GETFONT, 0, 0));
    if Font <> 0 then SelectObject(Draw^.hDC, Font);
    TextRect := Draw^.rcItem;
    InflateRect(TextRect, -2, 0);
    if Length(RateText) <> 0 then
    begin
      MeasureRect := Rect(0, 0, 0, 0);
      DrawText(Draw^.hDC, PChar(RateText), Length(RateText), MeasureRect,
        DT_SINGLELINE or DT_NOPREFIX or DT_CALCRECT);
      RateWidth := MeasureRect.Right - MeasureRect.Left;
      RateRect := TextRect;
      RateRect.Left := RateRect.Right - RateWidth;
      if RateRect.Left < TextRect.Left then RateRect.Left := TextRect.Left;
      TextRect.Right := RateRect.Left - 8;
      if TextRect.Right < TextRect.Left then TextRect.Right := TextRect.Left;
      DrawText(Draw^.hDC, PChar(RateText), Length(RateText), RateRect,
        DT_SINGLELINE or DT_VCENTER or DT_RIGHT or DT_NOPREFIX);
    end;
    DrawText(Draw^.hDC, PChar(Text), Length(Text), TextRect,
      DT_SINGLELINE or DT_VCENTER or DT_LEFT or DT_NOPREFIX or DT_END_ELLIPSIS);
    if ((Draw^.itemState and ODS_FOCUS) <> 0) and
      ((Draw^.itemState and $0200) = 0) then { ODS_NOFOCUSRECT }
      DrawFocusRect(Draw^.hDC, Draw^.rcItem);
    Result := True;
  finally
    RestoreDC(Draw^.hDC, SavedDC);
    DeleteObject(Brush);
  end;
end;

const
  FileViewRefreshProperty = 'FSMP.DarkFileViewPending';
  FileViewReadyProperty = 'FSMP.DarkFileViewReady';
  FileViewPaintedProperty = 'FSMP.DarkFileViewPainted';
  FileViewEraseRepairProperty = 'FSMP.DarkFileViewEraseRepair';
  FileNameReadyProperty = 'FSMP.DarkFileNameReady';
  FileViewGuardID = $46534D56;
  FileNameGuardID = $46534D43;
  FileViewQueryInterface = $10BD; { comctl32 v6.10+ ListView QueryInterface }
  FileViewSortColumnColor = 3; { SDK VPCF_SORTCOLUMN }
  IID_FileViewVisualProperties: TGUID = '{E693CF68-D967-4112-8763-99172AEE5E5A}';

type
  { SDK IVisualProperties vtable; no VCL dependency. }
  IFileViewVisualProperties = interface(IUnknown)
    ['{E693CF68-D967-4112-8763-99172AEE5E5A}']
    function SetWatermark(Bitmap: HBITMAP; Flags: DWORD): HRESULT; stdcall;
    function SetColor(Kind: Integer; Color: COLORREF): HRESULT; stdcall;
    function GetColor(Kind: Integer; out Color: COLORREF): HRESULT; stdcall;
    function SetItemHeight(Height: Integer): HRESULT; stdcall;
    function GetItemHeight(out Height: Integer): HRESULT; stdcall;
    function SetFont(Font: Pointer; Redraw: BOOL): HRESULT; stdcall;
    function GetFont(Font: Pointer): HRESULT; stdcall;
    function SetTheme(SubAppName, SubIDList: PWideChar): HRESULT; stdcall;
  end;

{ Keep this walk compatible with Win9x: no static GetAncestor import. }
function FileDialogRoot(Wnd: HWND): HWND;
var
  ParentWnd: HWND;
begin
  Result := Wnd;
  while (Result <> 0) and
    ((GetWindowLong(Result, GWL_STYLE) and WS_CHILD) <> 0) do
  begin
    ParentWnd := GetParent(Result);
    if ParentWnd = 0 then Break;
    Result := ParentWnd;
  end;
end;

procedure SetFolderViewSortColor(Wnd: HWND; Background: COLORREF);
var
  Visual: IFileViewVisualProperties;

  function Lighter(Component: Byte): Byte;
  begin
    if Component > 249 then
      Result := 255
    else
      Result := Component + 6;
  end;

begin
  Visual := nil;
  SendMessage(Wnd, FileViewQueryInterface,
    DWORD(@IID_FileViewVisualProperties), Longint(@Visual));
  if Visual <> nil then
    Visual.SetColor(FileViewSortColumnColor,
      RGB(Lighter(GetRValue(Background)), Lighter(GetGValue(Background)),
        Lighter(GetBValue(Background))));
end;

procedure RefreshFileViewColors(Wnd: HWND);
var
  Background, Foreground: COLORREF;
begin
  Background := DarkModeSysColor(COLOR_BTNFACE);
  Foreground := DarkModeSysColor(COLOR_WINDOWTEXT);
  if COLORREF(SendMessage(Wnd, LVM_GETBKCOLOR, 0, 0)) <> Background then
  begin
    { A Shell color reset starts a transition; protect erasure until repaint. }
    SetProp(Wnd, FileViewEraseRepairProperty, 1);
    SendMessage(Wnd, LVM_SETBKCOLOR, 0, LPARAM(Background));
  end;
  if COLORREF(SendMessage(Wnd, LVM_GETTEXTBKCOLOR, 0, 0)) <> Background then
    SendMessage(Wnd, LVM_SETTEXTBKCOLOR, 0, LPARAM(Background));
  if COLORREF(SendMessage(Wnd, LVM_GETTEXTCOLOR, 0, 0)) <> Foreground then
    SendMessage(Wnd, LVM_SETTEXTCOLOR, 0, LPARAM(Foreground));
end;

function FileViewGuardProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM; ID, RefData: DWORD): Longint; stdcall;
var
  Bounds: TRect;
  Brush: HBRUSH;
  HasUpdate: Boolean;
begin
  if Msg = WM_NCDESTROY then
  begin
    RemoveProp(Wnd, FileViewReadyProperty);
    RemoveProp(Wnd, FileViewPaintedProperty);
    RemoveProp(Wnd, FileViewEraseRepairProperty);
    FileDialogRemoveWindowSubclass(Wnd, @FileViewGuardProc, ID);
  end
  else if Active then
  begin
    if (Msg = WM_PAINT) or (Msg = WM_PRINTCLIENT) or
      (Msg = WM_ERASEBKGND) then
      RefreshFileViewColors(Wnd);
    if Msg = WM_ERASEBKGND then
    begin
      { Shield a new/reinitialized view, but retain native erasure for steady
        scrolling once a complete onscreen paint has established dark colors. }
      if (GetProp(Wnd, FileViewPaintedProperty) = 0) or
        (GetProp(Wnd, FileViewEraseRepairProperty) <> 0) then
      begin
        GetClientRect(Wnd, Bounds);
        Brush := CreateSolidBrush(DarkModeSysColor(COLOR_BTNFACE));
        if Brush <> 0 then
        begin
          FillRect(HDC(WParam), Bounds, Brush);
          DeleteObject(Brush);
          Result := 1;
          Exit;
        end;
      end;
    end
    else if (Msg = WM_PAINT) and (WParam = 0) then
    begin
      HasUpdate := GetUpdateRect(Wnd, Bounds, False);
      Result := FileDialogDefSubclassProc(Wnd, Msg, WParam, LParam);
      if HasUpdate and IsWindow(Wnd) then
      begin
        SetProp(Wnd, FileViewPaintedProperty, 1);
        RemoveProp(Wnd, FileViewEraseRepairProperty);
      end;
      Exit;
    end;
  end;
  Result := FileDialogDefSubclassProc(Wnd, Msg, WParam, LParam);
end;

type
  { Native 32-bit COMBOBOXEXITEMW: 36 bytes, with UTF-16 history text. }
  TFileNameHistoryItem = packed record
    Mask: UINT;
    Index: Longint;
    Text: PWideChar;
    TextCapacity: Integer;
    Image, SelectedImage, Overlay, Indent: Integer;
    Data: LPARAM;
  end;

function DrawFileNameHistory(Wnd: HWND; Draw: PDrawItemStruct): Boolean;
var
  Item: TFileNameHistoryItem;
  Buffer, Text: WideString;
  Bounds: TRect;
  Background, Foreground: COLORREF;
  Brush: HBRUSH;
  Font: HFONT;
  SavedDC: Integer;
begin
  Result := False;
  if not Assigned(FileDialogDrawTextW) then Exit;
  if (Draw = nil) or (Draw^.CtlType <> ODT_COMBOBOX) or
    (Draw^.hDC = 0) or (GetParent(Draw^.hwndItem) <> Wnd) then Exit;
  Text := '';
  if Draw^.itemID <> UINT(-1) then
  begin
    SetLength(Buffer, 32768);
    FillChar(Item, SizeOf(Item), 0);
    Item.Mask := 1; { CBEIF_TEXT: filename history contains plain text. }
    Item.Index := Longint(Draw^.itemID);
    Item.Text := PWideChar(Buffer);
    Item.TextCapacity := Length(Buffer);
    if SendMessage(Wnd, WM_USER + 13, 0, LPARAM(@Item)) = 0 then Exit;
      { CBEM_GETITEMW; do not interpret the native itemData pointer. }
    if (Item.Text = nil) or (Longint(Item.Text) = -1) then Exit;
    Text := WideString(Item.Text);
  end;
  Background := DarkModeSysColor(COLOR_WINDOW);
  Foreground := DarkModeSysColor(COLOR_WINDOWTEXT);
  if (Draw^.itemState and (ODS_DISABLED or ODS_GRAYED)) <> 0 then
    Foreground := DarkModeSysColor(COLOR_GRAYTEXT)
  else if (Draw^.itemState and ODS_SELECTED) <> 0 then
  begin
    Background := GetSysColor(COLOR_HIGHLIGHT);
    Foreground := GetSysColor(COLOR_HIGHLIGHTTEXT);
  end;
  Brush := CreateSolidBrush(Background);
  if Brush = 0 then Exit;
  SavedDC := SaveDC(Draw^.hDC);
  if SavedDC = 0 then
  begin
    DeleteObject(Brush);
    Exit;
  end;
  try
    IntersectClipRect(Draw^.hDC, Draw^.rcItem.Left, Draw^.rcItem.Top,
      Draw^.rcItem.Right, Draw^.rcItem.Bottom);
    FillRect(Draw^.hDC, Draw^.rcItem, Brush);
    SetBkMode(Draw^.hDC, TRANSPARENT);
    SetTextColor(Draw^.hDC, Foreground);
    Font := HFONT(SendMessage(Draw^.hwndItem, WM_GETFONT, 0, 0));
    if Font <> 0 then SelectObject(Draw^.hDC, Font);
    Bounds := Draw^.rcItem;
    InflateRect(Bounds, -2, 0);
    FileDialogDrawTextW(Draw^.hDC, PWideChar(Text), Length(Text), Bounds,
      DT_SINGLELINE or DT_VCENTER or DT_LEFT or DT_NOPREFIX or DT_END_ELLIPSIS);
    if ((Draw^.itemState and ODS_FOCUS) <> 0) and
      ((Draw^.itemState and $0200) = 0) then
      DrawFocusRect(Draw^.hDC, Draw^.rcItem);
    Result := True;
  finally
    RestoreDC(Draw^.hDC, SavedDC);
    DeleteObject(Brush);
  end;
end;

procedure ThemeFileNameHistoryPopup(Combo: HWND);
var
  Info: TComboBoxInfo;
begin
  FillChar(Info, SizeOf(Info), 0);
  Info.cbSize := SizeOf(Info);
  { NT 5.0 provides the function, not the later combo message. }
  if Assigned(FileDialogGetComboInfo) then
  begin
    if not FileDialogGetComboInfo(Combo, Info) then Exit;
  end
  else if SendMessage(Combo, $0164, 0, LPARAM(@Info)) <= 0 then Exit;
  if not IsWindow(Info.hwndList) then Exit;
  if Assigned(RegisterDarkScrollBar) then RegisterDarkScrollBar(Info.hwndList);
  ExperimentalTheme(Info.hwndList, 'DarkMode_Explorer');
end;

function FileNameComboGuardProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM; ID, RefData: DWORD): Longint; stdcall;
begin
  if Msg = WM_NCDESTROY then
  begin
    RemoveProp(Wnd, FileNameReadyProperty);
    FileDialogRemoveWindowSubclass(Wnd, @FileNameComboGuardProc, ID);
  end
  else if Active then
  begin
    if Msg = WM_DRAWITEM then
      if DrawFileNameHistory(Wnd, PDrawItemStruct(LParam)) then
      begin
        Result := 1;
        Exit;
      end;
    if Assigned(CtrlBrush) and ((Msg = WM_CTLCOLORLISTBOX) or
      (Msg = WM_CTLCOLOREDIT) or (Msg = WM_CTLCOLORSTATIC)) then
    begin
      SetBkColor(HDC(WParam), DarkModeSysColor(COLOR_WINDOW));
      SetTextColor(HDC(WParam), DarkModeSysColor(COLOR_WINDOWTEXT));
      Result := Longint(CtrlBrush());
      Exit;
    end;
    if (Msg = WM_COMMAND) and (HIWORD(WParam) = CBN_DROPDOWN) then
      ThemeFileNameHistoryPopup(HWND(RefData));
  end;
  Result := FileDialogDefSubclassProc(Wnd, Msg, WParam, LParam);
end;

procedure ThemeFileNameCombo(DialogWnd: HWND);
var
  ComboEx, Combo: HWND;
  ClassName: array[0..63] of Char;
begin
  if not LegacyBackend and not DarkModeWindows11 then Exit;
  ComboEx := GetDlgItem(DialogWnd, $047C); { cmb13: native File name ComboBoxEx }
  if ComboEx = 0 then Exit;
  if GetClassName(ComboEx, @ClassName[0], Length(ClassName)) = 0 then Exit;
  if lstrcmp(@ClassName[0], 'ComboBoxEx32') <> 0 then Exit;
  Combo := HWND(SendMessage(ComboEx, WM_USER + 6, 0, 0)); { CBEM_GETCOMBOCONTROL }
  if not IsWindow(Combo) or (GetProp(ComboEx, FileNameReadyProperty) = Combo) then Exit;
  if GetProp(ComboEx, FileNameReadyProperty) = 0 then
  begin
    if not FileDialogSetWindowSubclass(ComboEx, @FileNameComboGuardProc,
      FileNameGuardID, DWORD(Combo)) then Exit;
    if Assigned(RemoveComboExSubclass) then RemoveComboExSubclass(ComboEx);
  end
  else
    FileDialogSetWindowSubclass(ComboEx, @FileNameComboGuardProc,
      FileNameGuardID, DWORD(Combo));
  if Assigned(NativeDialogWindow) then NativeDialogWindow(Combo);
  ExperimentalTheme(ComboEx, 'DarkMode_CFD');
  ExperimentalTheme(Combo, 'DarkMode_CFD');
  ComboSubclass(Combo);
  SetProp(ComboEx, FileNameReadyProperty, Combo);
  ThemeFileNameHistoryPopup(Combo);
  Windows.RedrawWindow(Combo, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_ALLCHILDREN);
end;

procedure QueueDarkFileDialogView(Wnd: HWND);
begin
  if not Active or FileDialogViewUpdating or (Wnd = 0) then Exit;
  if not (Assigned(FileDialogSetWindowSubclass) and
    Assigned(FileDialogRemoveWindowSubclass) and Assigned(FileDialogDefSubclassProc)) then Exit;
  { Repair existing/new views before returning to Shell; retain a queued pass
    for children created after the notification completes. }
  ApplyDarkFileDialogView(Wnd);
  if GetProp(Wnd, FileViewRefreshProperty) <> 0 then Exit;
  if not SetProp(Wnd, FileViewRefreshProperty, 1) then Exit;
  if not PostMessage(Wnd, WM_FSMP_FILEVIEW_REFRESH, 0, 0) then
    RemoveProp(Wnd, FileViewRefreshProperty);
end;

function ThemeDialogFolderView(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  ClassName: array[0..63] of Char;
  ShellView: HWND;
  SuspendRedraw: Boolean;
begin
  Result := True;
  if GetClassName(Wnd, @ClassName[0], Length(ClassName)) = 0 then Exit;
  if lstrcmp(@ClassName[0], 'SysListView32') <> 0 then Exit;
  ShellView := GetParent(Wnd);
  if GetClassName(ShellView, @ClassName[0], Length(ClassName)) = 0 then Exit;
  if lstrcmp(@ClassName[0], 'SHELLDLL_DefView') <> 0 then Exit;
  if FileDialogRoot(Wnd) <> HWND(Param) then Exit;

  if GetProp(Wnd, FileViewReadyProperty) = 0 then
  begin
    if not FileDialogSetWindowSubclass(Wnd, @FileViewGuardProc,
      FileViewGuardID, 0) then Exit;
    SuspendRedraw := IsWindowVisible(Wnd);
    if SuspendRedraw then SendMessage(Wnd, WM_SETREDRAW, 0, 0);
    try
      { The Shell parent is exposed while Windows replaces/repopulates its view. }
      if Assigned(EraseBackgroundWindow) then EraseBackgroundWindow(ShellView);
      if Assigned(RegisterDarkScrollBar) then RegisterDarkScrollBar(Wnd);
      if Assigned(NativeDialogWindow) then NativeDialogWindow(ShellView);
      if not IsWindow(Wnd) then Exit;
      { No intermediate light Explorer theme, and no repeated theme broadcasts
        each time the folder changes on an already-initialized HWND. }
      ExperimentalTheme(Wnd, 'DarkMode_Explorer');
      if Assigned(ListViewSubclass) then ListViewSubclass(Wnd);
      RefreshFileViewColors(Wnd);
      SetProp(Wnd, FileViewReadyProperty, 1);
    finally
      if SuspendRedraw and IsWindow(Wnd) then SendMessage(Wnd, WM_SETREDRAW, 1, 0);
    end;
  end;
  if not IsWindow(Wnd) then Exit;
  RefreshFileViewColors(Wnd);
  { The optional visual-properties interface also works in legacy mode
    when the underlying common control supports it. }
  SetFolderViewSortColor(Wnd, DarkModeSysColor(COLOR_BTNFACE));
  Windows.RedrawWindow(Wnd, nil, 0,
    RDW_INVALIDATE or RDW_FRAME or RDW_ALLCHILDREN);
end;

procedure ApplyDarkFileDialogView(Wnd: HWND);
var
  DialogWnd: HWND;
begin
  if Wnd = 0 then Exit;
  RemoveProp(Wnd, FileViewRefreshProperty);
  if not Active or FileDialogViewUpdating or not IsWindow(Wnd) then Exit;
  if not (Assigned(FileDialogSetWindowSubclass) and
    Assigned(FileDialogRemoveWindowSubclass) and Assigned(FileDialogDefSubclassProc)) then Exit;
  DialogWnd := FileDialogRoot(Wnd);
  if DialogWnd = 0 then Exit;
  FileDialogViewUpdating := True;
  try
    EnumChildWindows(DialogWnd, @ThemeDialogFolderView, LPARAM(DialogWnd));
    ThemeFileNameCombo(DialogWnd);
  finally
    FileDialogViewUpdating := False;
  end;
end;

procedure ApplyDarkCommonDialog(Wnd: HWND; FontOrColor, FileDialog: Boolean);
var
  DialogWnd: HWND;
begin
  if not Active or (Wnd = 0) then Exit;
  { The same GDI tree handles Open/Save on both backends. Other common
    dialogs remain native-only for this experiment. }
  if LegacyBackend and not FileDialog then Exit;
  if FontOrColor and Assigned(NativeCommonDialogHook) then
  begin
    { Preserve the VCL's ANSI hook, template, OnShow and Font Apply handling.
      The library callback only attaches its paint subclasses here. }
    NativeCommonDialogHook(Wnd, WM_INITDIALOG, 0, 0);
    Exit;
  end;
  if not Assigned(NativeDialogWindow) then Exit;
  DialogWnd := FileDialogRoot(Wnd);
  NativeDialogWindow(DialogWnd);
  if DialogWnd <> Wnd then NativeDialogWindow(Wnd);
end;

function MessageTaskCallback(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM; RefData: Longint): HRESULT; stdcall;
var
  Flags: UINT;
begin
  Result := 0; { S_OK }
  Flags := UINT(RefData);
  if Msg = 7 then { TDN_DIALOG_CONSTRUCTED }
  begin
    if Active and Assigned(TaskDialogWindow) then TaskDialogWindow(Wnd);
    if (Flags and (MB_TOPMOST or MB_SYSTEMMODAL)) <> 0 then
      SetWindowPos(Wnd, HWND_TOPMOST, 0, 0, 0, 0,
        SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
    if (Flags and MB_SETFOREGROUND) <> 0 then SetForegroundWindow(Wnd);
  end
  else if (Msg = 0) and ((Flags and $F0) = MB_ICONQUESTION) then { TDN_CREATED }
    MessageBeep(MB_ICONQUESTION);
end;

function FSMPMessageBox(Wnd: HWND; Text, Caption: PChar; Flags: UINT): Integer; stdcall;
const
  MsgTypeMask = $000F;
  MsgIconMask = $00F0;
  MsgDefaultMask = $0F00;
  TaskSizeToContent = $01000000;
  TaskUseHIconMain = $0002;
  TaskAllowCancellation = $0008;
  TaskRTLLayout = $2000;
  TaskOKButton = $0001;
  TaskYesButton = $0002;
  TaskNoButton = $0004;
  TaskCancelButton = $0008;
  SupportedFlags = MsgTypeMask or MsgIconMask or MsgDefaultMask or
    MB_SYSTEMMODAL or MB_TOPMOST or MB_SETFOREGROUND or MB_RTLREADING;
var
  Config: TTaskDialogConfig32;
  WideText, WideCaption: WideString;
  Status: HRESULT;
  Icon: HICON;
  FPUControlWord: Word;
begin
  { Leave ANSI calls entirely native on older Windows, in light/high-contrast
    mode, without the helper, or for unsupported MessageBox semantics. }
  if Active and not LegacyBackend and Assigned(NativeDarkTaskDialog) and Assigned(TaskDialogWindow) and
    (SizeOf(TTaskDialogConfig32) = 96) and ((Flags and not SupportedFlags) = 0) and
    ((Flags and MsgTypeMask) in [MB_OK, MB_OKCANCEL, MB_YESNO]) then
  begin
    try
      if Text <> nil then WideText := WideString(AnsiString(Text));
      if Caption <> nil then WideCaption := WideString(AnsiString(Caption))
      else WideCaption := 'Error';
    except
      { Error reporting must still work if conversion/allocation fails. }
      Result := Windows.MessageBox(Wnd, Text, Caption, Flags);
      Exit;
    end;
    FillChar(Config, SizeOf(Config), 0);
    Config.cbSize := SizeOf(Config);
    Config.hwndParent := Wnd;
    Config.pszWindowTitle := PWideChar(WideCaption);
    if Text <> nil then Config.pszContent := PWideChar(WideText);
    Config.dwFlags := TaskSizeToContent;
    if (Flags and MB_RTLREADING) <> 0 then
      Config.dwFlags := Config.dwFlags or TaskRTLLayout;
    case Flags and MsgTypeMask of
      MB_OK:
        begin
          Config.dwCommonButtons := TaskOKButton;
          Config.nDefaultButton := IDOK;
          Config.dwFlags := Config.dwFlags or TaskAllowCancellation;
        end;
      MB_OKCANCEL:
        begin
          Config.dwCommonButtons := TaskOKButton or TaskCancelButton;
          Config.nDefaultButton := IDOK;
          if (Flags and MsgDefaultMask) = MB_DEFBUTTON2 then
            Config.nDefaultButton := IDCANCEL;
        end;
      MB_YESNO:
        begin
          Config.dwCommonButtons := TaskYesButton or TaskNoButton;
          Config.nDefaultButton := IDYES;
          if (Flags and MsgDefaultMask) = MB_DEFBUTTON2 then
            Config.nDefaultButton := IDNO;
        end;
    end;
    { Standard task-dialog icon IDs retain the Windows alert sounds. }
    case Flags and MsgIconMask of
      MB_ICONERROR: Config.MainIcon := Pointer($FFFE); { TD_ERROR_ICON }
      MB_ICONWARNING: Config.MainIcon := Pointer($FFFF); { TD_WARNING_ICON }
      MB_ICONINFORMATION: Config.MainIcon := Pointer($FFFD); { TD_INFORMATION_ICON }
      MB_ICONQUESTION:
        begin
          Icon := LoadIcon(0, IDI_QUESTION);
          if Icon <> 0 then
          begin
            Config.dwFlags := Config.dwFlags or TaskUseHIconMain;
            Config.MainIcon := Pointer(Icon);
          end;
        end;
    end;
    Config.pfCallback := @MessageTaskCallback;
    Config.lpCallbackData := Longint(Flags);
    Result := 0;
    { The WideStrings remain in scope throughout the modal call. Keep Delphi
      5's x87 control word intact, like TCommonDialog.TaskModalDialog does. }
    asm
      FNSTCW FPUControlWord
    end;
    try
      Status := NativeDarkTaskDialog(@Config, @Result, nil, nil);
    finally
      asm
        FNCLEX
        FLDCW FPUControlWord
      end;
    end;
    if Status = 0 then
    begin
      if ((Flags and MsgTypeMask) = MB_OK) and (Result = IDCANCEL) then
        Result := IDOK;
      Exit;
    end;
  end;
  Result := Windows.MessageBox(Wnd, Text, Caption, Flags);
end;

procedure SetDarkModePreference(Value: Integer);
begin
  if (Value < dmpAuto) or (Value > dmpDisabled) then Value := dmpAuto;
  InterlockedExchange(Preference, Value);
end;

function DarkModePreference: Integer;
begin
  Result := Preference;
end;

function DarkModeAvailable: Boolean;
begin
  Result := False;
  if DarkLibrary = 0 then Exit;
  Result := Supported();
end;

function DarkModeLegacyAvailable: Boolean;
begin
  { Unlike DarkModeNativeActive, this also identifies the backend while
    dark mode is disabled, so the preference UI can make the right choice. }
  Result := DarkModeAvailable and LegacyBackend;
end;

function DarkModeAutoAvailable: Boolean;
begin
  Result := DarkModeAvailable and not LegacyBackend;
end;

function DarkModeNativeActive: Boolean;
begin
  Result := Active and not LegacyBackend;
end;

procedure MarkPluginHostFSMP;
begin
  InterlockedExchange(PluginHostFSMP, 1);
end;

function PluginDarkModeManualAvailable: Boolean;
begin
  Result := (PluginHostFSMP = 0) and not FollowsSharedState and DarkModeAvailable;
end;

procedure QueueHostDarkMode(Mode, Backend: Byte);
begin
  if (Mode <= 1) and (Backend <= 1) then
  begin
    MarkPluginHostFSMP;
    InterlockedExchange(PendingHostDarkMode, 1 + Mode + 2 * Backend);
  end;
end;

procedure ReadHostDarkModeRequest;
var
  Pending: Longint;
begin
  Pending := InterlockedExchange(PendingHostDarkMode, 0);
  if Pending <> 0 then HostDarkModeState := Pending;
end;

function RequestNativeBackend: Boolean;
begin
  Result := NativeBackendAllowed and
    ((HostDarkModeState = 0) or (((HostDarkModeState - 1) and 2) <> 0));
end;

function ReadDarkPreference: Boolean;
var
  Key: HKEY;
  Value, ValueType, ValueSize: DWORD;
  HC: THighContrastInfo;
begin
  Result := False;
  FillChar(HC, SizeOf(HC), 0);
  HC.cbSize := SizeOf(HC);
  { Unknown accessibility state must leave the existing UI alone. }
  if not SystemParametersInfo($0042, SizeOf(HC), @HC, 0) then Exit;
  if (HC.dwFlags and 1) <> 0 then Exit;
  { Accessibility overrides both automatic and manually enabled dark mode. }
  if HostDarkModeState <> 0 then
  begin
    Result := ((HostDarkModeState - 1) and 1) <> 0;
    Exit;
  end;
  if PluginHostFSMP = 0 then
  begin
    if Preference = dmpDisabled then Exit;
    if Preference = dmpEnabled then
    begin
      Result := True;
      Exit;
    end;
  end;
  { The actual OS, rather than the selected renderer, determines whether
    its dark-mode preference is available. }
  if NativeWindowsBuild < 10240 then Exit;
  if RegOpenKeyEx(HKEY_CURRENT_USER,
    'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
    0, KEY_QUERY_VALUE, Key) <> ERROR_SUCCESS then Exit;
  Value := 1;
  ValueType := REG_NONE;
  ValueSize := SizeOf(Value);
  Result := (RegQueryValueEx(Key, 'AppsUseLightTheme', nil, @ValueType,
    @Value, @ValueSize) = ERROR_SUCCESS);
  RegCloseKey(Key);
  Result := Result and (ValueType = REG_DWORD) and
    (ValueSize = SizeOf(Value)) and (Value = 0);
end;

procedure UpdateDarkColors;
begin
  Defaults(True);
  if Active and Assigned(SetEdge) and Assigned(SetHotEdge) and
    Assigned(SetDisabledEdge) and Assigned(UpdateThemeObjects) then
  begin
    SetEdge(RGB(88, 88, 88));
    SetHotEdge(RGB(128, 128, 128));
    SetDisabledEdge(RGB(64, 64, 64));
    UpdateThemeObjects;
  end;
  { The list-view paint hook uses COLOR_BTNFACE for native grid lines.
    This export changes the library's hook palette, not Windows system colors.
    VCL background erasure is handled separately by TCustomListView. }
  if Active and Assigned(OverrideSysColor) then
    OverrideSysColor(COLOR_BTNFACE, RGB(60, 64, 72));
end;

function DarkModeWineDetected: Boolean;
var
  Module: HMODULE;
begin
  if not WineDetectionDone then
  begin
    Module := GetModuleHandle('ntdll.dll');
    WineDetected := False;
    if Module <> 0 then
      WineDetected := GetProcAddress(Module, 'wine_get_version') <> nil;
    WineDetectionDone := True;
  end;
  Result := WineDetected;
end;

function LoadDarkModeBeside(Module: HMODULE): HMODULE;
var
  Path: array[0..MAX_PATH] of Char;
  I: Integer;
  LibraryName: PChar;
begin
  Result := 0;
  LibraryName := 'darkmode2.dll';
  I := GetModuleFileName(Module, Path, SizeOf(Path));
  if (I = 0) or (I >= MAX_PATH) then Exit;
  while (I > 0) and (Path[I - 1] <> '\') do Dec(I);
  if (I = 0) or (I + lstrlen(LibraryName) >= MAX_PATH) then Exit;
  lstrcpy(@Path[I], LibraryName);
  Result := LoadLibrary(Path);
end;

function PrivatePluginRenderer: Boolean;
var
  PluginPath, HostPath, LibraryPath: array[0..MAX_PATH] of Char;
  N: Integer;
  PluginDir, HostDir, LibraryDir: string;
begin
  Result := False;
  if PluginHostFSMP <> 0 then Exit;
  N := GetModuleFileName(HInstance, PluginPath, MAX_PATH);
  if (N = 0) or (N >= MAX_PATH) then Exit;
  N := GetModuleFileName(0, HostPath, MAX_PATH);
  if (N = 0) or (N >= MAX_PATH) then Exit;
  N := GetModuleFileName(DarkLibrary, LibraryPath, MAX_PATH);
  if (N = 0) or (N >= MAX_PATH) then Exit;
  PluginDir := ExtractFilePath(string(PChar(@PluginPath[0])));
  HostDir := ExtractFilePath(string(PChar(@HostPath[0])));
  LibraryDir := ExtractFilePath(string(PChar(@LibraryPath[0])));
  Result := (AnsiCompareText(PluginDir, LibraryDir) = 0) and
    (AnsiCompareText(PluginDir, HostDir) <> 0);
end;

procedure InitializeDarkMode;
var
  Version: TNtVersion;
  RtlGetVersion: TRtlGetVersion;
  VersionInfo: TNativeVersionInfo;
  Major, Minor, Build: DWORD;
begin
  if Initialized then Exit;
  Initialized := True;
  { Honor the version reported to FSMP, including executable compatibility mode. }
  if Win32Platform <> VER_PLATFORM_WIN32_NT then Exit;
  if Win32MajorVersion < 5 then Exit;
  if DarkModeWineDetected then
  begin
    { Experimental Wine support: use only the shared legacy backend. }
    LegacyBackend := True;
    NativeWindowsBuild := 0;
  end
  else
  begin
    Version := GetProcAddress(GetModuleHandle('ntdll.dll'), 'RtlGetNtVersionNumbers');
    if Assigned(Version) then
    begin
      Version(Major, Minor, Build);
      Build := Build and $0FFFFFFF;
    end
    else
    begin
      RtlGetVersion := GetProcAddress(GetModuleHandle('ntdll.dll'), 'RtlGetVersion');
      if not Assigned(RtlGetVersion) then Exit;
      FillChar(VersionInfo, SizeOf(VersionInfo), 0);
      VersionInfo.Size := SizeOf(VersionInfo);
      if RtlGetVersion(VersionInfo) <> 0 then Exit;
      Major := VersionInfo.Major;
      Minor := VersionInfo.Minor;
      Build := VersionInfo.Build;
    end;
    { The x86 helper targets Windows 2000 (NT 5.0) and newer. }
    if Major < 5 then Exit;
    NativeWindowsBuild := Build;
    { Both OS paths use a single Windows 2000-compatible helper. The reported version
      also gates native APIs, so EXE compatibility mode remains a useful test. }
    LegacyBackend := not ((Win32MajorVersion >= 10) and (Major >= 10) and
      (Build >= 17763));
  end;
  if PluginHostFSMP <> 0 then
  begin
    DarkLibrary := LoadDarkModeBeside(0);
    if DarkLibrary = 0 then DarkLibrary := LoadDarkModeBeside(HInstance);
  end
  else
  begin
    DarkLibrary := LoadDarkModeBeside(HInstance);
    if DarkLibrary = 0 then DarkLibrary := LoadDarkModeBeside(0);
  end;
  OwnLibrary := DarkLibrary <> 0;
  if DarkLibrary = 0 then Exit;
  Init := GetProcAddress(DarkLibrary, 'initDarkMode');
  Supported := GetProcAddress(DarkLibrary, 'isExperimentalSupported');
  IsEnabled := GetProcAddress(DarkLibrary, 'isEnabled');
  ConfigureNative := GetProcAddress(DarkLibrary, 'configureNativeBackend');
  Configure := GetProcAddress(DarkLibrary, 'setDarkModeConfigEx');
  Defaults := GetProcAddress(DarkLibrary, 'setDefaultColors');
  ExplorerTheme := GetProcAddress(DarkLibrary, 'setDarkExplorerTheme');
  RegisterDarkScrollBar := GetProcAddress(DarkLibrary, 'enableDarkScrollBarForWindowAndChildren');
  LegacyScrollBar := GetProcAddress(DarkLibrary, 'setLegacyScrollBarSubclass');
  RemoveLegacyScrollBar := GetProcAddress(DarkLibrary, 'removeLegacyScrollBarSubclass');
  ExperimentalTheme := GetProcAddress(DarkLibrary, 'setDarkThemeExperimentalEx');
  TitleBar := GetProcAddress(DarkLibrary, 'setDarkTitleBar');
  ThemeName := GetProcAddress(DarkLibrary, 'getDarkModeThemeName');
  DlgColor := GetProcAddress(DarkLibrary, 'getDlgBackgroundColor');
  CtrlColor := GetProcAddress(DarkLibrary, 'getCtrlBackgroundColor');
  CtrlBrush := GetProcAddress(DarkLibrary, 'getCtrlBackgroundBrush');
  TextColor := GetProcAddress(DarkLibrary, 'getTextColor');
  DisabledColor := GetProcAddress(DarkLibrary, 'getDisabledTextColor');
  EdgeColor := GetProcAddress(DarkLibrary, 'getEdgeColor');
  SetEdge := GetProcAddress(DarkLibrary, 'setEdgeColor');
  SetHotEdge := GetProcAddress(DarkLibrary, 'setHotEdgeColor');
  SetDisabledEdge := GetProcAddress(DarkLibrary, 'setDisabledEdgeColor');
  UpdateThemeObjects := GetProcAddress(DarkLibrary, 'updateThemeBrushesAndPens');
  CheckRadioSubclass := GetProcAddress(DarkLibrary, 'setCheckboxOrRadioBtnCtrlSubclass');
  RemoveCheckRadioSubclass := GetProcAddress(DarkLibrary, 'removeCheckboxOrRadioBtnCtrlSubclass');
  { Optional new ABI: an older legacy DLL remains usable. }
  LegacyPushButton := GetProcAddress(DarkLibrary, 'drawLegacyPushButton');
  LegacyMenuGlyph := GetProcAddress(DarkLibrary, 'drawLegacyMenuGlyph');
  PushButtonSubclass := GetProcAddress(DarkLibrary, 'setPushButtonCtrlSubclass');
  RemovePushButtonSubclass := GetProcAddress(DarkLibrary, 'removePushButtonCtrlSubclass');
  ComboSubclass := GetProcAddress(DarkLibrary, 'setComboBoxCtrlSubclass');
  RemoveComboSubclass := GetProcAddress(DarkLibrary, 'removeComboBoxCtrlSubclass');
  UpDownSubclass := GetProcAddress(DarkLibrary, 'setUpDownCtrlSubclass');
  RemoveUpDownSubclass := GetProcAddress(DarkLibrary, 'removeUpDownCtrlSubclass');
  MenuBarSubclass := GetProcAddress(DarkLibrary, 'setWindowMenuBarSubclass');
  RemoveMenuBarSubclass := GetProcAddress(DarkLibrary, 'removeWindowMenuBarSubclass');
  { Optional additions: older helper DLLs can retain the original grid lines. }
  ListViewSubclass := GetProcAddress(DarkLibrary, 'setListViewCtrlSubclass');
  RemoveListViewSubclass := GetProcAddress(DarkLibrary, 'removeListViewCtrlSubclass');
  OverrideSysColor := GetProcAddress(DarkLibrary, 'setSysColor');
  ThemeProperties := GetProcAddress(GetModuleHandle('uxtheme.dll'), 'GetThemeAppProperties');
  { Optional common-dialog exports. MSVC x86 can decorate stdcall exports. }
  NativeDialogWindow := GetProcAddress(DarkLibrary, 'setDarkWndNotifySafe');
  EraseBackgroundWindow := GetProcAddress(DarkLibrary, 'setWindowEraseBgSubclass');
  RemoveComboExSubclass := GetProcAddress(DarkLibrary, 'removeComboBoxExCtrlSubclass');
  { Resolve newer APIs only after the Windows 10 check and helper load.
    Keep the Win9x/older-NT executable import table unchanged. }
  FileDialogSetWindowSubclass :=
    GetProcAddress(GetModuleHandle('comctl32.dll'), 'SetWindowSubclass');
  if not Assigned(FileDialogSetWindowSubclass) then
    FileDialogSetWindowSubclass := GetProcAddress(GetModuleHandle('comctl32.dll'), PChar(410));
  FileDialogRemoveWindowSubclass :=
    GetProcAddress(GetModuleHandle('comctl32.dll'), 'RemoveWindowSubclass');
  if not Assigned(FileDialogRemoveWindowSubclass) then
    FileDialogRemoveWindowSubclass := GetProcAddress(GetModuleHandle('comctl32.dll'), PChar(412));
  FileDialogDefSubclassProc :=
    GetProcAddress(GetModuleHandle('comctl32.dll'), 'DefSubclassProc');
  if not Assigned(FileDialogDefSubclassProc) then
    FileDialogDefSubclassProc := GetProcAddress(GetModuleHandle('comctl32.dll'), PChar(413));
  FileDialogDrawTextW :=
    GetProcAddress(GetModuleHandle('user32.dll'), 'DrawTextW');
  FileDialogGetComboInfo :=
    GetProcAddress(GetModuleHandle('user32.dll'), 'GetComboBoxInfo');
  NativeCommonDialogHook := GetProcAddress(DarkLibrary, 'HookDlgProc');
  if not Assigned(NativeCommonDialogHook) then
    NativeCommonDialogHook := GetProcAddress(DarkLibrary, '_HookDlgProc@16');
  if not Assigned(NativeCommonDialogHook) then
    NativeCommonDialogHook := GetProcAddress(DarkLibrary, 'HookDlgProc@16');
  TaskDialogWindow := GetProcAddress(DarkLibrary, 'setDarkTaskDlg');
  NativeDarkTaskDialog := GetProcAddress(DarkLibrary, 'darkTaskDialogIndirect');
  if not (Assigned(Init) and Assigned(Supported) and Assigned(IsEnabled) and
    Assigned(ConfigureNative) and Assigned(Configure) and
    Assigned(Defaults) and Assigned(ExplorerTheme) and Assigned(ExperimentalTheme) and
    Assigned(TitleBar) and Assigned(ThemeName) and Assigned(DlgColor) and
    Assigned(CtrlColor) and Assigned(TextColor) and Assigned(DisabledColor) and
    Assigned(EdgeColor) and Assigned(CheckRadioSubclass) and
    Assigned(RemoveCheckRadioSubclass) and Assigned(ComboSubclass) and
    Assigned(RemoveComboSubclass) and Assigned(UpDownSubclass) and
    Assigned(RemoveUpDownSubclass) and Assigned(MenuBarSubclass) and
    Assigned(RemoveMenuBarSubclass)) then
  begin
    if OwnLibrary then FreeLibrary(DarkLibrary);
    DarkLibrary := 0;
    Exit;
  end;
  if Supported() and not PrivatePluginRenderer then
  begin
    FollowsSharedState := True;
    LegacyBackend := ThemeName() = nil;
    Active := IsEnabled();
    WasActive := Active;
    Exit;
  end;
  if not Supported() then Init;
  if not Supported() then Exit;
  { Configuration returns false if the native facilities are unavailable.
    Fall back to the same GDI helper; do not load a second module. }
  NativeBackendAllowed := not LegacyBackend;
  ReadHostDarkModeRequest;
  LastNativeRequest := RequestNativeBackend;
  LegacyBackend := not ConfigureNative(LastNativeRequest);
  Active := ReadDarkPreference;
  WasActive := Active;
  if Active then Configure(1) else Configure(3);
  UpdateDarkColors;
  { Keep the module loaded for process lifetime: control subclasses can outlive forms. }
end;

function RefreshDarkMode(BeforeBackendSwitch: TDarkModeRefreshProc): Boolean;
var
  NewActive, NewLegacyBackend, NewNativeRequest: Boolean;
begin
  Result := False;
  if DarkLibrary = 0 then Exit;
  if not Supported() then Exit;
  if FollowsSharedState then
  begin
    NewActive := IsEnabled();
    NewLegacyBackend := ThemeName() = nil;
    Result := (NewActive <> Active) or (NewLegacyBackend <> LegacyBackend);
    Active := NewActive;
    LegacyBackend := NewLegacyBackend;
    WasActive := WasActive or Active;
    Exit;
  end;
  ReadHostDarkModeRequest;
  NewNativeRequest := RequestNativeBackend;
  if NewNativeRequest <> LastNativeRequest then
  begin
    if Active then
    begin
      Active := False;
      Configure(3);
      UpdateDarkColors;
      if Assigned(BeforeBackendSwitch) then BeforeBackendSwitch;
    end;
    LastNativeRequest := NewNativeRequest;
    LegacyBackend := not ConfigureNative(LastNativeRequest);
    Result := True;
  end;
  NewActive := ReadDarkPreference;
  if (NewActive = Active) and not Result then Exit;
  Active := NewActive;
  WasActive := WasActive or Active;
  if Active then Configure(1) else Configure(3);
  UpdateDarkColors;
  Result := True;
end;

function DarkModeActive: Boolean;
begin
  Result := Active;
end;

function IsPlaylist(Control: TObject): Boolean;
begin
  Result := False;
  if Control is TComponent then
    Result := TComponent(Control).Name = 'lvPlaylist';
end;

function DarkModeListBackground(Control: TObject; DefaultColor: COLORREF): COLORREF;
begin
  Result := DefaultColor;
  if Active and IsPlaylist(Control) then Result := PlaylistBackgroundColor;
end;

function DarkModeSysColor(Index: Integer): COLORREF;
begin
  Result := GetSysColor(Index);
  if not Active then Exit;
  case Index of
    COLOR_WINDOW, COLOR_INFOBK: Result := CtrlColor();
    COLOR_BTNFACE, COLOR_MENU, COLOR_APPWORKSPACE,
    COLOR_ACTIVECAPTION, COLOR_INACTIVECAPTION: Result := DlgColor();
    COLOR_WINDOWTEXT, COLOR_BTNTEXT, COLOR_MENUTEXT, COLOR_INFOTEXT,
    COLOR_CAPTIONTEXT: Result := TextColor();
    COLOR_GRAYTEXT, COLOR_INACTIVECAPTIONTEXT: Result := DisabledColor();
    COLOR_BTNSHADOW, COLOR_WINDOWFRAME, COLOR_3DDKSHADOW,
    COLOR_ACTIVEBORDER, COLOR_INACTIVEBORDER: Result := EdgeColor();
    COLOR_BTNHIGHLIGHT, COLOR_3DLIGHT: Result := RGB(80, 80, 80);
    26: Result := RGB(100, 180, 255); { COLOR_HOTLIGHT; Delphi 5 compatibility }
  end;
end;

function DarkModeThemeClass: PWideChar;
begin
  Result := nil;
  if DarkModeNativeActive then Result := ThemeName();
end;

function DarkModeWindows11: Boolean;
begin
  InitializeDarkMode;
  { Win11-specific native-theme workarounds must not run in legacy tests. }
  Result := not LegacyBackend and (NativeWindowsBuild >= 21996);
end;

function LegacyMenuAvailable: Boolean;
begin
  Result := Active and LegacyBackend and Assigned(LegacyMenuGlyph);
end;

{ Delphi 5's NONCLIENTMETRICS predates the Vista padded-border field;
  XE8's record size can conversely be too large for NT5. Ask for the full
  structure first, then retry with exactly the pre-Vista size. Both
  versions share the same prefix containing lfMenuFont. }
function QueryLegacyMenuFont(var LogFont: TLogFont): Boolean;
type
  TMenuNonClientMetrics = record
    cbSize: UINT;
    iBorderWidth, iScrollWidth, iScrollHeight,
      iCaptionWidth, iCaptionHeight: Integer;
    lfCaptionFont: TLogFont;
    iSmCaptionWidth, iSmCaptionHeight: Integer;
    lfSmCaptionFont: TLogFont;
    iMenuWidth, iMenuHeight: Integer;
    lfMenuFont, lfStatusFont, lfMessageFont: TLogFont;
    iPaddedBorderWidth: Integer;
  end;
var M: TMenuNonClientMetrics;
begin
  FillChar(M, SizeOf(M), 0);
  M.cbSize := SizeOf(M);
  Result := SystemParametersInfo(SPI_GETNONCLIENTMETRICS, M.cbSize, @M, 0);
  if not Result then
  begin
    FillChar(M, SizeOf(M), 0);
    M.cbSize := SizeOf(M) - SizeOf(Integer);
    Result := SystemParametersInfo(SPI_GETNONCLIENTMETRICS, M.cbSize, @M, 0);
  end;
  if Result then
    Result := (M.lfMenuFont.lfFaceName[0] <> #0) and (M.lfMenuFont.lfHeight <> 0);
  if Result then LogFont := M.lfMenuFont;
end;

function LegacyMenuScale(DC: HDC; Pixels: Integer): Integer;
var DPI: Integer;
begin
  DPI := GetDeviceCaps(DC, LOGPIXELSX);
  if DPI <= 0 then DPI := 96;
  Result := MulDiv(Pixels, DPI, 96);
  if Result < 1 then Result := 1;
end;

procedure GetLegacyMenuMetrics(DC: HDC; ImageWidth, ImageHeight,
  TextHeight: Integer; var M: TLegacyMenuMetrics);
begin
  M.Padding := LegacyMenuScale(DC, 4);
  M.GlyphWidth := LegacyMenuScale(DC, 16);
  if M.GlyphWidth < GetSystemMetrics(SM_CXMENUCHECK) then
    M.GlyphWidth := GetSystemMetrics(SM_CXMENUCHECK);
  if M.GlyphWidth < ImageWidth then M.GlyphWidth := ImageWidth;
  M.GlyphHeight := LegacyMenuScale(DC, 16);
  if M.GlyphHeight < GetSystemMetrics(SM_CYMENUCHECK) then
    M.GlyphHeight := GetSystemMetrics(SM_CYMENUCHECK);
  if M.GlyphHeight < ImageHeight then M.GlyphHeight := ImageHeight;
  M.GutterWidth := M.GlyphWidth + 2 * M.Padding;
  M.ArrowWidth := LegacyMenuScale(DC, 14);
  if M.ArrowWidth < GetSystemMetrics(SM_CXMENUCHECK) then
    M.ArrowWidth := GetSystemMetrics(SM_CXMENUCHECK);
  M.RowHeight := M.GlyphHeight + LegacyMenuScale(DC, 4);
  if M.RowHeight < TextHeight + LegacyMenuScale(DC, 4) then
    M.RowHeight := TextHeight + LegacyMenuScale(DC, 4);
  if M.RowHeight < GetSystemMetrics(SM_CYMENU) then
    M.RowHeight := GetSystemMetrics(SM_CYMENU);
  M.SeparatorHeight := LegacyMenuScale(DC, 7);
end;

procedure FillMenuRect(DC: HDC; const Bounds: TRect; Color: COLORREF);
var Brush: HBRUSH;
begin
  if (Bounds.Right <= Bounds.Left) or (Bounds.Bottom <= Bounds.Top) then Exit;
  Brush := CreateSolidBrush(Color);
  if Brush = 0 then Exit;
  try
    FillRect(DC, Bounds, Brush);
  finally
    DeleteObject(Brush);
  end;
end;

procedure PaintLegacyMenuRow(DC: HDC; const Bounds: TRect;
  const M: TLegacyMenuMetrics; Selected, Enabled, Separator, RTL: Boolean;
  var GlyphRect, TextRect, ArrowRect: TRect; var Foreground, Background: COLORREF);
var Y: Integer; Line: TRect;
begin
  Background := DarkModeSysColor(COLOR_MENU);
  Foreground := DarkModeSysColor(COLOR_MENUTEXT);
  if not Enabled then Foreground := DarkModeSysColor(COLOR_GRAYTEXT);
  if Selected and not Separator then
  begin
    if Enabled then Background := RGB(64, 64, 64)
    else Background := RGB(48, 48, 48);
  end;
  FillMenuRect(DC, Bounds, Background);
  GlyphRect := Bounds;
  TextRect := Bounds;
  ArrowRect := Bounds;
  if RTL then
  begin
    GlyphRect.Left := Bounds.Right - M.GutterWidth;
    Inc(ArrowRect.Left, M.Padding);
    ArrowRect.Right := ArrowRect.Left + M.ArrowWidth;
    TextRect.Left := ArrowRect.Right + M.Padding;
    TextRect.Right := GlyphRect.Left - M.Padding;
  end
  else
  begin
    GlyphRect.Right := Bounds.Left + M.GutterWidth;
    Dec(ArrowRect.Right, M.Padding);
    ArrowRect.Left := ArrowRect.Right - M.ArrowWidth;
    TextRect.Left := GlyphRect.Right + M.Padding;
    TextRect.Right := ArrowRect.Left - M.Padding;
  end;
  if Separator then
  begin
    Y := Bounds.Top + (Bounds.Bottom - Bounds.Top) div 2;
    Line := Rect(TextRect.Left, Y, TextRect.Right, Y + LegacyMenuScale(DC, 1));
    FillMenuRect(DC, Line, RGB(64, 64, 64));
  end;
end;

procedure PaintLegacyMenuIconCheck(DC: HDC; const Bounds: TRect; Selected: Boolean);
var R: TRect; Color: COLORREF;
begin
  R := Bounds;
  InflateRect(R, -LegacyMenuScale(DC, 2), -LegacyMenuScale(DC, 1));
  if Selected then Color := RGB(112, 112, 112) else Color := RGB(88, 88, 88);
  FillMenuRect(DC, R, Color);
  InflateRect(R, -LegacyMenuScale(DC, 1), -LegacyMenuScale(DC, 1));
  if Selected then Color := RGB(80, 80, 80) else Color := RGB(56, 56, 56);
  FillMenuRect(DC, R, Color);
end;

function PaintLegacyMenuGlyph(DC: HDC; const Bounds: TRect;
  Kind: Integer; Foreground, Background: COLORREF): Boolean;
begin
  Result := False;
  if LegacyMenuAvailable then
    Result := LegacyMenuGlyph(DC, @Bounds, Kind, Foreground, Background);
end;

function LegacyPushButtonAvailable: Boolean;
begin
  Result := Active and Assigned(LegacyPushButton);
end;

function PaintLegacyPushButton(DC: HDC; const Bounds: TRect;
  State: Integer; ClipRect: PRect): Boolean;
begin
  Result := False;
  if LegacyPushButtonAvailable then
    Result := LegacyPushButton(DC, @Bounds, State, ClipRect);
end;

function PaintDarkPressedButton(DC: HDC; const Bounds: TRect;
  Checked, Hot: Boolean): Boolean;
var
  Brush: HBRUSH;
begin
  Result := False;
  if not Active or (DC = 0) then Exit;
  if (Bounds.Right <= Bounds.Left) or (Bounds.Bottom <= Bounds.Top) then Exit;
  if Hot then Brush := CreateSolidBrush(RGB(56, 56, 56))
  else Brush := CreateSolidBrush(RGB(64, 64, 64));
  if Brush <> 0 then
  try
    FillRect(DC, Bounds, Brush);
    Result := True;
  finally
    DeleteObject(Brush);
  end;
  if not Result then Exit;
  if Hot then Brush := CreateSolidBrush(DarkModeSysColor(COLOR_BTNSHADOW))
  else Brush := CreateSolidBrush(RGB(112, 112, 112));
  if Brush <> 0 then
  try
    Windows.FrameRect(DC, Bounds, Brush);
  finally
    DeleteObject(Brush);
  end;
end;

procedure AdjustDarkToolbarDraw(Wnd: HWND; Draw: PNMTBCustomDraw; var DrawResult: Longint);
const
  NoBackground = $00400000;
  UseDrawColors = $00800000;
begin
  if Draw = nil then Exit;
  if not Active or not DarkModeWindows11 then Exit;
  if (Draw^.nmcd.hdr.hwndFrom <> Wnd) or
    (Integer(Draw^.nmcd.hdr.code) <> NM_CUSTOMDRAW) or
    ((DrawResult and CDRF_SKIPDEFAULT) <> 0) then Exit;
  if Draw^.nmcd.dwDrawStage = CDDS_PREPAINT then
    DrawResult := DrawResult or CDRF_NOTIFYITEMDRAW
  else if (Draw^.nmcd.dwDrawStage = CDDS_ITEMPREPAINT) and
    ((Draw^.nmcd.uItemState and (CDIS_SELECTED or CDIS_CHECKED or CDIS_HOT)) <> 0) then
  begin
    if PaintDarkPressedButton(Draw^.nmcd.hdc, Draw^.nmcd.rc,
      (Draw^.nmcd.uItemState and CDIS_CHECKED) <> 0,
      (Draw^.nmcd.uItemState and (CDIS_HOT or CDIS_SELECTED or CDIS_CHECKED)) = CDIS_HOT) then
    begin
      Draw^.clrText := DarkModeSysColor(COLOR_BTNTEXT);
      if (Draw^.nmcd.uItemState and CDIS_DISABLED) <> 0 then
        Draw^.clrText := DarkModeSysColor(COLOR_GRAYTEXT);
      DrawResult := (DrawResult and not TBCDRF_HILITEHOTTRACK) or
        NoBackground or TBCDRF_NOEDGES or UseDrawColors;
    end;
  end;
end;

function IsControlType(Control: TObject; const Name: string): Boolean;
var
  C: TClass;
begin
  C := Control.ClassType;
  while C <> nil do
  begin
    if C.ClassName = Name then
    begin
      Result := True;
      Exit;
    end;
    C := C.ClassParent;
  end;
  Result := False;
end;

{ ComboLBox is a separate native window, not a VCL child control visited by
  ApplyDarkMode. Query it explicitly, including on each drop-down notification. }
procedure ApplyComboDropDownTheme(Wnd: HWND);
begin
  if (DarkLibrary = 0) or (Wnd = 0) or not WasActive then Exit;
  if not Supported() then Exit;
  { Register the separate popup HWND when it exists. }
  if Active then ComboSubclass(Wnd) else RemoveComboSubclass(Wnd);
end;

const
  TrackBarTooltipProperty = 'FSMP.TrackBarTooltip';
  TrackBarTooltipGuardID = $46534D54;

{ Buffer the original common-control painter, including its text and font.
  Do not draw the value ourselves or change the tooltip's tracking logic. }
function PaintBufferedTrackBarTooltip(Wnd: HWND): Boolean;
var
  Bounds: TRect;
  DC, MemDC: HDC;
  Bitmap: HBITMAP;
  OldBitmap: HGDIOBJ;
  PS: TPaintStruct;
begin
  Result := False;
  if not GetClientRect(Wnd, Bounds) then Exit;
  if (Bounds.Right <= 0) or (Bounds.Bottom <= 0) then Exit;
  DC := GetDC(Wnd);
  if DC = 0 then Exit;
  MemDC := CreateCompatibleDC(DC);
  Bitmap := CreateCompatibleBitmap(DC, Bounds.Right, Bounds.Bottom);
  ReleaseDC(Wnd, DC);
  try
    if (MemDC = 0) or (Bitmap = 0) then Exit;
    OldBitmap := SelectObject(MemDC, Bitmap);
    if OldBitmap = 0 then Exit;
    try
      { Allocate before BeginPaint, so failures retain the normal WM_PAINT. }
      DC := BeginPaint(Wnd, PS);
      try
        if DC <> 0 then
        begin
          FillRect(MemDC, Bounds, CtrlBrush());
          FileDialogDefSubclassProc(Wnd, WM_PRINTCLIENT, WPARAM(MemDC),
            $00000004); { PRF_CLIENT }
          BitBlt(DC, 0, 0, Bounds.Right, Bounds.Bottom, MemDC, 0, 0, SRCCOPY);
        end;
        Result := True;
      finally
        EndPaint(Wnd, PS);
      end;
    finally
      SelectObject(MemDC, OldBitmap);
    end;
  finally
    if Bitmap <> 0 then DeleteObject(Bitmap);
    if MemDC <> 0 then DeleteDC(MemDC);
  end;
end;

function TrackBarTooltipGuardProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM; ID, RefData: DWORD): Longint; stdcall;
begin
  if Msg = WM_NCDESTROY then
  begin
    RemoveProp(Wnd, TrackBarTooltipProperty);
    FileDialogRemoveWindowSubclass(Wnd, @TrackBarTooltipGuardProc, ID);
  end
  else if Active and LegacyBackend then
  begin
    if Msg = WM_ERASEBKGND then
    begin
      Result := 1;
      Exit;
    end;
    if (Msg = WM_PAINT) and (WParam = 0) then
      if PaintBufferedTrackBarTooltip(Wnd) then
      begin
        Result := 0;
        Exit;
      end;
  end;
  Result := FileDialogDefSubclassProc(Wnd, Msg, WParam, LParam);
end;

{ The automatic value tooltip belongs to the trackbar's native window,
  not to the VCL hint system or the control tree. }
procedure ApplyTrackBarTooltipTheme(Wnd: HWND);
const
  TBM_GETTOOLTIPS_ = $041E;
  TTM_SETTIPBKCOLOR_ = $0413;
  TTM_SETTIPTEXTCOLOR_ = $0414;
var
  Tip: HWND;
  UxModule: HMODULE;
  SetTipTheme: function(Wnd: HWND; SubAppName, SubIdList: PWideChar): HRESULT; stdcall;
  EmptyTheme: WideChar;
begin
  Tip := HWND(SendMessage(Wnd, TBM_GETTOOLTIPS_, 0, 0));
  if Tip = 0 then Exit;
  { Record only tooltips actually changed by FSMP; leave ordinary light
    mode and newly recreated light-mode trackbars untouched. }
  if Active then
  begin
    if GetProp(Tip, TrackBarTooltipProperty) <> 0 then Exit;
    if not SetProp(Tip, TrackBarTooltipProperty, 1) then Exit;
  end
  else if GetProp(Tip, TrackBarTooltipProperty) = 0 then Exit;

  if not LegacyBackend then
    ExperimentalTheme(Tip, 'DarkMode_Explorer')
  else
  begin
    { TTM_SETTIP*COLOR has no effect on a themed tooltip. Disable visual
      styles for this window only. There is no UxTheme on Windows 2000. }
    UxModule := GetModuleHandle('uxtheme.dll');
    if UxModule <> 0 then
    begin
      SetTipTheme := GetProcAddress(UxModule, 'SetWindowTheme');
      if Assigned(SetTipTheme) then
      begin
        EmptyTheme := #0;
        if Active then
          SetTipTheme(Tip, @EmptyTheme, @EmptyTheme)
        else
          SetTipTheme(Tip, nil, nil);
      end;
    end;
  end;

  { Also set the classic colors on the native backend in case visual
    styles are unavailable. DarkModeSysColor returns the system colors
    when dark mode is disabled. }
  SendMessage(Tip, TTM_SETTIPBKCOLOR_, DarkModeSysColor(COLOR_INFOBK), 0);
  SendMessage(Tip, TTM_SETTIPTEXTCOLOR_, DarkModeSysColor(COLOR_INFOTEXT), 0);
  if LegacyBackend and Assigned(FileDialogSetWindowSubclass) and
    Assigned(FileDialogRemoveWindowSubclass) and
    Assigned(FileDialogDefSubclassProc) then
  begin
    if Active then
      FileDialogSetWindowSubclass(Tip, @TrackBarTooltipGuardProc,
        TrackBarTooltipGuardID, 0)
    else
      FileDialogRemoveWindowSubclass(Tip, @TrackBarTooltipGuardProc,
        TrackBarTooltipGuardID);
  end;
  if not Active then RemoveProp(Tip, TrackBarTooltipProperty);
end;

procedure ApplyDarkMode(Control: TObject; Wnd: HWND);
var
  BackgroundColor: COLORREF;
begin
  if (DarkLibrary = 0) or (Wnd = 0) or not WasActive then Exit;
  if not Supported() then Exit;
  { Native additions are restricted to the windows that need them.
    All ordinary VCL controls below use the tested GDI renderer on every OS. }
  if IsControlType(Control, 'TCustomForm') then
  begin
    if not LegacyBackend then TitleBar(Wnd);
    { Legacy owner-drawn menu bars use the same explicit form registration.
      The HWND can receive its actual menu after the form is created. }
    if Active then MenuBarSubclass(Wnd) else RemoveMenuBarSubclass(Wnd);
    if Windows.GetMenu(Wnd) <> 0 then Windows.DrawMenuBar(Wnd);
  end
  else if not LegacyBackend and IsControlType(Control, 'TToolBar') then
    ExplorerTheme(Wnd);
  if IsControlType(Control, 'TCustomCheckBox') or
    IsControlType(Control, 'TRadioButton') then
  begin
    if Active and ((GetWindowLong(Wnd, GWL_STYLE) and $1000) = 0) then
      CheckRadioSubclass(Wnd)
    else
      RemoveCheckRadioSubclass(Wnd);
  end
  else if (IsControlType(Control, 'TButton') or
    IsControlType(Control, 'TCustomButton')) and
    not IsControlType(Control, 'TBitBtn') then
  begin
    { Only native text pushbuttons. Owner-drawn TBitBtn uses Themes instead.
      The DLL also verifies BS_PUSHBUTTON/BS_DEFPUSHBUTTON on every paint. }
    if Assigned(PushButtonSubclass) and Assigned(RemovePushButtonSubclass) then
    begin
      if Active then PushButtonSubclass(Wnd)
      else RemovePushButtonSubclass(Wnd);
    end;
  end
  else if IsControlType(Control, 'TCustomComboBox') then
  begin
    if Active then ComboSubclass(Wnd) else RemoveComboSubclass(Wnd);
  end
  else if IsControlType(Control, 'TTrackBar') then
    ApplyTrackBarTooltipTheme(Wnd)
  else if IsControlType(Control, 'TCustomUpDown') then
  begin
    if Active then UpDownSubclass(Wnd)
    else RemoveUpDownSubclass(Wnd);
  end
  else if IsControlType(Control, 'TCustomListView') then
  begin
    BackgroundColor := DarkModeListBackground(Control, DarkModeSysColor(COLOR_WINDOW));
    SendMessage(Wnd, $1024, 0, DarkModeSysColor(COLOR_WINDOWTEXT));
    SendMessage(Wnd, $1026, 0, BackgroundColor);
    SendMessage(Wnd, $1001, 0, BackgroundColor);
    { Reuse the same scoped native gridline rendering as the modern DLL. }
    if IsPlaylist(Control) and Assigned(ListViewSubclass) and
      Assigned(RemoveListViewSubclass) and Assigned(OverrideSysColor) then
    begin
      if Active then ListViewSubclass(Wnd) else RemoveListViewSubclass(Wnd);
    end;
  end;
  { Register scrollable VCL classes even if their scrollbars are currently
    hidden. Native geometry is queried at paint time; combo popup HWNDs
    are registered separately by the DLL. }
  if Assigned(LegacyScrollBar) and Assigned(RemoveLegacyScrollBar) then
  begin
    if Active then
    begin
      if ((GetWindowLong(Wnd, GWL_STYLE) and (WS_HSCROLL or WS_VSCROLL)) <> 0) or
        IsControlType(Control, 'TCustomListView') or
        IsControlType(Control, 'TCustomTreeView') or
        IsControlType(Control, 'TCustomListBox') or
        IsControlType(Control, 'TCustomEdit') or
        IsControlType(Control, 'TCustomGrid') or
        IsControlType(Control, 'TScrollingWinControl') or
        IsControlType(Control, 'TScrollBar') then
        LegacyScrollBar(Wnd, IsControlType(Control, 'TScrollBar'));
    end
    else RemoveLegacyScrollBar(Wnd);
  end;
  InvalidateRect(Wnd, nil, True);
end;

procedure RefreshDarkScrollBar(Wnd: HWND);
begin
  if not Active or (Wnd = 0) or not IsWindowVisible(Wnd) then Exit;
  if not (Assigned(LegacyScrollBar) and Assigned(RemoveLegacyScrollBar)) then Exit;
  { Let the native scrollbar perform its initial paint before the dark
    renderer takes over. Merely invalidating it during removal is not enough:
    reattaching immediately intercepts that pending native WM_PAINT. }
  RemoveLegacyScrollBar(Wnd);
  RedrawWindow(Wnd, nil, 0,
    RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_NOCHILDREN or RDW_UPDATENOW);
  if not Active or not IsWindow(Wnd) then Exit;
  LegacyScrollBar(Wnd, True);
  RedrawWindow(Wnd, nil, 0,
    RDW_INVALIDATE or RDW_FRAME or RDW_NOCHILDREN or RDW_UPDATENOW);
end;

{ Paint at the header's custom-draw boundary instead of replacing its window
  procedure. Unlike the library's generic header painter this preserves FSMP's
  image-list column icons, sort indicators, alignment and native hit testing. }
function DrawDarkHeader(Wnd: HWND; Draw: PNMCustomDraw; var DrawResult: Longint;
  ImageOverride: HIMAGELIST): Boolean;
type
  PHeaderPoints = ^THeaderPoints;
  THeaderPoints = array[0..0] of TPoint;
  THeaderItem = record
    Mask: UINT;
    Width: Integer;
    Text: PChar;
    Bitmap: HBITMAP;
    TextMax, Format: Integer;
    Data: LPARAM;
    Image, Order: Integer;
  end;
var
  Item: THeaderItem;
  Text: array[0..1023] of Char;
  R, TextRect: TRect;
  BkBrush, EdgeBrush: HBRUSH;
  SavedDC, IconWidth, IconHeight, X: Integer;
  Images: HIMAGELIST;
  Flags: UINT;
  Arrow: array[0..2] of TPoint;
  Pen: HPEN;
begin
  Result := False;
  if not Active or (Draw = nil) then Exit;
  { This header painter uses ordinary GDI, including on the legacy backend. }
  if not LegacyBackend and Assigned(ThemeProperties) then
    if (ThemeProperties() and 2) = 0 then Exit;
  if (Draw^.dwDrawStage <> CDDS_PREPAINT) and
    (Draw^.dwDrawStage <> CDDS_ITEMPREPAINT) then Exit;
  SavedDC := SaveDC(Draw^.hdc);
  if SavedDC = 0 then Exit;
  BkBrush := 0;
  EdgeBrush := 0;
  Pen := 0;
  try
    BkBrush := CreateSolidBrush(DarkModeSysColor(COLOR_BTNFACE));
    EdgeBrush := CreateSolidBrush(DarkModeSysColor(COLOR_BTNSHADOW));
    if Draw^.dwDrawStage = CDDS_PREPAINT then
    begin
      Windows.GetClientRect(Wnd, R);
      FillRect(Draw^.hdc, R, BkBrush);
      DrawResult := CDRF_NOTIFYITEMDRAW;
    end
    else
    begin
      R := Draw^.rc;
      if (Draw^.uItemState and (CDIS_HOT or CDIS_SELECTED)) <> 0 then
      begin
        DeleteObject(BkBrush);
        BkBrush := CreateSolidBrush(RGB(56, 56, 56));
      end;
      FillRect(Draw^.hdc, R, BkBrush);
      TextRect := R;
      InflateRect(TextRect, -6, 0);
      if (Draw^.uItemState and CDIS_SELECTED) <> 0 then
        OffsetRect(TextRect, 1, 1);
      FillChar(Item, SizeOf(Item), 0);
      Text[0] := #0;
      Item.Mask := $0002 or $0004 or $0020; { HDI_TEXT, HDI_FORMAT, HDI_IMAGE }
      Item.Text := Text;
      Item.TextMax := SizeOf(Text) div SizeOf(Char);
      {$IFDEF UNICODE}
      if SendMessage(Wnd, $120B, Draw^.dwItemSpec, Longint(@Item)) <> 0 then
      {$ELSE}
      if SendMessage(Wnd, $1203, Draw^.dwItemSpec, Longint(@Item)) <> 0 then
      {$ENDIF}
      begin
        Images := ImageOverride;
        if Images = 0 then
          Images := SendMessage(Wnd, $1209, 0, 0); { HDM_GETIMAGELIST }
        if ((Item.Format and $0800) <> 0) and (Item.Image >= 0) and
          (Images <> 0) and ImageList_GetIconSize(Images, IconWidth, IconHeight) then
        begin
          if (Item.Format and $1000) <> 0 then
          begin
            X := TextRect.Right - IconWidth;
            Dec(TextRect.Right, IconWidth + 4);
          end
          else
          begin
            X := TextRect.Left;
            Inc(TextRect.Left, IconWidth + 4);
          end;
          ImageList_Draw(Images, Item.Image, Draw^.hdc, X,
            R.Top + (R.Bottom - R.Top - IconHeight) div 2, ILD_TRANSPARENT);
        end;
        SetBkMode(Draw^.hdc, TRANSPARENT);
        if IsWindowEnabled(Wnd) and IsWindowEnabled(GetParent(Wnd)) then
          SetTextColor(Draw^.hdc, DarkModeSysColor(COLOR_BTNTEXT))
        else
          SetTextColor(Draw^.hdc, DarkModeSysColor(COLOR_GRAYTEXT));
        SelectObject(Draw^.hdc, SendMessage(Wnd, WM_GETFONT, 0, 0));
        Flags := DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX;
        case Item.Format and 3 of
          1: Flags := Flags or DT_RIGHT;
          2: Flags := Flags or DT_CENTER;
        end;
        if (Item.Format and ($0400 or $0200)) <> 0 then
        begin
          X := TextRect.Right - 4;
          Arrow[0] := Point(X - 3, R.Top + 3);
          Arrow[1] := Point(X + 3, R.Top + 3);
          Arrow[2] := Point(X, R.Top + 6);
          if (Item.Format and $0400) <> 0 then
          begin
            Arrow[0].Y := R.Top + 6;
            Arrow[1].Y := R.Top + 6;
            Arrow[2].Y := R.Top + 3;
          end;
          SelectObject(Draw^.hdc, EdgeBrush);
          Pen := CreatePen(PS_SOLID, 1, DarkModeSysColor(COLOR_BTNTEXT));
          SelectObject(Draw^.hdc, Pen);
          Windows.Polygon(Draw^.hdc, PHeaderPoints(@Arrow)^, 3);
          Dec(TextRect.Right, 12);
        end;
        DrawText(Draw^.hdc, Text, -1, TextRect, Flags);
      end;
      R.Left := R.Right - 1;
      FillRect(Draw^.hdc, R, EdgeBrush);
      DrawResult := CDRF_SKIPDEFAULT;
    end;
    Result := True;
  finally
    RestoreDC(Draw^.hdc, SavedDC);
    if BkBrush <> 0 then DeleteObject(BkBrush);
    if EdgeBrush <> 0 then DeleteObject(EdgeBrush);
    if Pen <> 0 then DeleteObject(Pen);
  end;
end;

{ Called from the header's own VCL window-procedure hook. Header custom-draw
  forwarding differs between common-control versions; painting here does not
  depend on the list view delivering those notifications to our WM_NOTIFY. }
function PaintDarkHeader(Wnd: HWND; DC: HDC; ImageOverride: HIMAGELIST): Boolean;
var
  Draw: TNMCustomDraw;
  DrawResult: Longint;
  I, Count, SavedDC: Integer;
  Client: TRect;
  Cursor: TPoint;
begin
  Result := False;
  if not Active or (Wnd = 0) or (DC = 0) then Exit;
  if not LegacyBackend and Assigned(ThemeProperties) then
    if (ThemeProperties() and 2) = 0 then Exit;
  SavedDC := SaveDC(DC);
  if SavedDC = 0 then Exit;
  try
    Windows.GetClientRect(Wnd, Client);
    IntersectClipRect(DC, Client.Left, Client.Top, Client.Right, Client.Bottom);
    FillChar(Draw, SizeOf(Draw), 0);
    Draw.hdc := DC;
    Draw.dwDrawStage := CDDS_PREPAINT;
    if not DrawDarkHeader(Wnd, @Draw, DrawResult, ImageOverride) then Exit;
    GetCursorPos(Cursor);
    ScreenToClient(Wnd, Cursor);
    Count := SendMessage(Wnd, $1200, 0, 0); { HDM_GETITEMCOUNT }
    Draw.dwDrawStage := CDDS_ITEMPREPAINT;
    for I := 0 to Count - 1 do
    begin
      Draw.dwItemSpec := I;
      Draw.uItemState := 0;
      if SendMessage(Wnd, $1207, I, Longint(@Draw.rc)) <> 0 then { HDM_GETITEMRECT }
      begin
        if PtInRect(Draw.rc, Cursor) then
        begin
          if (GetCapture = Wnd) and (GetKeyState(VK_LBUTTON) < 0) then
            Draw.uItemState := CDIS_SELECTED;
        end;
        DrawDarkHeader(Wnd, @Draw, DrawResult, ImageOverride);
      end;
    end;
    Result := True;
  finally
    RestoreDC(DC, SavedDC);
  end;
end;

end.
