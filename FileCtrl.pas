
{*******************************************************}
{                                                       }
{       Borland Delphi Visual Component Library         }
{                                                       }
{       Copyright (c) 1995,99 Inprise Corporation       }
{                                                       }
{*******************************************************}

unit FileCtrl;

{$R-,T-,H+,X+}

interface

uses Windows, Messages, SysUtils, Classes, Controls, Graphics, Forms, StdCtrls;

type
  TFileAttr = (ftReadOnly, ftHidden, ftSystem, ftVolumeID, ftDirectory,
    ftArchive, ftNormal);
  TFileType = set of TFileAttr;

  TDriveType = (dtUnknown, dtNoDrive, dtFloppy, dtFixed, dtNetwork, dtCDROM,
    dtRAM);

  { TFileListBox }

  TFileListBox = class(TCustomListBox)
  private
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    function GetDrive: char;
    function GetFileName: string;
    function IsMaskStored: Boolean;
    procedure SetDrive(Value: char);
    procedure SetFileEdit(Value: TEdit);
    procedure SetDirectory(const NewDirectory: string);
    procedure SetFileType(NewFileType: TFileType);
    procedure SetMask(const NewMask: string);
    procedure SetFileName(const NewFile: string);
    procedure SetShowGlyphs(Value: Boolean);
    procedure ResetItemHeight;
  protected
    FDirectory: string;
    FMask: string;
    FFileType: TFileType;
    FFileEdit: TEdit;
    // FDirList: TDirectoryListBox;
    // FFilterCombo: TFilterComboBox;
    UnknownBMP: TBitmap;
    FOnChange: TNotifyEvent;
    FLastSel: Integer;
    FShowGlyphs: Boolean;
    procedure CreateWnd; override;
    procedure ReadBitmaps; virtual;
    procedure Click; override;
    procedure Change; virtual;
    procedure ReadFileNames; virtual;
    procedure DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    function GetFilePath: string; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Update; reintroduce;
    procedure ApplyFilePath(const EditText: string); virtual;
    property Drive: char read GetDrive write SetDrive;
    property Directory: string read FDirectory write ApplyFilePath;
    property FileName: string read GetFilePath write ApplyFilePath;
  published
    property Align;
    property Anchors;
    property Color;
    property Constraints;
    property Ctl3D;
    property DragCursor;
    property DragMode;
    property Enabled;
    property ExtendedSelect;
    property FileEdit: TEdit read FFileEdit write SetFileEdit;
    property FileType: TFileType read FFileType write SetFileType default [ftNormal];
    property Font;
    property ImeMode;
    property ImeName;
    property IntegralHeight;
    property ItemHeight;
    property Mask: string read FMask write SetMask stored IsMaskStored;
    property MultiSelect;
    property ParentColor;
    property ParentCtl3D;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ShowGlyphs: Boolean read FShowGlyphs write SetShowGlyphs default False;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnClick;
    property OnContextPopup;
    property OnDblClick;
    property OnDragDrop;
    property OnDragOver;
    property OnEndDrag;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
    property OnKeyPress;
    property OnKeyUp;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnStartDrag;
  end;

  TTextCase = (tcLowerCase, tcUpperCase);

procedure ProcessPath(const EditText: string; var Drive: Char;
  var DirPart: string; var FilePart: string);

const
  WNTYPE_DRIVE = 1; { from WINNET.H, WFW 3.1 SDK }
  SelectDirectoryCustomChkResult: Integer = 0;

type
  TSelectDirOpt = (sdAllowCreate, sdPerformCreate, sdPrompt);
  TSelectDirOpts = set of TSelectDirOpt;

function SelectDirectory(const Caption: string; const Root: WideString; const Initialdir: string; out Directory: string; Customchkbox: boolean = false): Boolean;
function DirectoryExists(const Name: string): Boolean;

implementation

uses FSMPDarkMode,
  shlobj, activex;

{$R FileCtrl}

