unit uPlugin;

interface

uses
  Windows, Messages, Classes, DVstUtils, DAEffect, DAEffectX, DAudioEffect,
  DAudioEffectX, DVstTemplate, Forms, Controls, Math, DDspUtils, Sysutils,
  unitMidiGlobals, mmsystem, graphics;

const
  SHORTBUFFERCOUNT = 512;
  LONGBUFFERCOUNT = 512;
  //EVBUFFERCOUNT = 2048;

  WM_MIDIMSG = WM_APP + 668;
  WM_UPDATECONTROLS = WM_APP + 669;


type

  TShortMidiEvent = record
    dwDeltaTime: DWORD; { Ticks since last event }
    dwStreamID: DWORD; { Reserved; must be zero }
    dwEvent: DWORD; { Event type and parameters }
  end;

  TLongMidiEvent = record
    dwDeltaTime: DWORD; { Ticks since last event }
    dwStreamID: DWORD; { Reserved; must be zero }
    dwEvent: DWORD; { Event type and parameters }
    dwParams: array[0..511] of byte; { Parameters if this is a long event }
  end;

  TMidiOutPort = class(TObject)
  private
    fRealTimeFakeCounter: DWORD;
    fPortNum: DWORD;
    fEventCounter: integer;
    fEvents: array[0..SHORTBUFFERCOUNT - 1] of array of TShortMidiEvent;
    fHeaders: array[0..SHORTBUFFERCOUNT - 1] of TMidiHdr;
    fLongEvents: array[0..LONGBUFFERCOUNT - 1] of TLongMidiEvent;
    fLongHeaders: array[0..LONGBUFFERCOUNT - 1] of TMidiHdr;
    fHeaderPointer: integer;
    fLongHeaderPointer: integer;
  public
    Notes: TMyBits;
    MidiPort: Integer;
    ChanMask: Integer;
    CustomChanMask: Integer;
    Delay: integer;
    Volume: Single;
    UseRealtime: Boolean;
    StreamTime: DWORD;
    Handle: HMidiStrm;
    constructor Create;
    destructor Destroy; override;
    function Init(portnum, timediv, tempo: DWORD; realtime: boolean): DWORD;
    procedure Reset(resettype: byte = 0);
    procedure Close;
    function GetTime: DWORD;
    function GetPortNum: DWORD;
    procedure EnqueueShortMsg(msg: DWORD; deltaTime: DWORD);
    procedure OutShortMsgs;
    procedure OutSysExMsg(sysEx: Pansichar; size, deltaTime: DWORD);
    procedure TidyBuffers;
    procedure SetEventCount(count: Integer);
    function GetEventCount: integer;
  end;

  APlugin = class(TVSTTemplate)
  private
    ChunkData: TmemoryStream;
  public
    //  OPL3LibVersion: string;
    RenderCritSect: RTL_CRITICAL_SECTION;
    hasChanged: boolean;
    justAdjust: boolean;
    processmode: integer;
    SynthPort: Integer;
    InChEdit: boolean;

    PortA: TMidiOutPort;
    PortB: TMidiOutPort;
    PortC: TMidiOutPort;
    PortD: TMidiOutPort;

    procedure setProgram(aProgram: Longint); override;
    procedure MidiReset(resettype: byte = 0);
    procedure getParameterDisplay(index: longint; text: PansiChar); override;
    function processEvents(evs: PVstEvents): longint; override;
    procedure ProcessReplacing(inputs, outputs: PPSingle; sampleframes: Longint); override;
    procedure ProcessDoubleReplacing(inputs, outputs: PPDouble; sampleframes: Longint); override;
    procedure processAudio(var inputs, outputs: TArrayOfSingleArray; sampleframes: Integer); override;
    function setProcessPrecision(precision: integer): boolean; override;
    procedure audioWorker(var Outs; sampleframes: Integer; IsDouble: Boolean);
    procedure InitializeParameters; override;
    constructor Create(audioMaster: TAudioMasterCallbackFunc);
    destructor Destroy; override;
    procedure editorIdle(Sender: TObject);
    procedure SetKnobMode(Sender: TObject; val: integer);
    procedure ParameterChanged(index: integer);
    procedure SampleRateChanged(Sender: Tobject; value: single);
    function getChunk(var data: pointer; isPreset: Boolean): longint; override; // returns byteSize
    function setChunk(data: pointer; byteSize: Integer; isPreset: Boolean): longint; override;
    procedure AllNotesOff;
  end;

var
  UsedInstances: integer = 0;


implementation

uses
  uEditor, knob, StdCtrls, VSTiDarkMode;

type
  THackCheckBox = class(TCheckBox);

function GetRealExeName: string;
var
  ExeName: array[0..MAX_PATH] of widechar;
  ExeName9x: array[0..MAX_PATH] of ansichar;
