unit Dyn_opl3emu;

interface

uses windows;

// const
//   External_library='opl3emu4v.dll';

type
  PLongint = ^Longint;
  PSmallInt = ^SmallInt;
  PByte = ^Byte;
  PWord = ^Word;
  PDWord = ^DWord;
  PDouble = ^Double;
  size_t = DWORD;

  opl3emu_data = integer; //Dummy !!

type
  Popl3emu_const_context = ^opl3emu_const_context;
  Popl3emu_context = ^opl3emu_context;
  Popl3emu_data = ^opl3emu_data;
  
  opl3emu_context = Popl3emu_data;
  opl3emu_const_context = Popl3emu_data;

var
  OPL3EMU_Handle: Thandle = 0;
  //Main handle

  opl3emu_create_context: function(instance_data: pointer): opl3emu_context; cdecl;

  opl3emu_free_context: procedure(context: opl3emu_context); cdecl;

  opl3emu_init: procedure(context: opl3emu_context; samplerate: integer); cdecl;

  opl3emu_writemididata: procedure(context: opl3emu_context; dwdata: DWORD); cdecl;

  opl3emu_getsample: procedure(context: opl3emu_context; samplem: pointer; len: integer); cdecl;

  opl3emu_boardreset: procedure(context: opl3emu_context); cdecl;

  opl3emu_playsysex: procedure(context: opl3emu_context; bufpos: pointer; len: DWORD); cdecl;

  opl3emu_setpatch_sbi: procedure(context: opl3emu_context; bankNum: byte; patchNum : byte; buf: pointer; len: DWORD); cdecl;

  opl3emu_setbank: procedure(context: opl3emu_context; banknum: integer); cdecl;

  opl3emu_getactivevoicecount: function(context: opl3emu_context): integer; cdecl;

  opl3emu_setvolume: procedure(context: opl3emu_context; volume_atten: WORD); cdecl;

  opl3emu_getpatch: function(context: opl3emu_context; channel: byte): byte; cdecl;

  opl3emu_usenukedopl3: procedure(context: opl3emu_context; value: boolean); cdecl;


  Function Load_OPL3EMU (const dllfilename : String) :boolean;

  Procedure Unload_OPL3EMU;

implementation

Function Load_OPL3EMU (const dllfilename : String) :boolean;
var
  oldmode:integer;
begin
 if OPL3EMU_Handle <> 0 then
  Result:= true {is it already there ?}
 else
  begin
  (*go & load the dll*)
    oldmode := SetErrorMode($8001);
   {$IFDEF UNICODE}
     OPL3EMU_Handle:= LoadLibraryW(PWideChar(dllfilename));
   {$ELSE}
     OPL3EMU_Handle:= LoadLibraryA(PansiChar(dllfilename));
   {$ENDIF}
     SetErrorMode(oldmode);
    if OPL3EMU_Handle <> 0 then
     begin {now we tie the functions to the VARs from above}

      @opl3emu_create_context := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_create_context'));
      @opl3emu_free_context := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_free_context'));
      @opl3emu_init := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_init'));
      @opl3emu_writemididata := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_writemididata'));
      @opl3emu_getsample := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_getsample'));
      @opl3emu_boardreset := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_boardreset'));
      @opl3emu_playsysex := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_playsysex'));
      @opl3emu_setpatch_sbi := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_setpatch_sbi'));
      @opl3emu_setbank := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_setbank'));
      @opl3emu_getactivevoicecount := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_getactivevoicecount'));
      @opl3emu_setvolume := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_setvolume'));
      @opl3emu_getpatch := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_getpatch'));
      @opl3emu_usenukedopl3 := GetProcAddress(OPL3EMU_Handle, PansiChar('opl3emu_usenukedopl3'));

      {now check if everything is linked in correctly}
   if (@opl3emu_create_context = nil) or
      (@opl3emu_free_context = nil) or
      (@opl3emu_init  = nil) or
      (@opl3emu_writemididata  = nil) or
      (@opl3emu_getsample  = nil) or
      (@opl3emu_playsysex  = nil) or
      (@opl3emu_setpatch_sbi  = nil) or
      (@opl3emu_setbank  = nil) or
      (@opl3emu_getactivevoicecount  = nil) or
      (@opl3emu_setvolume  = nil) or
      (@opl3emu_getpatch  = nil) or
      (@opl3emu_usenukedopl3  = nil) or 
      (@opl3emu_boardreset  = nil) then

      begin {if something went wrong during linking, free library & reset handle}
       FreeLibrary(OPL3EMU_Handle);
       OPL3EMU_Handle := 0;
      end;
     end;
    Result:= (OPL3EMU_Handle <> 0);
  end;
end;

Procedure Unload_OPL3EMU;
begin
 if OPL3EMU_Handle <> 0 then
  begin
   FreeLibrary(OPL3EMU_Handle);
  end;
 OPL3EMU_Handle:=0;
end;


end.

