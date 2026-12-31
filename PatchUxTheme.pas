unit PatchUxTheme;

interface

const  WM_THEMECHANGED = $031A;

procedure EnableThemesApp(running:boolean);
procedure DisableThemesApp(running:boolean);


implementation

uses
Controls,
Forms,
Messages,
UxTheme,
Themes,
Sysutils,
Windows;


type
  TJumpOfs = Integer;
  PPointer = ^Pointer;

  PXRedirCode = ^TXRedirCode;
  TXRedirCode = packed record
    Jump: Byte;
    Offset: TJumpOfs;
  end;

  PAbsoluteIndirectJmp = ^TAbsoluteIndirectJmp;
  TAbsoluteIndirectJmp = packed record
    OpCode: Word;
    Addr: PPointer;
  end;

var
 UseThemesBackup: TXRedirCode;

function GetActualAddr(Proc: Pointer): Pointer;
begin
  if Proc <> nil then
  begin
    if (Win32Platform = VER_PLATFORM_WIN32_NT) and (PAbsoluteIndirectJmp(Proc).OpCode = $25FF) then
      Result := PAbsoluteIndirectJmp(Proc).Addr^
    else
      Result := Proc;
  end
  else
    Result := nil;
end;


procedure HookProc(Proc, Dest: Pointer; var BackupCode: TXRedirCode);
var
  n: cardinal;
  Code: TXRedirCode;
begin
  Proc := GetActualAddr(Proc);
  Assert(Proc <> nil);
  if ReadProcessMemory(GetCurrentProcess, Proc, @BackupCode, SizeOf(BackupCode), n) then
  begin
    Code.Jump := $E9;
    Code.Offset := PAnsiChar(Dest) - PAnsiChar(Proc) - SizeOf(Code);
    WriteProcessMemory(GetCurrentProcess, Proc, @Code, SizeOf(Code), n);
  end;
end;

procedure UnhookProc(Proc: Pointer; var BackupCode: TXRedirCode);
var
 n: cardinal;
begin
  if (BackupCode.Jump <> 0) and (Proc <> nil) then
  begin
    Proc := GetActualAddr(Proc);
    Assert(Proc <> nil);
    WriteProcessMemory(GetCurrentProcess, Proc, @BackupCode, SizeOf(BackupCode), n);
    BackupCode.Jump := 0;
  end;
end;

function UseThemesH:Boolean;
Var
 Flag : DWORD;
begin
  Flag:=GetThemeAppProperties;
  if ( (@IsAppThemed<>nil) and (@IsThemeActive<>nil) ) then
    Result := IsAppThemed and IsThemeActive and ((Flag and STAP_ALLOW_CONTROLS)<>0)
  else
    Result := False;
end;

procedure HookUseThemes;
begin
if ((Win32MajorVersion > 5) or ((Win32MajorVersion = 5) and (Win32MinorVersion >= 1))) then
  HookProc(@UxTheme.UseThemes, @UseThemesH, UseThemesBackup);
end;

procedure UnHookUseThemes;
begin
if ((Win32MajorVersion > 5) or ((Win32MajorVersion = 5) and (Win32MinorVersion >= 1))) then
  UnhookProc(@UxTheme.UseThemes, UseThemesBackup);
end;


Procedure DisableThemesApp(running:boolean);
begin
  SetThemeAppProperties(STAP_ALLOW_NONCLIENT);
  // ThemeServices.UpdateThemes;
 if running then
 begin
  //PostMessage(frmInst.Handle,CM_RECREATEWND,0,0);
  //PostMessage(frmScale.Handle,CM_RECREATEWND,0,0);
  //PostMessage(txtform.Handle,CM_RECREATEWND,0,0);
  PostMessage(Application.MainForm.Handle,CM_RECREATEWND,0,0);
 end;
  ThemeServices.UpdateThemes;
  PostMessage(Application.Handle,WM_THEMECHANGED,666,0);
end;

Procedure EnableThemesApp(running:boolean);
begin
  SetThemeAppProperties(STAP_ALLOW_NONCLIENT or STAP_ALLOW_CONTROLS or STAP_ALLOW_WEBCONTENT);
  // ThemeServices.UpdateThemes;
 if running then
 begin
  //PostMessage(frmInst.Handle,CM_RECREATEWND,0,0);
  //PostMessage(frmScale.Handle,CM_RECREATEWND,0,0);
  //PostMessage(txtform.Handle,CM_RECREATEWND,0,0);
  PostMessage(Application.MainForm.Handle,CM_RECREATEWND,0,0);
 end;
  ThemeServices.UpdateThemes;
  PostMessage(Application.Handle,WM_THEMECHANGED,666,0);
end;

initialization
InitThemeLibrary;
 HookUseThemes;
finalization
 UnHookUseThemes;
end.