begin

  if Win32Platform = VER_PLATFORM_WIN32_NT then
  begin
    fillchar(ExeName, SizeOf(ExeName), #0);
    GetModuleFileNameW(HInstance, ExeName, MAX_PATH);
    Result := ExeName;
  end
  else
  begin
    fillchar(ExeName9x, SizeOf(ExeName9x), #0);
    GetModuleFileNameA(HInstance, ExeName9x, MAX_PATH);
    Result := ExeName9x;
  end;

{$IFDEF Win32}
  if (Win32Platform = VER_PLATFORM_WIN32_NT) and (GetFileAttributesA(pansichar(Result)) = $FFFFFFFF) then
  begin
    getshortpathnameW(ExeName, ExeName, MAX_PATH);
    Result := ExeName;
  end;
{$ENDIF}
end;

procedure FileVersionGet(const sgFileName: string; var versionstring: string);
var
  infoSize: DWORD;
var
  verBuf: pointer;
var
  verSize: UINT;
var
  wnd: UINT;
var
  FixedFileInfo: PVSFixedFileInfo;
begin
  infoSize := GetFileVersioninfoSize(PChar(sgFileName), wnd);

  versionstring := '';

  if infoSize <> 0 then
  begin
    GetMem(verBuf, infoSize);
    try
      if GetFileVersionInfo(PChar(sgFileName), wnd, infoSize, verBuf) then
      begin
        VerQueryValue(verBuf, '\', Pointer(FixedFileInfo), verSize);

        versionstring := IntToStr(FixedFileInfo.dwProductVersionMS div $10000) + '.' +
          IntToStr(FixedFileInfo.dwProductVersionMS and $0FFFF); //+ '.' +
        // IntToStr(FixedFileInfo.dwProductVersionLS div $10000) + '.' +
         //IntToStr(FixedFileInfo.dwProductVersionLS and $0FFFF);
      end;
    finally
      FreeMem(verBuf);
    end;
  end;
end;

constructor APlugin.Create(audioMaster: TAudioMasterCallbackFunc);
var
  numPrograms, numParameters: integer;
begin
  //AllocConsole;

  PortA := TMidiOutPort.Create;
  PortB := TMidiOutPort.Create;
  PortC := TMidiOutPort.Create;
  PortD := TMidiOutPort.Create;

  SynthPort := 1;

  //tmps := TMemoryStream.Create;
  ChunkData := TMemoryStream.Create;
  canDos := [receiveVstEvents, receiveVstMidiEvent];
  Properties := [prCanReplacing, prIsSynth, prProgramsAreChunks];
  //PlugCategory := cgSynth; //unecessary for synth... It is set in AudioEffectX.getPlugCategory acording to isSynth flag
  numInputs := 0;
  numOutputs := 2;
  numPrograms := 1;
  numParameters := 1;
  UniqueID := 'WMMP';
  EffectName := 'WinMM MultiPort Vsti';
  ProductName := 'WinMM MultiPort Vsti';
  VendorName := 'Falcosoft';
  VendorVersion := 1001;
  initialDelay := 0;
  tailSize := 0;
  processmode := 32;

  //programsAreChunks(true);
  // You can replace "TPluginEditorWindow" with "nil" if you do not want an own
  // editor window and use the host's default representation
  inherited Create(audiomaster, numPrograms, numParameters, TPluginEditorWindow);
  OnEditorIdle := EditorIdle;
  OnSetKnobMode := SetKnobMode;
  OnSampleRateChange := SampleRateChanged;
  OnParameterChange := ParameterChanged;

  Screen.Cursors[CRHandpoint] := LoadCursor(0, IDC_HAND);
  //Screen.Cursors[CRDrag] := LoadCursor(0, IDC_APPSTARTING);
  Screen.Cursors[CRMultiDrag] := Screen.Cursors[CRDrag];
  Screen.Cursors[CRVsplit] := LoadCursor(0, IDC_SIZENS);
  Screen.Cursors[CRHsplit] := LoadCursor(0, IDC_SIZEWE);
  Screen.Cursors[CRNODROP] := LoadCursor(0, IDC_NO);
  Screen.Cursors[CRSQLWAIT] := LoadCursor(0, IDC_WAIT);

  //FileVersionGet(ExtractFilePath(GetRealExeName) + 'opl3emu4v.dll', OPL3LibVersion);

  if InterlockedIncrement(UsedInstances) = 1 then
    SetPluginDarkModePreference(0);
  InitializeCriticalSection(RenderCritSect);

end;

procedure APlugin.initializeParameters;
begin
  // Here you can define the properties for each parameter.
  // This is however optional, if you don't define anything
  // a default linear mapping of 0..1 wil be assumed.
  ParameterProperties[0].min := -12;
  ParameterProperties[0].max := 12;
  ParameterProperties[0].name := 'Transpose';
  ParameterProperties[0].units := 'Semitones';
  ParameterProperties[0].curve := ctLinear;
  setParameterEx(0, 0);

end;

procedure APlugin.MidiReset(resettype: byte = 0);
begin
  if (UsedInstances < 1) then
    exit;

  //SynthPort := 1;

  EnterCriticalSection(RenderCritSect);
  try
    PortA.Reset(resettype);
    PortB.Reset(resettype);
    PortC.Reset(resettype);
    PortD.Reset(resettype);
  finally
    LeaveCriticalSection(RenderCritSect);
  end;

  if Assigned(Editor) and (EditorHandle <> 0) then
    postMessage(EditorHandle, WM_MIDIMSG, 0, 0);

  hasChanged := true;
end;

function APlugin.processEvents(evs: PVstEvents): longint;
var
  i: integer;
  ev: VstMidiEvent;
  evSyx: VstMidiSysexEvent;
  chnum, event: byte;
  b2, b3: byte;
  param0: integer;
  time, prevtime: integer;
  deltatime: DWORD;
  streamTimeDiffA, streamTimeDiffB, streamTimeDiffC, streamTimeDiffD: DWORD;
  isFirstA, isFirstB, isFirstC, isFirstD: Boolean;
  deltatimeA, deltatimeB, deltatimeC, deltatimeD: DWORD;
  midiDataA, midiDataB, midiDataC, midiDataD: TThreeBytes;
  shortEventCounter: integer;
  isSyxVol: boolean;

begin
  Result := 0;
  if not Assigned(evs) or (evs^.numEvents = 0) or (UsedInstances < 1) or ((PortA.Handle = 0) and (PortB.Handle = 0) and (PortC.Handle = 0) and (PortD.Handle = 0)) then
  begin
    CapturePluginDarkModeEvents(evs);
    Exit;
  end;

  param0 := round(getParameterEx(0));

  prevtime := 0;
  time := 0;
  streamTimeDiffA := 0;
  streamTimeDiffB := 0;
  streamTimeDiffC := 0;
  streamTimeDiffD := 0;

  isFirstA := true;
  isFirstB := true;
  isFirstC := true;
  isFirstD := true;

  shortEventCounter := 0;
  for i := 0 to evs^.numEvents - 1 do
    if (evs^.events[i].vtype = kVstMidiType) then Inc(shortEventCounter);

  EnterCriticalSection(RenderCritSect);
  try
    if (PortA.Handle <> 0) and (PortA.GetEventCount < shortEventCounter) then
    begin
      PortA.SetEventCount(0);
      PortA.SetEventCount(shortEventCounter);
    end;
    if (PortB.Handle <> 0) and (PortB.GetEventCount < shortEventCounter) then
    begin
      PortB.SetEventCount(0);
      PortB.SetEventCount(shortEventCounter);
    end;
    if (PortC.Handle <> 0) and (PortC.GetEventCount < shortEventCounter) then
    begin
      PortC.SetEventCount(0);
      PortC.SetEventCount(shortEventCounter);
    end;
    if (PortD.Handle <> 0) and (PortD.GetEventCount < shortEventCounter) then
    begin
      PortD.SetEventCount(0);
      PortD.SetEventCount(shortEventCounter);
    end;

    if PortA.Handle <> 0 then
    begin
      streamTimeDiffA := PortA.GetTime - PortA.StreamTime;
      PortA.StreamTime :=  PortA.GetTime;
    end;
    if PortB.Handle <> 0 then
    begin
      streamTimeDiffB := PortB.GetTime - PortB.StreamTime;
      PortB.StreamTime := PortB.GetTime;
    end;
    if PortC.Handle <> 0 then
    begin
      streamTimeDiffC := PortC.GetTime - PortC.StreamTime;
      PortC.StreamTime := PortC.GetTime;
    end;
    if PortD.Handle <> 0 then
    begin
      streamTimeDiffD := PortD.GetTime - PortD.StreamTime;
      PortD.StreamTime := PortD.GetTime;
    end;
  finally
    LeaveCriticalSection(RenderCritSect);
  end;

  // writeln(streamTimeDiff);

  for i := 0 to evs^.numEvents - 1 do
  begin
    if (evs^.events[i].vtype = kVstMidiType) then
    begin
      ev := PVstMidiEvent(evs^.events[i])^;

       if (ev.midiData[0] = midiPort) then
      begin
        if ev.midiData[1] in [1..4] then SynthPort := ev.midiData[1];
        continue;
      end;

      chnum := ev.midiData[0] and $0F;
      event := ev.midiData[0] and $F0;
      b2 := ev.midiData[1] and $7F;
      b3 := ev.midiData[2] and $7F;

      midiDataA := ev.midiData;
      midiDataB := ev.midiData;
      midiDataC := ev.midiData;
      midiDataD := ev.midiData;

      time := round(ev.deltaFrames / (samplerate * 0.0002));
      deltatime := Max(0, time - prevtime);

      if PortA.Handle <> 0 then PortA.StreamTime := PortA.StreamTime + deltatime;
      if PortB.Handle <> 0 then PortB.StreamTime := PortB.StreamTime + deltatime;
      if PortC.Handle <> 0 then PortC.StreamTime := PortC.StreamTime + deltatime;
      if PortD.Handle <> 0 then PortD.StreamTime := PortD.StreamTime + deltatime;

      if isFirstA then
        deltatimeA := deltatime + streamTimeDiffA
      else
        deltatimeA := deltatime;
      isFirstA := false;

      if isFirstB then
        deltatimeB := deltatime + streamTimeDiffB
      else
        deltatimeB := deltatime;
      isFirstB := false;

      if isFirstC then
        deltatimeC := deltatime + streamTimeDiffC
      else
        deltatimeC := deltatime;
      isFirstC := false;

      if isFirstD then
        deltatimeD := deltatime + streamTimeDiffD
      else
        deltatimeD := deltatime;
      isFirstD := false;


      if ((event = MidiNoteOn) or (event = MidiNoteOff)) then
      begin
        if chnum <> 9 then
          ev.midiData[1] := min(max(ev.midiData[1] + param0, 0), 127);

        if param0 <> 0 then
        begin
          midiDataA := ev.midiData;
          midiDataB := ev.midiData;
          midiDataC := ev.midiData;
          midiDataD := ev.midiData;
        end;

        if PortA.Volume = 0 then midiDataA[2] := 0 else midiDataA[2] := Max(1, round(midiDataA[2] * PortA.Volume));
        if PortB.Volume = 0 then midiDataB[2] := 0 else midiDataB[2] := Max(1, round(midiDataB[2] * PortB.Volume));
        if PortC.Volume = 0 then midiDataC[2] := 0 else midiDataC[2] := Max(1, round(midiDataC[2] * PortC.Volume));
        if PortD.Volume = 0 then midiDataD[2] := 0 else midiDataD[2] := Max(1, round(midiDataD[2] * PortD.Volume));

        if b3 = 0 then event := MidiNoteOff;
        if event = MidiNoteOn then
        begin
          if (PortA.MidiPort = SynthPort) and (((1 shl chnum) and PortA.ChanMask) <> 0) then PortA.Notes[chnum * 128 + ev.midiData[1]] := true;
          if (PortB.MidiPort = SynthPort) and (((1 shl chnum) and PortB.ChanMask) <> 0) then PortB.Notes[chnum * 128 + ev.midiData[1]] := true;
          if (PortC.MidiPort = SynthPort) and (((1 shl chnum) and PortC.ChanMask) <> 0) then PortC.Notes[chnum * 128 + ev.midiData[1]] := true;
          if (PortD.MidiPort = SynthPort) and (((1 shl chnum) and PortD.ChanMask) <> 0) then PortD.Notes[chnum * 128 + ev.midiData[1]] := true;
        end
        else
        begin
          if (PortA.MidiPort = SynthPort) and (((1 shl chnum) and PortA.ChanMask) <> 0) then PortA.Notes[chnum * 128 + ev.midiData[1]] := false;
          if (PortB.MidiPort = SynthPort) and (((1 shl chnum) and PortB.ChanMask) <> 0) then PortB.Notes[chnum * 128 + ev.midiData[1]] := false;
          if (PortC.MidiPort = SynthPort) and (((1 shl chnum) and PortC.ChanMask) <> 0) then PortC.Notes[chnum * 128 + ev.midiData[1]] := false;
          if (PortD.MidiPort = SynthPort) and (((1 shl chnum) and PortD.ChanMask) <> 0) then PortD.Notes[chnum * 128 + ev.midiData[1]] := false;
        end;
      end
      else if (event = MidiController) and (b2 in [120, 123]) then
      begin
          if (PortA.MidiPort = SynthPort) and (((1 shl chnum) and PortA.ChanMask) <> 0) then PortA.Notes.Reset;
          if (PortB.MidiPort = SynthPort) and (((1 shl chnum) and PortB.ChanMask) <> 0) then PortB.Notes.Reset;
          if (PortC.MidiPort = SynthPort) and (((1 shl chnum) and PortC.ChanMask) <> 0) then PortC.Notes.Reset;
          if (PortD.MidiPort = SynthPort) and (((1 shl chnum) and PortD.ChanMask) <> 0) then PortD.Notes.Reset;
      end;

      EnterCriticalSection(RenderCritSect);
      try
        if (PortA.MidiPort = SynthPort) and (((1 shl chnum) and PortA.ChanMask) <> 0) then PortA.EnqueueShortMsg(DWORD(midiDataA), deltatimeA) else PortA.EnqueueShortMsg(0, deltatimeA);
        if (PortB.MidiPort = SynthPort) and (((1 shl chnum) and PortB.ChanMask) <> 0) then PortB.EnqueueShortMsg(DWORD(midiDataB), deltatimeB) else PortB.EnqueueShortMsg(0, deltatimeB);
        if (PortC.MidiPort = SynthPort) and (((1 shl chnum) and PortC.ChanMask) <> 0) then PortC.EnqueueShortMsg(DWORD(midiDataC), deltatimeC) else PortC.EnqueueShortMsg(0, deltatimeC);
        if (PortD.MidiPort = SynthPort) and (((1 shl chnum) and PortD.ChanMask) <> 0) then PortD.EnqueueShortMsg(DWORD(midiDataD), deltatimeD) else PortD.EnqueueShortMsg(0, deltatimeD);
      finally
        LeaveCriticalSection(RenderCritSect);
      end;
    end
    else if (evs^.events[i].vtype = kVstSysExType) then
    begin
      if ConsumePluginDarkModeEvent(evs^.events[i]) then Continue;
      evSyx := PVstMidiSysexEvent(evs^.events[i])^;

      isSyxVol := False;
      if ((evSyx.dumpBytes = 8) and comparemem(evSyx.sysexDump, @CGMVOL, 5)) then
      begin
        isSyxVol := True;
      end
      else if (evSyx.dumpBytes = 2) and (Byte(evSyx.sysexDump[0]) = midiPort) then
      begin
        if Byte(evSyx.sysexDump[1]) in [1..4] then SynthPort := Byte(evSyx.sysexDump[1]);
        continue;
      end
      else if ((evSyx.dumpBytes = 5) and comparemem(evSyx.sysexDump, @FSOFTRESET, 3)) then
      begin
       MidiReset(byte(evSyx.sysexDump[3]));
       Continue;
      end;

      time := round(evSyx.deltaFrames / (samplerate * 0.0002));
      deltatime := Max(0, time - prevtime);

      if PortA.Handle <> 0 then PortA.StreamTime := PortA.StreamTime + deltatime;
      if PortB.Handle <> 0 then PortB.StreamTime := PortB.StreamTime + deltatime;
      if PortC.Handle <> 0 then PortC.StreamTime := PortC.StreamTime + deltatime;
      if PortD.Handle <> 0 then PortD.StreamTime := PortD.StreamTime + deltatime;

      if isFirstA then
        deltatimeA := deltatime + streamTimeDiffA
      else
        deltatimeA := deltatime;
      isFirstA := false;

      if isFirstB then
        deltatimeB := deltatime + streamTimeDiffB
      else
        deltatimeB := deltatime;
      isFirstB := false;

      if isFirstC then
        deltatimeC := deltatime + streamTimeDiffC
      else
        deltatimeC := deltatime;
      isFirstC := false;

      if isFirstD then
        deltatimeD := deltatime + streamTimeDiffD
      else
        deltatimeD := deltatime;
      isFirstD := false;

      EnterCriticalSection(RenderCritSect);
      try
        if (PortA.MidiPort = SynthPort) or isSyxVol then PortA.OutSysExMsg(evSyx.sysexDump, evSyx.dumpBytes, deltatimeA)
        else PortA.OutSysExMsg(ansiChar($F0) + ansiChar($F7), 2, deltatimeA);
        if (PortB.MidiPort = SynthPort) or isSyxVol then PortB.OutSysExMsg(evSyx.sysexDump, evSyx.dumpBytes, deltatimeB)
        else PortB.OutSysExMsg(ansiChar($F0) + ansiChar($F7), 2, deltatimeB);
        if (PortC.MidiPort = SynthPort) or isSyxVol then PortC.OutSysExMsg(evSyx.sysexDump, evSyx.dumpBytes, deltatimeC)
        else PortC.OutSysExMsg(ansiChar($F0) + ansiChar($F7), 2, deltatimeC);
        if (PortD.MidiPort = SynthPort) or isSyxVol then PortD.OutSysExMsg(evSyx.sysexDump, evSyx.dumpBytes, deltatimeD)
        else PortD.OutSysExMsg(ansiChar($F0) + ansiChar($F7), 2, deltatimeD);

       { if ((evSyx.dumpBytes = 6) and comparemem(evSyx.sysexDump, @CGM, 6)) or
          ((evSyx.dumpBytes = 6) and comparemem(evSyx.sysexDump, @CGM2, 6)) or
          ((evSyx.dumpBytes = 11) and comparemem(evSyx.sysexDump, @CGS, 11)) or
          ((evSyx.dumpBytes = 11) and comparemem(evSyx.sysexDump, @CSC88, 11)) or
          ((evSyx.dumpBytes = 9) and comparemem(evSyx.sysexDump, @CXG, 9)) then
        begin
          if PortA.MidiPort = SynthPort then PortA.Reset;
          if PortB.MidiPort = SynthPort then PortB.Reset;
          if PortC.MidiPort = SynthPort then PortC.Reset;
          if PortD.MidiPort = SynthPort then PortD.Reset;
        end; }

      finally
        LeaveCriticalSection(RenderCritSect);
      end;

    end;

    prevtime := time;
  end;

  PortA.OutShortMsgs;
  PortB.OutShortMsgs;
  PortC.OutShortMsgs;
  PortD.OutShortMsgs;

  Result := 1;
end;

procedure APlugin.editorIdle(Sender: TObject);
var
  parvalue: integer;
 // i, b1, b2, b3, b4, h1, h2, h3, h4: integer;
  // tmpcount: integer;

begin
  // Here you can directly access the editor form from the plugin.
  with (Sender as TPluginEditorWindow) do
  begin

  {  b1 := 0; b2 := 0; b3 := 0; b4 := 0;
    h1 := 0; h2 := 0; h3 := 0; h4 := 0;
    for i:= 0 to 1023 do
    begin
      if (PortA.Handle <> 0) and ((PortA.fHeaders[i].dwFlags and MHDR_DONE) <> MHDR_DONE) and (PortA.fHeaders[i].dwFlags <> 0) then inc(b1);
      if (PortB.Handle <> 0) and ((PortB.fHeaders[i].dwFlags and MHDR_DONE) <> MHDR_DONE) and (PortB.fHeaders[i].dwFlags <> 0) then inc(b2);
      if (PortC.Handle <> 0) and ((PortC.fHeaders[i].dwFlags and MHDR_DONE) <> MHDR_DONE) and (PortC.fHeaders[i].dwFlags <> 0) then inc(b3);
      if (PortD.Handle <> 0) and ((PortD.fHeaders[i].dwFlags and MHDR_DONE) <> MHDR_DONE) and (PortD.fHeaders[i].dwFlags <> 0) then inc(b4);

      if (PortA.Handle <> 0) then if Length(PortA.fEvents[i]) > h1 then h1 := Length(PortA.fEvents[i]);
      if (PortB.Handle <> 0) then if Length(PortB.fEvents[i]) > h2 then h2 := Length(PortB.fEvents[i]);
      if (PortC.Handle <> 0) then if Length(PortC.fEvents[i]) > h3 then h3 := Length(PortC.fEvents[i]);
      if (PortD.Handle <> 0) then if Length(PortD.fEvents[i]) > h4 then h4 := Length(PortD.fEvents[i]);
    end;
    stb1.Caption := 'Busy: ' + IntToStr(b1) + '; Len: ' + IntToStr(h1);
    stb2.Caption := 'Busy: ' + IntToStr(b2) + '; Len: ' + IntToStr(h2);
    stb3.Caption := 'Busy: ' + IntToStr(b3) + '; Len: ' + IntToStr(h3);
    stb4.Caption := 'Busy: ' + IntToStr(b4) + '; Len: ' + IntToStr(h4);   }


    if not InChEdit and (cbActualChs.ItemIndex <> SynthPort - 1) then cbActualChs.ItemIndex := SynthPort - 1;
    if (PortA.Handle = 0) or PortA.Notes.IsAllZero then Shape1.Brush.Color := 0 else Shape1.Brush.Color := clLime;
    if (PortB.Handle = 0) or PortB.Notes.IsAllZero then Shape2.Brush.Color := 0 else Shape2.Brush.Color := clLime;
    if (PortC.Handle = 0) or PortC.Notes.IsAllZero then Shape3.Brush.Color := 0 else Shape3.Brush.Color := clLime;
    if (PortD.Handle = 0) or PortD.Notes.IsAllZero then Shape4.Brush.Color := 0 else Shape4.Brush.Color := clLime;


    parvalue := round(getParameter(0) * 24);
    if parvalue <> par0.position then
    begin
      justAdjust := true;
      par0.position := parvalue;
      justAdjust := false;
      lblTrans.Caption := 'Transpose: ' + inttostr(parvalue - 12);
    end;

  end;
end;


procedure APlugin.getParameterDisplay(index: Integer; text: PansiChar);
begin
  inherited;
end;

function APlugin.getChunk(var data: pointer; isPreset: Boolean): longint;
var
  tmpParam: Single;
  tmpParamI: DWORD;

begin
  result := 0;
  if (UsedInstances < 1) then
    Exit;

  ChunkData.Clear;

  tmpParam := getParameterEx(0);
  ChunkData.Write(tmpParam, SizeOf(Single));

  ChunkData.Write(PortA.Volume, SizeOf(Single));
  ChunkData.Write(PortA.Delay, SizeOf(Integer));
  ChunkData.Write(PortA.MidiPort, SizeOf(Integer));
  ChunkData.Write(PortA.ChanMask, SizeOf(Integer));
  ChunkData.Write(PortA.UseRealTime, SizeOf(Boolean));
  tmpParamI := PortA.GetPortNum;
  ChunkData.Write(tmpParamI, SizeOf(DWORD));

  ChunkData.Write(PortB.Volume, SizeOf(Single));
  ChunkData.Write(PortB.Delay, SizeOf(Integer));
  ChunkData.Write(PortB.MidiPort, SizeOf(Integer));
  ChunkData.Write(PortB.ChanMask, SizeOf(Integer));
  ChunkData.Write(PortB.UseRealTime, SizeOf(Boolean));
  tmpParamI := PortB.GetPortNum;
  ChunkData.Write(tmpParamI, SizeOf(DWORD));

  ChunkData.Write(PortC.Volume, SizeOf(Single));
  ChunkData.Write(PortC.Delay, SizeOf(Integer));
  ChunkData.Write(PortC.MidiPort, SizeOf(Integer));
  ChunkData.Write(PortC.ChanMask, SizeOf(Integer));
  ChunkData.Write(PortC.UseRealTime, SizeOf(Boolean));
  tmpParamI := PortC.GetPortNum;
  ChunkData.Write(tmpParamI, SizeOf(DWORD));

  ChunkData.Write(PortD.Volume, SizeOf(Single));
  ChunkData.Write(PortD.Delay, SizeOf(Integer));
  ChunkData.Write(PortD.MidiPort, SizeOf(Integer));
  ChunkData.Write(PortD.ChanMask, SizeOf(Integer));
  ChunkData.Write(PortD.UseRealTime, SizeOf(Boolean));
  tmpParamI := PortD.GetPortNum;
  ChunkData.Write(tmpParamI, SizeOf(DWORD));

  ChunkData.Write(PortA.CustomChanMask, SizeOf(Integer));
  ChunkData.Write(PortB.CustomChanMask, SizeOf(Integer));
  ChunkData.Write(PortC.CustomChanMask, SizeOf(Integer));
  ChunkData.Write(PortD.CustomChanMask, SizeOf(Integer));

  WritePluginDarkModeChunk(ChunkData);
  data := ChunkData.Memory;
  result := ChunkData.Size;
end;

function APlugin.setChunk(data: pointer; byteSize: Integer; isPreset: Boolean): longint;
var
  tmpParam: Single;
  tmpParamI: DWORD;

begin
  result := 0;
  if (UsedInstances < 1) then
    Exit;

  ChunkData.Clear;
  ChunkData.Write(data^, byteSize);
  ChunkData.Position := 0;

  EnterCriticalSection(RenderCritSect);
  try
    PortA.Close;
    PortB.Close;
    PortC.Close;
    PortD.Close;

    ChunkData.Read(tmpParam, SizeOf(Single));
    setParameterEx(0, tmpParam, false);

    ChunkData.Read(PortA.Volume, SizeOf(Single));
    ChunkData.Read(PortA.Delay, SizeOf(Integer));
    ChunkData.Read(PortA.MidiPort, SizeOf(Integer));
    ChunkData.Read(PortA.ChanMask, SizeOf(Integer));
    if byteSize < 100 then
    case PortA.ChanMask of
      1:  PortA.ChanMask := $AAAA;
      0:  PortA.ChanMask := $5555;
      15: PortA.ChanMask := $FFFF;
    end;
    ChunkData.Read(PortA.UseRealTime, SizeOf(Boolean));
    ChunkData.Read(tmpParamI, SizeOf(DWORD));
    PortA.Init(tmpParamI, 500, 100000, PortA.UseRealTime);
    PortA.Reset;

    ChunkData.Read(PortB.Volume, SizeOf(Single));
    ChunkData.Read(PortB.Delay, SizeOf(Integer));
    ChunkData.Read(PortB.MidiPort, SizeOf(Integer));
    ChunkData.Read(PortB.ChanMask, SizeOf(Integer));
    if byteSize < 100 then
    case PortB.ChanMask of
      1:  PortB.ChanMask := $AAAA;
      0:  PortB.ChanMask := $5555;
      15: PortB.ChanMask := $FFFF;
    end;
    ChunkData.Read(PortB.UseRealTime, SizeOf(Boolean));
    ChunkData.Read(tmpParamI, SizeOf(DWORD));
    PortB.Init(tmpParamI, 500, 100000, PortB.UseRealTime);
    PortB.Reset;

    ChunkData.Read(PortC.Volume, SizeOf(Single));
    ChunkData.Read(PortC.Delay, SizeOf(Integer));
    ChunkData.Read(PortC.MidiPort, SizeOf(Integer));
    ChunkData.Read(PortC.ChanMask, SizeOf(Integer));
    if byteSize < 100 then
    case PortC.ChanMask of
      1:  PortC.ChanMask := $AAAA;
      0:  PortC.ChanMask := $5555;
      15: PortC.ChanMask := $FFFF;
    end;
    ChunkData.Read(PortC.UseRealTime, SizeOf(Boolean));
    ChunkData.Read(tmpParamI, SizeOf(DWORD));
    PortC.Init(tmpParamI, 500, 100000, PortC.UseRealTime);
    PortC.Reset;

    ChunkData.Read(PortD.Volume, SizeOf(Single));
    ChunkData.Read(PortD.Delay, SizeOf(Integer));
    ChunkData.Read(PortD.MidiPort, SizeOf(Integer));
    ChunkData.Read(PortD.ChanMask, SizeOf(Integer));
    if byteSize < 100 then
    case PortD.ChanMask of
      1:  PortD.ChanMask := $AAAA;
      0:  PortD.ChanMask := $5555;
      15: PortD.ChanMask := $FFFF;
    end;
    ChunkData.Read(PortD.UseRealTime, SizeOf(Boolean));
    ChunkData.Read(tmpParamI, SizeOf(DWORD));

    if ChunkData.Size > 100 then
    begin
      ChunkData.Read(PortA.CustomChanMask, SizeOf(Integer));
      ChunkData.Read(PortB.CustomChanMask, SizeOf(Integer));
      ChunkData.Read(PortC.CustomChanMask, SizeOf(Integer));
      ChunkData.Read(PortD.CustomChanMask, SizeOf(Integer));
    end;

    PortD.Init(tmpParamI, 500, 100000, PortD.UseRealTime);
    PortD.Reset;

  finally
    LeaveCriticalSection(RenderCritSect);
  end;

  ReadPluginDarkModeChunk(ChunkData);

  if Assigned(Editor) and (EditorHandle <> 0) then
    postMessage(EditorHandle, WM_UPDATECONTROLS, NativeUInt(Self), 0);

  editorNeedsUpdate := true;
  hasChanged := true;
  result := bytesize;
end;

procedure APlugin.SetKnobMode(Sender: TObject; val: integer);
begin
  EditKnobMode := val;
end;

destructor APlugin.Destroy;
begin
  if (UsedInstances < 1) then Exit;

  Sleep(5);
  //if assigned(tmps) then
  //  FreeAndNil(tmps);
  if assigned(ChunkData) then
    FreeAndNil(ChunkData);

  PortA.Free;
  PortB.Free;
  PortC.Free;
  PortD.Free;

  inherited;

  InterlockedDecrement(UsedInstances);

  DeleteCriticalSection(RenderCritSect);

  //FreeConsole;
end;

function APlugin.setProcessPrecision(precision: integer): boolean;
begin
  Result := True;
end;

procedure APlugin.audioWorker(var Outs; sampleframes: Integer; IsDouble: Boolean);
var
  i: Integer;
begin
  sampleframes := Min(sampleframes, BlockSize);

  begin
    if not IsDouble then
      for i := 0 to sampleframes - 1 do
      begin
        TArrayOfSingleArray(Outs)[0][i] := 0;
        TArrayOfSingleArray(Outs)[1][i] := 0;
      end
    else
      for i := 0 to sampleframes - 1 do
      begin
        TArrayOfDoubleArray(Outs)[0][i] := 0;
        TArrayOfDoubleArray(Outs)[1][i] := 0;
      end;

    Exit;
  end;

end;

procedure APlugin.ProcessReplacing(inputs, outputs: PPSingle; sampleframes: Integer);
var
  Outs: TArrayOfSingleArray absolute outputs;
begin
  if not Assigned(outputs) then
    exit;
  processmode := 32;
  audioWorker(Outs, sampleframes, false);
end;

procedure APlugin.ProcessDoubleReplacing(inputs, outputs: PPDouble; sampleFrames: Longint);
var
  Outs: TArrayOfDoubleArray absolute outputs;
begin
  if not Assigned(outputs) then
    exit;
  processmode := 64;
  audioWorker(Outs, sampleframes, true);
end;

procedure APlugin.processAudio(var inputs, outputs: TArrayOfSingleArray; sampleframes: Integer);
begin
  processmode := 32;
  audioWorker(outputs, sampleframes, false);
end;

procedure APlugin.SampleRateChanged(Sender: Tobject; value: single);
begin
  if (UsedInstances < 1) then Exit;

end;

procedure APlugin.ParameterChanged(index: integer);
begin
  if (UsedInstances < 1) then Exit;
  EnterCriticalSection(RenderCritSect);
  try
      case index of
      0:
        begin
          AllNotesOff;
        end;
    end;
  finally
     LeaveCriticalSection(RenderCritSect);
  end;
 // editorNeedsUpdate := true;
end;

procedure APlugin.setProgram(aProgram: Integer);
begin
  if (aProgram < 0) or (aProgram > NumPrograms - 1) then
    exit;
  curProgram := aProgram;
end;

{ TMidiOutPort }

constructor TMidiOutPort.Create;
begin
  Volume := 1;
  MidiPort := 1;
  ChanMask := $FFFF;
  CustomChanMask := $FFFF;
  fPortNum := $FFFF;
  Notes := TMyBits.Create;
  Notes.Size := 16 * 128;
  Notes.Reset;
  if Win32Platform <> VER_PLATFORM_WIN32_NT then UseRealtime := True;
end;

destructor TMidiOutPort.Destroy;
begin
  Close;
  Notes.Free;
  inherited;
end;

procedure TMidiOutPort.Close;
begin
  if Handle <> 0 then
  begin
    if UseRealtime then
    begin
      midiOutReset(Handle);
      midiOutClose(Handle);
    end
    else
    begin
      midiStreamStop(Handle);
      TidyBuffers;
      midiStreamClose(Handle);
    end;
    Handle := 0;
    fPortNum := $FFFF;
    Notes.Reset;
  end;
end;

function TMidiOutPort.GetTime: DWORD;
var
  timestruct: MMTIME;
begin
  Result := 0;
  if (Handle = 0) or UseRealtime then Exit;
  FillChar(timestruct, sizeof(timestruct), 0);
  timestruct.wType := TIME_TICKS;
  midiStreamPosition(Handle, @timestruct, sizeof(MMTIME));
  Result := timestruct.ticks;
end;

function TMidiOutPort.Init(portnum, timediv, tempo: DWORD; realtime: boolean): DWORD;
var
  tdivrec: MIDIPROPTIMEDIV;
  temporec: MIDIPROPTEMPO;
begin
  Result := 0;
  if portnum = $FFFF then Exit;

  if Win32Platform = VER_PLATFORM_WIN32_NT then
    UseRealtime := realtime
  else
    UseRealtime := True;

  Handle := 0;

  if UseRealtime then
  begin
    Result := midiOutOpen(@Handle, portnum, 0, 0, CALLBACK_NULL);
    if Handle = 0 then exit;
    fPortNum := portnum;
    Exit;
  end;

  Result := midiStreamOpen(@Handle, @portnum, 1, 0, 0, CALLBACK_NULL);
  if Handle = 0 then exit;

  fPortNum := portnum;

  tdivrec.cbStruct := sizeof(MIDIPROPTIMEDIV);
  tdivrec.dwTimeDiv := timediv;
  temporec.cbStruct := sizeof(MIDIPROPTEMPO);
  temporec.dwTempo := tempo;

  midiStreamProperty(Handle, @tdivrec, MIDIPROP_SET or MIDIPROP_TIMEDIV);
  midiStreamProperty(Handle, @temporec, MIDIPROP_SET or MIDIPROP_TEMPO);

  midiStreamRestart(Handle);
end;

procedure TMidiOutPort.EnqueueShortMsg(msg: DWORD; deltaTime: DWORD);
begin
  if Handle = 0 then Exit;

  if UseRealtime then
  begin
    if msg <> 0 then midiOutShortMsg(Handle, msg);
    Exit;
  end;

  fEvents[fHeaderPointer][fEventCounter].dwStreamID := 0;
  fEvents[fHeaderPointer][fEventCounter].dwDeltaTime := deltatime;
  if msg <> 0 then
    fEvents[fHeaderPointer][fEventCounter].dwEvent := MEVT_F_SHORT or msg
  else
    fEvents[fHeaderPointer][fEventCounter].dwEvent := MEVT_NOP shl 24;

  Inc(fEventCounter);
end;

procedure TMidiOutPort.OutShortMsgs;
var
  i: Integer;
begin
  if (Handle = 0) or UseRealtime or (fEventCounter = 0) then Exit;

  FillChar(fHeaders[fHeaderPointer], sizeof(TMidiHdr), 0);
  fHeaders[fHeaderPointer].lpData := @fEvents[fHeaderPointer][0];
  fHeaders[fHeaderPointer].dwBufferLength := SizeOf(TShortMidiEvent) * fEventCounter;
  fHeaders[fHeaderPointer].dwBytesRecorded := fHeaders[fHeaderPointer].dwBufferLength;
  midiOutPrepareHeader(Handle, @fHeaders[fHeaderPointer], sizeof(TMidiHdr));
  midiStreamOut(Handle, @fHeaders[fHeaderPointer], sizeof(TMidiHdr));
  i := 0;
  repeat
    fHeaderPointer := (fHeaderPointer + 1) and (SHORTBUFFERCOUNT - 1);
    if i > 32736 then sleep(1);
    inc(i);
  until (fHeaders[fHeaderPointer].dwFlags = 0) or ((fHeaders[fHeaderPointer].dwFlags and MHDR_DONE) = MHDR_DONE) or (i > 32768);
  midiOutUnprepareHeader(Handle, @fHeaders[fHeaderPointer], sizeof(TMidiHdr));

  fEventCounter := 0;
end;

procedure TMidiOutPort.OutSysExMsg(sysEx: Pansichar; size, deltaTime: DWORD);
var
  i: Integer;
  lSysExHeader: TMidiHdr;
begin
  if Handle = 0 then Exit;

  if UseRealtime then
  begin
    if (size = 2) and (sysEx[0] = ansiChar($F0)) and (sysEx[1] = ansiChar($F7)) then Exit;
    fillchar(lSysExHeader, sizeof(lSysExHeader), 0);
    lSysExHeader.dwBufferLength := size;
    lSysExHeader.dwBytesRecorded := lSysExHeader.dwBufferLength;
    lSysExHeader.lpData := sysEx;
    // lSysExHeader.dwFlags := 0;

    midiOutPrepareHeader(Handle, @lSysExHeader, SizeOf(TMidiHdr));
    midiOutLongMsg(Handle, @lSysExHeader, SizeOf(TMidiHdr));
    i := 0;
    while ((lSysExHeader.dwFlags and MHDR_DONE) <> MHDR_DONE) and (i < 250) do
    begin
      //if i > 20 then sleep(1);
      inc(i);
    end;
    midiOutUnprepareHeader(Handle, @lSysExHeader, SizeOf(TMidiHdr));
    Exit;
  end;

  fLongEvents[fLongHeaderPointer].dwStreamID := 0;
  fLongEvents[fLongHeaderPointer].dwDeltaTime := deltatime;
  fLongEvents[fLongHeaderPointer].dwEvent := MEVT_F_LONG or Min(size, 512);
  Move(sysEx^, fLongEvents[fLongHeaderPointer].dwParams, Min(size, 512));

  FillChar(fLongHeaders[fLongHeaderPointer], sizeof(TMidiHdr), 0);
  fLongHeaders[fLongHeaderPointer].lpData := @fLongEvents[fLongHeaderPointer];
  fLongHeaders[fLongHeaderPointer].dwBufferLength := 12 + (Min(size, 512) + 3) and not (3);
  fLongHeaders[fLongHeaderPointer].dwBytesRecorded := fLongHeaders[fLongHeaderPointer].dwBufferLength;
  midiOutPrepareHeader(Handle, @fLongHeaders[fLongHeaderPointer], sizeof(TMidiHdr));
  midiStreamOut(Handle, @fLongHeaders[fLongHeaderPointer], sizeof(TMidiHdr));

  i := 0;
  repeat
    fLongHeaderPointer := (fLongHeaderPointer + 1) and (LONGBUFFERCOUNT - 1);
    inc(i);
    //if i > 4064 then Sleep(1);
  until (fLongHeaders[fLongHeaderPointer].dwFlags = 0) or ((fLongHeaders[fLongHeaderPointer].dwFlags and MHDR_DONE) = MHDR_DONE) or (i > 4096);
  midiOutUnprepareHeader(Handle, @fLongHeaders[fLongHeaderPointer], sizeof(TMidiHdr));
end;

function TMidiOutPort.GetPortNum: DWORD;
begin
  Result := fPortNum;
end;

procedure TMidiOutPort.Reset(resettype: byte = 0);
begin
  if Handle = 0 then Exit;

  Notes.Reset;

  if UseRealtime then
  begin
    midiOutReset(Handle);
    case resettype of
      1: OutSysExMsg(@CGM, SizeOf(CGM), 0);
      2: OutSysExMsg(@CGS, SizeOf(CGS), 0);
      3: OutSysExMsg(@CXG, SizeOf(CXG), 0);
      4: OutSysExMsg(@CGM2, SizeOf(CGM2), 0);
      5: OutSysExMsg(@CMT32, SizeOf(CMT32), 0);
    end;
  end
  else
  begin
    case resettype of
      1: OutSysExMsg(@CGM, SizeOf(CGM), 0);
      2: OutSysExMsg(@CGS, SizeOf(CGS), 0);
      3: OutSysExMsg(@CXG, SizeOf(CXG), 0);
      4: OutSysExMsg(@CGM2, SizeOf(CGM2), 0);
      5: OutSysExMsg(@CMT32, SizeOf(CMT32), 0);
      else
      begin
        midiStreamStop(Handle);
        TidyBuffers;
        if Delay <> 0 then
        begin
          SetEventCount(1);
          EnqueueShortMsg(0, Delay * 5);
          OutShortMsgs;
        end;
        midiStreamRestart(Handle);
        StreamTime := GetTime;
      end;
    end;
  end;
end;

procedure TMidiOutPort.TidyBuffers;
var
  i: Integer;
begin
  if UseRealtime then Exit;

  for i := 0 to SHORTBUFFERCOUNT - 1 do
  begin
    if i < LONGBUFFERCOUNT then
    begin
      if (fLongHeaders[i].dwFlags and MHDR_DONE) = MHDR_DONE then
        midiOutUnprepareHeader(Handle, @fLongHeaders[i], sizeof(TMidiHdr));
    end;
    if (fHeaders[i].dwFlags and MHDR_DONE) = MHDR_DONE then
      midiOutUnprepareHeader(Handle, @fHeaders[i], sizeof(TMidiHdr));
    fEvents[i] := nil;
  end;

  fLongHeaderPointer := 0;
  fHeaderPointer := 0;
  fEventCounter := 0;
end;

procedure TMidiOutPort.SetEventCount(count: Integer);
begin
  if UseRealtime then
  begin
   fRealTimeFakeCounter := count;
   Exit;
  end;

  if count = 0 then
    fEvents[fHeaderPointer] := nil
  else
    SetLength(fEvents[fHeaderPointer], count);
end;

function TMidiOutPort.GetEventCount: integer;
begin
  if UseRealtime then Result := fRealTimeFakeCounter
  else Result := Length(fEvents[fHeaderPointer]);
end;


procedure APlugin.AllNotesOff;
var
  i: integer;
  event: TThreeBytes;
begin
  if PortA.GetEventCount < 16 then PortA.SetEventCount(16);
  if PortB.GetEventCount < 16 then PortB.SetEventCount(16);
  if PortC.GetEventCount < 16 then PortC.SetEventCount(16);
  if PortD.GetEventCount < 16 then PortD.SetEventCount(16);

  event[1] := 123;
  event[2] := 0;
  event[3] := 0;

  for i := 0 to 15 do
  begin
    event[0] := MidiController + i;
    PortA.EnqueueShortMsg(DWORD(event), 0);
    PortB.EnqueueShortMsg(DWORD(event), 0);
    PortC.EnqueueShortMsg(DWORD(event), 0);
    PortD.EnqueueShortMsg(DWORD(event), 0);
  end;

  PortA.OutShortMsgs;
  PortB.OutShortMsgs;
  PortC.OutShortMsgs;
  PortD.OutShortMsgs;
end;

end.