var
  SelectDirectoryInitialized: Integer = 0;

function SlashSep(const Path, S: string): string;
begin
  if AnsiLastChar(Path)^ <> '\' then
    Result := Path + '\' + S
  else
    Result := Path + S;
end;

{ TDriveComboBox }

procedure CutFirstDirectory(var S: TFileName);
var
  Root: Boolean;
  P: Integer;
begin
  if S = '\' then
    S := ''
  else
  begin
    if S[1] = '\' then
    begin
      Root := True;
      Delete(S, 1, 1);
    end
    else
      Root := False;
    if S[1] = '.' then
      Delete(S, 1, 4);
    P := AnsiPos('\', S);
    if P <> 0 then
    begin
      Delete(S, 1, P);
      S := '...\' + S;
    end
    else
      S := '';
    if Root then
      S := '\' + S;
  end;
end;

procedure ProcessPath(const EditText: string; var Drive: Char;
  var DirPart: string; var FilePart: string);
var
  SaveDir, Root: string;
begin
  GetDir(0, SaveDir);
  Drive := SaveDir[1];
  DirPart := EditText;
  if (DirPart[1] = '[') and (AnsiLastChar(DirPart)^ = ']') then
    DirPart := Copy(DirPart, 2, Length(DirPart) - 2)
  else
  begin
    Root := ExtractFileDrive(DirPart);
    if Length(Root) = 0 then
      Root := ExtractFileDrive(SaveDir)
    else
      Delete(DirPart, 1, Length(Root));
    if (Length(Root) >= 2) and (Root[2] = ':') then
      Drive := Root[1]
    else
      Drive := #0;
  end;

  try
    if DirectoryExists(Root) then
      ChDir(Root);
    FilePart := ExtractFileName(DirPart);
    if Length(DirPart) = (Length(FilePart) + 1) then
      DirPart := '\'
    else if Length(DirPart) > Length(FilePart) then
      SetLength(DirPart, Length(DirPart) - Length(FilePart) - 1)
    else
    begin
      GetDir(0, DirPart);
      Delete(DirPart, 1, Length(ExtractFileDrive(DirPart)));
      if Length(DirPart) = 0 then
        DirPart := '\';
    end;
    if Length(DirPart) > 0 then
      ChDir(DirPart); {first go to our new directory}
    if (Length(FilePart) > 0) and not
      (((Pos('*', FilePart) > 0) or (Pos('?', FilePart) > 0)) or
      FileExists(FilePart)) then
    begin
      ChDir(FilePart);
      if Length(DirPart) = 1 then
        DirPart := '\' + FilePart
      else
        DirPart := DirPart + '\' + FilePart;
      FilePart := '';
    end;
    if Drive = #0 then
      DirPart := Root + DirPart;
  finally
    if DirectoryExists(SaveDir) then
      ChDir(SaveDir); { restore original directory }
  end;
end;

function GetItemHeight(Font: TFont): Integer;
var
  DC: HDC;
  SaveFont: HFont;
  Metrics: TTextMetric;
begin
  DC := GetDC(0);
  SaveFont := SelectObject(DC, Font.Handle);
  GetTextMetrics(DC, Metrics);
  SelectObject(DC, SaveFont);
  ReleaseDC(0, DC);
  Result := Metrics.tmHeight;
end;

{ TFileListBox }

const
  DefaultMask = '*.*';

constructor TFileListBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Width := 145;
  {  IntegralHeight := True; }
  FFileType := [ftNormal]; { show only normal files by default }
  GetDir(0, FDirectory); { initially use current dir on default drive }

  FMask := DefaultMask; { default file mask is all }
  MultiSelect := False; { default is not multi-select }
  FLastSel := -1;
  ReadBitmaps;
  Sorted := True;
  Style := lbOwnerDrawFixed;
  ResetItemHeight;
end;

destructor TFileListBox.Destroy;
begin
  // ExeBMP.Free;
 //  DirBMP.Free;
  UnknownBMP.Free;
  inherited Destroy;
end;

procedure TFileListBox.Update;
begin
  ReadFileNames;
end;

procedure TFileListBox.CreateWnd;
begin
  inherited CreateWnd;
  ReadFileNames;
end;

function TFileListBox.IsMaskStored: Boolean;
begin
  Result := DefaultMask <> FMask;
end;

function TFileListBox.GetDrive: char;
begin
  Result := FDirectory[1];
end;

procedure TFileListBox.ReadBitmaps;
begin
  // ExeBMP := TBitmap.Create;
 //  ExeBMP.Handle := LoadBitmap(HInstance, 'UNKNOWNFILE');
 //  DirBMP := TBitmap.Create;
 //  DirBMP.Handle := LoadBitmap(HInstance, 'UNKNOWNFILE');
  UnknownBMP := TBitmap.Create;
  UnknownBMP.Handle := LoadBitmap(HInstance, 'UNKNOWNFILE');
end;

procedure TFileListBox.ReadFileNames;
var
  AttrIndex: TFileAttr;
  I: Integer;
  FileExt: string;
  MaskPtr: PChar;
  Ptr: PChar;
  AttrWord: Word;
  FileInfo: TSearchRec;
  SaveCursor: TCursor;
  Glyph: TBitmap;
const
  Attributes: array[TFileAttr] of Word = (faReadOnly, faHidden, faSysFile,
    faVolumeID, faDirectory, faArchive, 0);
begin
  { if no handle allocated yet, this call will force
    one to be allocated incorrectly (i.e. at the wrong time.
    In due time, one will be allocated appropriately.  }
  AttrWord := DDL_READWRITE;
  if HandleAllocated then
  begin
    { Set attribute flags based on values in FileType }
    for AttrIndex := ftReadOnly to ftArchive do
      if AttrIndex in FileType then
        AttrWord := AttrWord or Attributes[AttrIndex];

    ChDir(FDirectory); { go to the directory we want }
    Clear; { clear the list }

    I := 0;
    SaveCursor := Screen.Cursor;
    try
      MaskPtr := PChar(FMask);
      while MaskPtr <> nil do
      begin
        Ptr := StrScan(MaskPtr, ';');
        if Ptr <> nil then
          Ptr^ := #0;
        if FindFirst(MaskPtr, AttrWord, FileInfo) = 0 then
        begin
          repeat { exclude normal files if ftNormal not set }
            if (ftNormal in FileType) or (FileInfo.Attr and AttrWord <> 0) then
              if FileInfo.Attr and faDirectory <> 0 then
              begin
                I := Items.Add(Format('[%s]', [FileInfo.Name]));
                //  if ShowGlyphs then
               //   Items.Objects[I] := UnknownBMP;
              end
              else
              begin
                FileExt := AnsiLowerCase(ExtractFileExt(FileInfo.Name));
                Glyph := UnknownBMP;
                // if (FileExt = '.exe') or (FileExt = '.com') or
                //   (FileExt = '.bat') or (FileExt = '.pif') then
                //   Glyph := ExeBMP;
                I := Items.AddObject(FileInfo.Name, Glyph);
              end;
            if I = 100 then
              Screen.Cursor := crHourGlass;
          until FindNext(FileInfo) <> 0;
          FindClose(FileInfo);
        end;
        if Ptr <> nil then
        begin
          Ptr^ := ';';
          Inc(Ptr);
        end;
        MaskPtr := Ptr;
      end;
    finally
      Screen.Cursor := SaveCursor;
    end;
    Change;
  end;
end;

procedure TFileListBox.Click;
begin
  inherited Click;
  if FLastSel <> ItemIndex then
    Change;
end;

procedure TFileListBox.Change;
begin
  FLastSel := ItemIndex;
  if FFileEdit <> nil then
  begin
    if Length(GetFileName) = 0 then
      FileEdit.Text := Mask
    else
      FileEdit.Text := GetFileName;
    FileEdit.SelectAll;
  end;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TFileListBox.SetShowGlyphs(Value: Boolean);
begin
  if FShowGlyphs <> Value then
  begin
    FShowGlyphs := Value;
    if (FShowGlyphs = True) and (ItemHeight < (UnknownBMP.Height + 1)) then
      ResetItemHeight;
    Invalidate;
  end;
end;

function TFileListBox.GetFileName: string;
var
  idx: Integer;
begin
  { if multi-select is turned on, then using ItemIndex
    returns a bogus value if nothing is selected   }
  idx := ItemIndex;
  if (idx < 0) or (Items.Count = 0) or (Selected[idx] = FALSE) then
    Result := ''
  else
    Result := Items[idx];
end;

procedure TFileListBox.SetFileName(const NewFile: string);
begin
  if AnsiCompareFileName(NewFile, GetFileName) <> 0 then
  begin
    ItemIndex := SendMessage(Handle, LB_FindStringExact, 0, Lparam(PChar(NewFile)));
    Change;
  end;
end;

procedure TFileListBox.SetFileEdit(Value: TEdit);
begin
  FFileEdit := Value;
  if FFileEdit <> nil then
  begin
    FFileEdit.FreeNotification(Self);
    if GetFileName <> '' then
      FFileEdit.Text := GetFileName
    else
      FFileEdit.Text := Mask;
  end;
end;

procedure TFileListBox.DrawItem(Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
var
  Bitmap: TBitmap;
  offset: Integer;
begin
  with Canvas do
  begin
    FillRect(Rect);
    offset := 2;
    if ShowGlyphs then
    begin
      Bitmap := TBitmap(Items.Objects[Index]);
      if Assigned(Bitmap) then
      begin
        BrushCopy(Bounds(Rect.Left + 2,
          (Rect.Top + Rect.Bottom - Bitmap.Height) div 2,
          Bitmap.Width, Bitmap.Height),
          Bitmap, Bounds(0, 0, Bitmap.Width, Bitmap.Height),
          Bitmap.Canvas.Pixels[0, Bitmap.Height - 1]);
        offset := Bitmap.width + 6;
      end;
    end;
    TextOut(Rect.Left + offset, Rect.Top, Items[Index])
  end;
end;

procedure TFileListBox.SetDrive(Value: char);
begin
  if (UpCase(Value) <> UpCase(FDirectory[1])) then
    ApplyFilePath(Format('%s:', [Value]));
end;

procedure TFileListBox.SetDirectory(const NewDirectory: string);
begin
  if AnsiCompareFileName(NewDirectory, FDirectory) <> 0 then
  begin
    { go to old directory first, in case not complete pathname
      and curdir changed - probably not necessary }
    if DirectoryExists(FDirectory) then
      ChDir(FDirectory);
    ChDir(NewDirectory); { exception raised if invalid dir }
    GetDir(0, FDirectory); { store correct directory name }
    ReadFileNames;
  end;
end;

procedure TFileListBox.SetFileType(NewFileType: TFileType);
begin
  if NewFileType <> FFileType then
  begin
    FFileType := NewFileType;
    ReadFileNames;
  end;
end;

procedure TFileListBox.SetMask(const NewMask: string);
begin
  if FMask <> NewMask then
  begin
    FMask := NewMask;
    ReadFileNames;
  end;
end;

procedure TFileListBox.CMFontChanged(var Message: TMessage);
begin
  inherited;
  ResetItemHeight;
end;

procedure TFileListBox.ResetItemHeight;
var
  nuHeight: Integer;
begin
  nuHeight := GetItemHeight(Font);
  if (FShowGlyphs = True) and (nuHeight < (UnknownBMP.Height + 1)) then
    nuHeight := UnknownBMP.Height + 1;
  ItemHeight := nuHeight;
end;

procedure TFileListBox.ApplyFilePath(const EditText: string);
var
  DirPart: string;
  FilePart: string;
  NewDrive: Char;
begin
  if AnsiCompareFileName(FileName, EditText) = 0 then Exit;
  if Length(EditText) = 0 then Exit;
  ProcessPath(EditText, NewDrive, DirPart, FilePart);
  if NewDrive <> #0 then
    SetDirectory(Format('%s:%s', [NewDrive, DirPart]))
  else
    SetDirectory(DirPart);
  if (Pos('*', FilePart) > 0) or (Pos('?', FilePart) > 0) then
    SetMask(FilePart)
  else if Length(FilePart) > 0 then
  begin
    SetFileName(FilePart);
    if FileExists(FilePart) then
    begin
      if GetFileName = '' then
      begin
        SetMask(FilePart);
        SetFileName(FilePart);
      end;
    end
    else
      // raise EInvalidOperation.CreateFmt(SInvalidFileName, [EditText]);
  end;
end;

function TFileListBox.GetFilePath: string;
begin
  Result := '';
  if GetFileName <> '' then
    Result := SlashSep(FDirectory, GetFileName);
end;

procedure TFileListBox.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) then
  begin
    if (AComponent = FFileEdit) then FFileEdit := nil;

  end;
end;

function BrowseCallbackProc(wnd: HWND; uMsg: UINT; lParam, lpData: LPARAM): integer; stdcall;
begin
  if (uMsg = BFFM_INITIALIZED) then
  begin
    PostMessage(wnd, BFFM_SETSELECTION, wparam(TRUE), lpData);
    ApplyDarkCommonDialog(wnd);
  end;

  if (SelectDirectoryInitialized < 3) and (uMsg = BFFM_SELCHANGED) then
  begin
    Inc(SelectDirectoryInitialized);
    PostMessage(wnd, BFFM_SETSELECTION, integer(TRUE), lpData);
  end;

  Result := 0;
end;

function BrowseCallbackProc2(wnd: HWND; uMsg: UINT; lParam, lpData: LPARAM): integer; stdcall;
var
  fhandle: HFONT;
const
  chkbox1hwnd: HWND = 0;
  chkbox2hwnd: HWND = 0;
begin
  if (uMsg = BFFM_INITIALIZED) then
  begin
    if Win32Platform = VER_PLATFORM_WIN32_NT then
    begin
      chkbox2hwnd := CreateWindowEx(0, 'BUTTON', 'Add original path as Meta event', WS_CHILD or WS_VISIBLE or BS_AUTOCHECKBOX or WS_TABSTOP or WS_GROUP, 15, 30, 170, 20, wnd, 0, Hinstance, nil);
      SendMessage(chkbox2hwnd, BM_SETCHECK, BST_CHECKED, 0);
      chkbox1hwnd := CreateWindowEx(0, 'BUTTON', 'Export solos only', WS_CHILD or WS_VISIBLE or BS_AUTOCHECKBOX or WS_TABSTOP or WS_GROUP, 192, 30, 100, 20, wnd, 0, Hinstance, nil);
    end
    else
    begin
      chkbox2hwnd := CreateWindowEx(0, 'BUTTON', 'Add original path as Meta event', WS_CHILD or WS_VISIBLE or BS_AUTOCHECKBOX or WS_TABSTOP or WS_GROUP, 12, 24, 170, 20, wnd, 0, Hinstance, nil);
      SendMessage(chkbox2hwnd, BM_SETCHECK, BST_CHECKED, 0);
      chkbox1hwnd := CreateWindowEx(0, 'BUTTON', 'Export solos only', WS_CHILD or WS_VISIBLE or BS_AUTOCHECKBOX or WS_TABSTOP or WS_GROUP, 192, 24, 100, 20, wnd, 0, Hinstance, nil);
    end;

    fhandle := SendMessage(wnd, WM_GETFONT, 0, 0);
    SendMessage(chkbox1hwnd, WM_SETFONT, Wparam(fhandle), $7FFFFFFF);
    SendMessage(chkbox2hwnd, WM_SETFONT, Wparam(fhandle), $7FFFFFFF);

    PostMessage(wnd, BFFM_SETSELECTION, wparam(TRUE), lpData);
    ApplyDarkCommonDialog(wnd);
  end;

  if (SelectDirectoryInitialized < 3) and (uMsg = BFFM_SELCHANGED) then
  begin
    Inc(SelectDirectoryInitialized);
    PostMessage(wnd, BFFM_SETSELECTION, integer(TRUE), lpData);

  end;

  if (uMsg = BFFM_SELCHANGED) then
  begin
    SelectDirectoryCustomChkResult := SendMessage(chkbox1hwnd, BM_GETCHECK, 0, 0);
    SelectDirectoryCustomChkResult := SelectDirectoryCustomChkResult or (SendMessage(chkbox2hwnd, BM_GETCHECK, 0, 0) shl 1);
  end;

  Result := 0;
end;

function SelectDirectory(const Caption: string; const Root: WideString; const Initialdir: string; out Directory: string; Customchkbox: boolean = false): Boolean;
const
  BIF_EDITBOX = $00000010;
  BIF_NEWDIALOGSTYLE = $00000040;
  BIF_UAHINT = $00000100;

var
  WindowList: Pointer;
  BrowseInfo: TBrowseInfo;
  Buffer: PChar;
  RootItemIDList, ItemIDList: PItemIDList;
  ShellMalloc: IMalloc;
  IDesktopFolder: IShellFolder;
  Eaten, Flags: LongWord;

begin
  try
    SelectDirectoryInitialized := 0;
    SelectDirectoryCustomChkResult := 0;
    Result := False;
    Directory := '';
    FillChar(BrowseInfo, SizeOf(BrowseInfo), 0);
    if (ShGetMalloc(ShellMalloc) = S_OK) and (ShellMalloc <> nil) then
    begin
      Buffer := ShellMalloc.Alloc(MAX_PATH);
      try
        RootItemIDList := nil;
        if Root <> '' then
        begin
          SHGetDesktopFolder(IDesktopFolder);
          IDesktopFolder.ParseDisplayName(Application.Handle, nil,
            POleStr(Root), Eaten, RootItemIDList, Flags);
        end;
        with BrowseInfo do
        begin
          if Customchkbox then
            lpfn := @BrowseCallbackProc2
          else
            lpfn := @BrowseCallbackProc;

          if Initialdir <> '' then
            lParam := Windows.Lparam(pchar(Initialdir))
          else
            lParam := 0;
          hwndOwner := Application.Handle;
          pidlRoot := RootItemIDList;
          pszDisplayName := Buffer;
          lpszTitle := PChar(Caption);
          ulFlags := BIF_RETURNONLYFSDIRS or BIF_DONTGOBELOWDOMAIN or BIF_NEWDIALOGSTYLE or BIF_EDITBOX;
        end;
        WindowList := DisableTaskWindows(0);
        try
          ItemIDList := ShBrowseForFolder(BrowseInfo);
        finally
          EnableTaskWindows(WindowList);
        end;
        Result := ItemIDList <> nil;
        if Result then
        begin
          ShGetPathFromIDList(ItemIDList, Buffer);
          ShellMalloc.Free(ItemIDList);
          Directory := Buffer;
          if Directory[length(Directory)] <> '\' then
            Directory := Directory + '\';
        end;
      finally
        ShellMalloc.Free(Buffer);
      end;
    end;
  except
    on E: Exception do
    begin
      FSMPMessageBox(application.handle, pchar('An Error happened invoking ShBrowseForFolder: ' + #13#10 + E.Message), 'Midi Player', Mb_ok or MB_ICONERROR);
      Result := false;
    end;
  end;
end;

function DirectoryExists(const Name: string): Boolean;
var
  Code: Integer;
begin
  Code := GetFileAttributes(PChar(Name));
  Result := (Code <> -1) and (FILE_ATTRIBUTE_DIRECTORY and Code <> 0);
end;

end.

