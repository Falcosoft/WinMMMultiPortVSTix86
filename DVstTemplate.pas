unit DVstTemplate;

interface

uses
  Windows, DVstUtils, SysUtils, DAEffect, DAEffectX, DDspUtils, DAudioEffect,
  DAudioEffectX, Forms, Messages, Classes;

const
  WM_EDITOROPEN = WM_USER + 961;
  //maxMidiEvents = 2048;

type
  TEditorForm = class of TForm;

  TParameterChangeEvent = procedure(Index: Integer) of object;

  TSetKnobModeEvent = procedure(Sender: TObject; val: Integer) of object;

  TVstCanDo = (sendVstEvents, sendVstMidiEvent, sendVstTimeInfo, receiveVstEvents, receiveVstMidiEvent, receiveVstTimeInfo, offline, plugAsChannelInsert, plugAsSend, mixDryWet, noRealTime, multipass, metapass, _1in1out, _1in2out, _2in1out, _2in2out, _2in4out, _4in2out, _4in4out, _4in8out, _8in4out, _8in8out, midiProgramNames, conformsToWindowRules, bypass);

  TVstCanDos = set of TVstCanDo;

  TVstPluginProperty = (prIsSynth, prHasVu, prHasClip, prCanMono, prCanReplacing, prProgramsAreChunks, prNoSoundinStop, prIsAsync, prExtHasBuffer, prCanDoubleReplacing);

  TVstPluginProperties = set of TVstPluginProperty;

  TVstPluginCategory = (cgUnknown, cgEffect, cgSynth, cgAnalysis, cgMastering, cgSpacializer, cgRoomFx, cgSurroundFx, cgRestoration, cgOfflineProcess, cgShell, cgGenerator);

  TVstPluginCategories = set of TVstPluginCategory;

  TCurveType = (ctLinear, ctLogarithmic, ctExponential);

  TVstParameterProperty = class
  private
    i1, i2: single;
    function Smooth(i: single): single;
  public
    min, max: single;
    curve: TCurveType;
    curveFactor: single;
    name: array[0..30] of ansichar;
    units: array[0..8] of ansichar;
    smoothingFactor: single;
  end;

  TVstProgram = class
    fPar: array of single;
    name: array[0..50] of ansichar;
  end;

  TVstTemplateEditor = class;

  TVstTemplate = class(AudioEffectX)
  private
  {InsTmp,}     OutsTmp: TArrayOfSingleArray;
    fOnEditorIdle: TNotifyEvent;
    fOnSetKnobMode: TSetKnobModeEvent;
    fOnParameterChangeEvent: TParameterChangeEvent;
    MidiEvent: VstEvents;
    numMidiEvents: integer;
    fTempo: single;
    fNumPrograms: integer;
    fNumParams: integer;
    fCanDos: TVstCanDos;
    fNumInputs: integer;
    fNumOutputs: integer;
    fID: ansistring;
    fVendorVersion: integer;
    fEffectName: ansistring;
    fVendorName: ansistring;
    fProductName: ansistring;
    fPlugCategory: TVstPluginCategory;
    fInitialDelay: integer;
    fTailSize: integer;
    fPluginProperties: TVstPluginProperties;
    fEditorNeedsUpdate: boolean;
    fBufferSize: integer;
    function GetCurProgram: integer;
    function GetPluginEditor: TVstTemplateEditor;
    procedure SetfNumInputs(const Value: integer);
    procedure SetfNumOutputs(const Value: integer);
    procedure SetfInitialDelay(const Value: integer);
    procedure SetBufferSize(const Value: integer);
  public
    EditorHandle: Thandle;
    sampleCounter: integer;
    ParameterProperties: array of TVstParameterProperty;
    Programs: array of TVstProgram;
    function getParameterEx(index: integer): single;
    procedure setParameterEx(index: integer; const Value: single; Notify: boolean = true); virtual;
   // property ParameterEx[index: integer]: single read getParameterEx write setParameterEx;
    procedure MIDI_Out(b1, b2, b3, b4: byte; offset: integer = 0);
    procedure MIDI_CC(ch, num, val: integer; offset: integer = 0);
    procedure MIDI_ChannelAftertouch(ch, val: integer; offset: integer = 0);
    procedure MIDI_NoteOff(ch, note, val: integer; offset: integer = 0);
    procedure MIDI_NoteOn(ch, note, val: integer; offset: integer = 0);
    procedure MIDI_PitchBend(ch, val: integer; offset: integer = 0);
    procedure MIDI_PitchBend2(ch, x1, x2: integer; offset: integer = 0);
    procedure MIDI_PolyAftertouch(ch, note, val: integer; offset: integer = 0);
    procedure MIDI_ProgramChange(ch, val: integer; offset: integer = 0);
    constructor Create(audioMaster: TAudioMasterCallbackFunc; numPrograms: integer; numParams: integer; EditorForm: TEditorForm);
    destructor Destroy; override;
    procedure InitializeParameters; virtual;
    procedure Process(inputs, outputs: PPSingle; sampleframes: Longint); override;
    procedure ProcessReplacing(inputs, outputs: PPSingle; sampleframes: Longint); override;
    procedure ProcessDoubleReplacing(inputs, outputs: PPDouble; sampleframes: Longint); override;
    procedure processAudio(var inputs, outputs: TArrayOfSingleArray; sampleframes: Longint); virtual;
    procedure processDoubleAudio(const inputs, outputs: TArrayOfDoubleArray; sampleframes: Longint); virtual;
    procedure processMIDI(ev: VstMidiEvent); virtual;
    procedure processSysEx(ev: VstMidiSysExEvent); virtual;
    procedure SetProgram(aProgram: Longint); override;
    function canDo(text: pansichar): longint; override;
    procedure setProgramName(name: pansichar); override;
    procedure getProgramName(name: pansichar); override;
    function processEvents(ev: PVstEvents): longint; override;
    procedure Resume; override;
    function getVendorVersion: longint; override;
    function getProductString(text: pansichar): boolean; override;
    function getEffectName(name: pansichar): boolean; override;
    function getVendorString(text: pansichar): boolean; override;
    procedure getParameterLabel(index: longint; text: pansichar); override;
    procedure getParameterName(index: longint; text: pansichar); override;
    procedure getParameterDisplay(index: longint; text: PansiChar); override;
    function getProgramNameIndexed(category, index: longint; text: pansichar): boolean; override;
    procedure setParameterOnly(index: Longint; value: Single);
    procedure setParameter(index: Longint; value: Single); override;
    function getParameter(index: Longint): Single; override;
    procedure Suspend; override;
    function getInputProperties(index: longint; properties: PVstPinProperties): boolean; override;
    function getOutputProperties(index: longint; properties: PVstPinProperties): boolean; override;
    property PluginEditor: TVstTemplateEditor read GetPluginEditor;
    property BufferSize: integer read fBuffersize write SetBufferSize;
    property OnEditorIdle: TNotifyEvent read fOnEditorIdle write fOnEditorIdle;
    property OnSetKnobMode: TSetKnobModeEvent read fOnSetKnobMode write fOnSetKnobMode;
    property editorNeedsUpdate: boolean read fEditorNeedsUpdate write fEditorNeedsUpdate;
    property canDos: TVstCanDos read fCanDos write fCanDos;
    property numInputs: integer read fNumInputs write SetfNumInputs;
    property numOutputs: integer read fNumOutputs write SetfNumOutputs;
    property UniqueID: ansistring read fID write fID;
    property EffectName: ansistring read fEffectName write fEffectName;
    property ProductName: ansistring read fProductName write fProductName;
    property VendorName: ansistring read fVendorName write fVendorName;
    property VendorVersion: integer read fVendorVersion write fVendorVersion;
    property PlugCategory: TVstPluginCategory read fPlugCategory write fPlugCategory;
    property Properties: TVstPluginProperties read fPluginProperties write fPluginProperties;
    property initialDelay: integer read fInitialDelay write SetfInitialDelay;
    property tailSize: integer read fTailSize write fTailSize;
    property CurrentProgram: integer read GetCurProgram write SetProgram;
    property Tempo: single read fTempo;
    property OnParameterChange: TParameterChangeEvent read fOnParameterChangeEvent write fOnParameterChangeEvent;
  end;

 //this is the editor class
  TVstTemplateEditor = class(AEffEditor)
  private
    r: ERect;
    useCount: Longint;
    EdForm: TEditorForm;
    systemWindow: HWnd;
    DarkModeOpenPending: Boolean;
  public
    Editor: TForm;
    function setKnobMode(val: integer): longint; override;
    constructor Create(effect: AudioEffect; EditorForm: TEditorForm); reintroduce;
    destructor Destroy; override;
    function getRect(var rect: PERect): longint; override;
    function open(ptr: Pointer): Longint; override;
    procedure close; override;
    procedure idle; override;
    procedure update; override;
  end;

implementation

uses VSTiDarkMode;

function TVstTemplate.canDo(text: pansichar): longint;
begin
  Result := -2;

  if StrComp(text, 'receiveVstEvents') = 0 then
    Result := integer(receiveVstEvents in canDos)
  else if StrComp(text, 'receiveVstMidiEvent') = 0 then
    Result := integer(receiveVstMidiEvent in canDos)
  else if StrComp(text, 'receiveVstTimeInfo') = 0 then
    Result := integer(receiveVstTimeInfo in canDos)
  else if StrComp(text, 'sendVstEvents') = 0 then
    Result := integer(sendVstEvents in canDos)
  else if StrComp(text, 'sendVstMidiEvent') = 0 then
    Result := integer(sendVstMidiEvent in canDos)
  else if StrComp(text, 'sendVstTimeInfo') = 0 then
    Result := integer(sendVstTimeInfo in canDos)
  else if StrComp(text, 'offline') = 0 then
    Result := integer(offline in canDos)
  else if StrComp(text, 'plugAsChannelInsert') = 0 then
    Result := integer(plugAsChannelInsert in canDos)
  else if StrComp(text, 'plugAsSend') = 0 then
    Result := integer(plugAsSend in canDos)
  else if StrComp(text, 'mixDryWet') = 0 then
    Result := integer(mixDryWet in canDos)
  else if StrComp(text, 'noRealTime') = 0 then
    Result := integer(noRealTime in canDos)
  else if StrComp(text, 'multipass') = 0 then
    Result := integer(multipass in canDos)
  else if StrComp(text, 'metapass') = 0 then
    Result := integer(metapass in canDos)
  else if StrComp(text, '1in1out') = 0 then
    Result := integer(_1in1out in canDos)
  else if StrComp(text, '1in2out') = 0 then
    Result := integer(_1in2out in canDos)
  else if StrComp(text, '2in1out') = 0 then
    Result := integer(_2in1out in canDos)
  else if StrComp(text, '2in2out') = 0 then
    Result := integer(_2in2out in canDos)
  else if StrComp(text, '2in4out') = 0 then
    Result := integer(_2in4out in canDos)
  else if StrComp(text, '4in2out') = 0 then
    Result := integer(_4in2out in canDos)
  else if StrComp(text, '4in4out') = 0 then
    Result := integer(_4in4out in canDos)
  else if StrComp(text, '4in8out') = 0 then
    Result := integer(_4in8out in canDos)
  else if StrComp(text, '8in4out') = 0 then
    Result := integer(_8in4out in canDos)
  else if StrComp(text, '8in8out') = 0 then
    Result := integer(_8in8out in canDos)
  else if StrComp(text, 'midiProgramNames') = 0 then
    Result := integer(midiProgramNames in canDos)
  else if StrComp(text, 'conformsToWindowRules') = 0 then
    Result := integer(conformsToWindowRules in canDos)
  else if StrComp(text, 'bypass') = 0 then
    Result := integer(bypass in canDos);

  if Result = 0 then result := -1
  else if Result = -2 then Result := 0;

end;

constructor TVstTemplate.Create(audioMaster: TAudioMasterCallbackFunc; numPrograms: integer; numParams: integer; EditorForm: TEditorForm);
var
  i: integer;
  s: ansistring;
begin
  numMidiEvents := 0;
  fNumPrograms := numPrograms;
  fNumParams := numParams;
  if fBufferSize = 0 then
    BufferSize := 2048;
  inherited Create(audioMaster, fNumPrograms, fNumParams);
 // create the programs
  SetLength(Programs, fNumPrograms);
  for i := fNumPrograms - 1 downto 0 do
  begin
    Programs[i] := TVstProgram.Create;
    StrCopy(Programs[i].Name, 'WinMM MultiPort'); // set program name
    SetLength(Programs[i].fPar, fNumParams);
    FillChar(Programs[i].fPar[0], sizeof(single), 0);
  end;
  SetLength(ParameterProperties, fNumParams);
  for i := 0 to fNumParams - 1 do
  begin
    ParameterProperties[i] := TVstParameterProperty.Create;
    ParameterProperties[i].min := 0;
    ParameterProperties[i].i1 := 0;
    ParameterProperties[i].i2 := 0;
    ParameterProperties[i].max := 1;
    ParameterProperties[i].curve := ctLinear;
    ParameterProperties[i].curveFactor := 1;
    ParameterProperties[i].smoothingFactor := 1;
    s := ansistring('Parameter ' + inttostr(i));
    StrCopy(ParameterProperties[i].name, pansichar(s));
  end;

 { MidiEvent.numEvents := 0;
  for i := 0 to maxMidiEvents - 1 do
  begin
    GetMem(MidiEvent.events[i], sizeof(VstMidiEvent));
    FillChar(MidiEvent.events[i]^, sizeof(VstMidiEvent), 0);
    PVstMidiEvent(MidiEvent.events[i])^.vType := 1;
    PVstMidiEvent(MidiEvent.events[i])^.byteSize := 24;
  end; }

 // create the editor window
  if EditorForm <> nil then
    Editor := TVstTemplateEditor.Create(Self, EditorForm);

  Randomize;
  Suspend;

  s := fID;
  while length(s) < 4 do
    s := s + ' ';
  setUniqueID(FourCharToLong(s[1], s[2], s[3], s[4]));

  hasVu(prHasVu in fPluginProperties);
  isSynth(prIsSynth in fPluginProperties);
  hasClip(prHasClip in fPluginProperties);
  canMono(prCanMono in fPluginProperties);
  canProcessReplacing(prCanReplacing in fPluginProperties);
  programsAreChunks(prProgramsAreChunks in fPluginProperties);
  canDoubleReplacing(prCanDoubleReplacing in fPluginProperties);
  hasExternalBuffer(prExtHasBuffer in fPluginProperties);
  wantAsyncOperation(prIsAsync in fPluginProperties);
  noTail(prNoSoundinStop in fPluginProperties);
  setNumInputs(fNumInputs);
  setNumOutputs(fNumOutputs);
  SetInitialDelay(fInitialDelay);
  setProgram(0);
  fEditorNeedsUpdate := true;
  InitializeParameters;
end;

destructor TVstTemplate.Destroy;
var
  i: integer;
begin
 {for i := 0 to maxMidiEvents - 1 do
    FreeMem(MidiEvent.events[i]);}
  for i := 0 to fNumPrograms - 1 do
    SetLength(Programs[i].fPar, 0);
  for i := 0 to fNumPrograms - 1 do
    Programs[i].Free;
  for i := 0 to fNumParams - 1 do
    ParameterProperties[i].Free;
  SetLength(Programs, 0);
  SetLength(ParameterProperties, 0);
  inherited Destroy;
end;

procedure TVstTemplate.setProgram(aProgram: Longint);
var
  i: integer;
begin
  if (aProgram < 0) or (aProgram > fNumPrograms - 1) then
    exit;
  curProgram := aProgram;
  for i := 0 to fNumParams - 1 do
    SetParameter(i, programs[curProgram].fpar[i]);  // falco causes Munt problem and don't need in case of 1 program...
  fEditorNeedsUpdate := true;
end;

procedure TVstTemplate.setProgramName(name: pansichar);
begin
  StrCopy(programs[curProgram].name, name);
  fEditorNeedsUpdate := true;
end;

procedure TVstTemplate.getProgramName(name: pansichar);
begin
  StrCopy(name, programs[curProgram].name)
end;

procedure TVstTemplate.Suspend;
begin
end;

procedure TVstTemplate.setParameterOnly(index: Longint; value: Single);
begin
  if (value > 1) then
    value := 1
  else if (value < 0) then
    value := 0;
  if (index >= fNumParams) or (index < 0) or (not assigned(programs)) then
    exit;
  programs[curProgram].fPar[index] := value;
  fEditorNeedsUpdate := true;
end;


procedure TVstTemplate.setParameter(index: Longint; value: Single);
begin
  if (value > 1) then
    value := 1
  else if (value < 0) then
    value := 0;
  if (index >= fNumParams) or (index < 0) or (not assigned(programs)) then
    exit;
  programs[curProgram].fPar[index] := value;
  fEditorNeedsUpdate := true;
  if Assigned(OnParameterChange) then
    OnParameterChange(Index);
end;

function TVstTemplate.getParameter(index: Longint): Single;
begin
  if (index >= fNumParams) or (index < 0) or (not assigned(programs)) then
    result := 0
  else
    result := programs[curProgram].fPar[index];
end;

{$IFDEF WIN32}
procedure FpInit; assembler;
asm
        fnclex
        fninit
end;
{$ENDIF}

function TVstTemplate.getParameterEx(index: integer): single;
var
  s: single;
begin

//{$IFDEF WIN32}
//  FpInit;
//{$ENDIF}

  s := getParameter(index);

  case ParameterProperties[index].curve of
    ctLogarithmic:
      s := exp(s * ln(ParameterProperties[index].curveFactor + 1)) - 1;
    ctExponential:
      s := ln(ParameterProperties[index].curveFactor * s + 1) / ln(ParameterProperties[index].curveFactor + 1);
  else

  end;
  Result := ParameterProperties[index].Smooth(s * (ParameterProperties[index].max - ParameterProperties[index].min) + ParameterProperties[index].min);

 //{$IFDEF WIN32}
 // Set8087CW(Default8087CW or $3F);
 //{$ENDIF}

end;

procedure TVstTemplate.setParameterEx(index: integer; const Value: single; Notify: boolean = true);
var
  s: single;
begin
  s := (value - ParameterProperties[index].min) / (ParameterProperties[index].max - ParameterProperties[index].min);
  case ParameterProperties[index].curve of
    ctLogarithmic:
      s := ln(ParameterProperties[index].curveFactor * s + 1) / ln(ParameterProperties[index].curveFactor + 1);
    ctExponential:
      s := exp(s * ln(ParameterProperties[index].curveFactor + 1)) - 1;
  else

  end;

  if Notify then
  setParameter(index, s)
  else
  setParameterOnly(index, s);

  setParameterAutomated(index, s);
  //if Assigned(OnParameterChange) then
  //  OnParameterChange(Index);  //falco: it's already called in setParameterAutomated->setParameter...
end;

procedure TVstTemplate.process(inputs, outputs: PPSingle; sampleFrames: Longint);
var
  Ins: TArrayOfSingleArray absolute inputs;
  Outs: TArrayOfSingleArray absolute outputs;
  i, j: Integer;
begin
  if not Assigned(outputs) then
    exit;

 //fTempo := TempoAt(0) / 10000; // get current bpm tempo from host
 //InsTmp := nil;
  OutsTmp := nil;
  SetLength(OutsTmp, fNumOutputs, sampleFrames);
 //SetLength(InsTmp, fNumInputs, sampleFrames);

 //for j := 0 to fNumOutputs - 1 do
 // FillChar(OutsTmp[j][0], sampleFrames, 0);  //Dynamic array elements initialized to 0 by SetLength

 //for j := 0 to fNumInputs - 1 do
 // Move(Ins[j][0], InsTmp[j][0], sampleFrames * Sizeof(Single));   //no inputs in case of VSTi...

  processAudio(PArrayOfSingleArray(nil)^, OutsTmp, sampleFrames);

  for j := 0 to fNumOutputs - 1 do
    for i := 0 to sampleFrames - 1 do
      Outs[j, i] := Outs[j, i] + OutsTmp[j, i];

 {if numMidiEvents > 0 then
 begin
  MidiEvent.numEvents := numMidiEvents;
  sendVstEventsToHost(@MidiEvent);
  numMidiEvents := 0;
 end; }
end;

procedure TVstTemplate.ProcessReplacing(inputs, outputs: PPSingle; sampleFrames: Longint);
begin
 {
 //fTempo := TempoAt(0) / 10000; // get current bpm tempo from host
 InsTmp := nil;
 OutsTmp := nil;
 SetLength(InsTmp, fNumInputs, sampleFrames);
 SetLength(OutsTmp, fNumOutputs, sampleFrames);

 //for j := 0 to fNumOutputs - 1 do
 // FillChar(OutsTmp[j][0], sampleFrames, 0);

 for j := 0 to fNumInputs - 1 do
  Move(Ins[j][0], InsTmp[j][0], sampleFrames * Sizeof(Single));

 processAudio(InsTmp, OutsTmp, sampleFrames);

 for j := 0 to fNumOutputs - 1 do
  Move(OutsTmp[j][0], Outs[j][0], sampleFrames * Sizeof(Single));

 if numMidiEvents > 0 then
 begin
  MidiEvent.numEvents := numMidiEvents;
  sendVstEventsToHost(@MidiEvent);
  numMidiEvents := 0;
 end; }
end;

procedure TVstTemplate.ProcessDoubleReplacing(inputs, outputs: PPDouble; sampleFrames: Longint);
begin
end;

function TVstTemplate.getInputProperties(index: longint; properties: PVstPinProperties): boolean;
begin
  Result := false;
  if (index < fNumInputs) then
  begin
  // set name of input channel:
    StrPCopy(properties^.vLabel, ansistring('Input #' + inttostr(index + 1)));
  // activate input channel:
    properties^.flags := kVstPinIsActive;
  // make channel stereo bound (2-channel signal):
    properties^.flags := properties^.flags or kVstPinIsStereo;
    Result := true;
  end;
end;

function TVstTemplate.getOutputProperties(index: longint; properties: PVstPinProperties): boolean;
begin
  Result := false;
  if (index < fNumOutputs) then
  begin
  // set name of output channel:
    StrPCopy(properties^.vLabel, ansistring('Output #' + inttostr(index + 1)));
  // activate output channel:
    properties^.flags := kVstPinIsActive;
  // make channel stereo bound (2-channel signal):
    properties^.flags := properties^.flags or kVstPinIsStereo;
    Result := true;
  end;
end;

function TVstTemplate.getProgramNameIndexed(category, index: longint; text: pansichar): boolean;
begin
  Result := false;
  if not assigned(text) then exit;
  if (index < fNumPrograms) then
  begin
    StrCopy(text, programs[index].name);
    Result := true;
  end;
end;

procedure TVstTemplate.getParameterName(index: longint; text: pansichar);
begin
  if not assigned(text) then exit;
  if (index >= fNumParams) then
    StrPCopy(text, 'undefined')
  else
    StrCopy(text, ParameterProperties[index].name);
end;

procedure TVstTemplate.getParameterDisplay(index: longint; text: PansiChar);
begin
  if not assigned(text) then exit;
  if (index >= fNumParams) then
    StrPCopy(text, 'undefined')
  else
    float2string(getParameterEx(index), text);
end;

procedure TVstTemplate.getParameterLabel(index: longint; text: pansichar);
begin
  if not assigned(text) then exit;
  if (index >= fNumParams) then
    StrPCopy(text, 'undefined')
  else
    StrCopy(text, ParameterProperties[index].units);
end;

function TVstTemplate.getEffectName(name: pansichar): boolean;
begin
  Result := false;
  if not assigned(name) then exit;
  StrPCopy(name, fEffectName);
  Result := true;
end;

function TVstTemplate.getVendorString(text: pansichar): boolean;
begin
  Result := false;
  if assigned(text) then
  begin
    StrPCopy(text, fVendorName);
    Result := true;
  end;
end;

function TVstTemplate.getProductString(text: pansichar): boolean;
begin
  Result := false;
  if assigned(text) then
  begin
    StrPCopy(text, fEffectName);
    Result := true;
  end;
end;

function TVstTemplate.getVendorVersion: longint;
begin
  Result := fVendorVersion;
end;

function TVstTemplate.processEvents(ev: PVstEvents): longint;
var
  i: integer;
begin
  for i := 0 to ev^.numEvents - 1 do
  begin
    if (ev^.events[i].vtype = kVstMidiType) then
      processMidi(PVstMidiEvent(ev^.events[i])^)
    else if (ev^.events[i].vtype = kVstSysExType) then
      processSysEx(PVstMidiSysexEvent(ev^.events[i])^);
  end;
  Result := 1;
end;

procedure TVstTemplate.Resume;
begin
 // important for all plugins that want to receive MIDI!
  wantEvents(1);
end;

function TVstTemplate.GetPluginEditor: TVstTemplateEditor;
begin
  Result := Editor as TVstTemplateEditor;
end;

procedure TVstTemplate.MIDI_Out(b1, b2, b3, b4: byte; offset: integer);
begin
 { with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := b1;
    midiData[1] := b2;
    midiData[2] := b3;
    midiData[3] := b4;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_CC(ch, num, val: integer; offset: integer = 0);
begin
 { with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := $B0 + ch;
    midiData[1] := num;
    midiData[2] := val;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_ChannelAftertouch(ch, val: integer; offset: integer = 0);
begin
 { with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := $D0 + ch;
    midiData[1] := val;
    midiData[2] := 0;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_NoteOff(ch, note, val: integer; offset: integer = 0);
begin
  {with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := $80 + ch;
    midiData[1] := note;
    midiData[2] := val;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_NoteOn(ch, note, val: integer; offset: integer = 0);
begin
 { with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := $90 + ch;
    midiData[1] := note;
    midiData[2] := val;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_PitchBend(ch, val: integer; offset: integer = 0);
//var
//  a, b: integer;
begin
 { with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    a := (val div 128) + 64;
    b := (val div 128);
    b := val - b * 128;
    midiData[0] := $E0 + ch;
    midiData[1] := b;
    midiData[2] := a;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_PitchBend2(ch, x1, x2: integer; offset: integer = 0);
begin
 { with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := $E0 + ch;
    midiData[1] := x1;
    midiData[2] := x2;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_PolyAftertouch(ch, note, val: integer; offset: integer = 0);
begin
 { with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := $A0 + ch;
    midiData[1] := note;
    midiData[2] := val;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;

procedure TVstTemplate.MIDI_ProgramChange(ch, val: integer; offset: integer = 0);
begin
{  with PVstMidiEvent(MidiEvent.events[numMidiEvents])^ do
  begin
    midiData[0] := $D0 + ch;
    midiData[1] := val;
    midiData[2] := 0;
    deltaframes := offset;
    if numMidiEvents < maxMidiEvents - 1 then
      inc(numMidiEvents);
  end; }
end;


procedure TVstTemplate.processMIDI(ev: VstMidiEvent);
begin
end;

procedure TVstTemplate.processSysEx(ev: VstMidiSysExEvent);
begin
end;

function TVstTemplate.GetCurProgram: integer;
begin
  result := CurProgram;
end;

procedure TVstTemplate.processAudio(var inputs, outputs: TArrayOfSingleArray; sampleframes: Integer);
begin
end;

procedure TVstTemplate.processDoubleAudio(const inputs, outputs: TArrayOfDoubleArray; sampleframes: Integer);
begin
end;

// TVstTemplateEditor

constructor TVstTemplateEditor.Create(effect: AudioEffect; EditorForm: TEditorForm);
begin
  inherited Create(effect);
  EdForm := EditorForm;
  useCount := 0;
end;

destructor TVstTemplateEditor.Destroy;
begin
  if assigned(Editor) then
  begin
    Editor.Free;
    Editor := nil;
    systemWindow := 0;
  end;
  inherited Destroy;
end;

function TVstTemplateEditor.getRect(var rect: PERect): longint;
begin
  r.top := 0;
  r.left := 0;
  if assigned(Editor) then
  begin
    r.bottom := Editor.ClientHeight;
    r.right := Editor.ClientWidth;
  end;
  rect := @r;
  Result := 1;
end;

function TVstTemplateEditor.Open(ptr: Pointer): Longint;
var
  Vendor, Product: array[0..127] of AnsiChar;
begin
  systemWindow := HWnd(ptr);
  Inc(useCount);
  if (useCount = 1) or (not assigned(Editor)) then
  begin
    if Assigned(Effect) then
    begin
      FillChar(Vendor, SizeOf(Vendor), 0);
      FillChar(Product, SizeOf(Product), 0);
      if TVstTemplate(Effect).getHostVendorString(@Vendor[0]) and
        TVstTemplate(Effect).getHostProductString(@Product[0]) then
      begin
        Vendor[High(Vendor)] := #0;
        Product[High(Product)] := #0;
        DetectPluginHost(AnsiString(PAnsiChar(@Vendor[0])),
          AnsiString(PAnsiChar(@Product[0])));
      end;
    end;
    InitializePluginDarkMode;
    Editor := EdForm.CreateParented(systemWindow);
    InstallPluginDarkModeMenu(Editor);
    Editor.SetBounds(0, 0, Editor.Width, Editor.Height);
    Editor.Visible := True;
    DarkModeOpenPending := True;
    PostMessage(Editor.Handle, WM_EDITOROPEN, integer(fEffect), 0);
  end;
  Result := 1;
end;

function TVstTemplateEditor.setKnobMode(val: integer): longint;
begin
  Result := 0;
  if Assigned(TVstTemplate(Effect).OnSetKnobMode) then
  begin
      TVstTemplate(Effect).OnSetKnobMode(self.Editor, val);
      Result := 1;
  end;
end;

procedure TVstTemplateEditor.Close;
begin
  dec(useCount);
  if useCount <= 0 then
  begin
    useCount := 0;
    Editor.Free;
    Editor := nil;
    systemWindow := 0;
  end;
end;

procedure TVstTemplateEditor.Idle;
begin
  if not Assigned(Editor) then
    exit;
  RefreshPluginDarkMode;
  if Assigned(Effect) then
    if Assigned(TVstTemplate(Effect).OnEditorIdle) then
      TVstTemplate(Effect).OnEditorIdle(self.Editor);
  if DarkModeOpenPending and Assigned(Editor) then
    DarkModeOpenPending := not FinishPluginEditorOpen(Editor);
end;

procedure TVstTemplateEditor.Update;
begin
  if not Assigned(Editor) then
    exit;
end;

procedure TVstTemplate.InitializeParameters;
begin
 //
end;

procedure TVstTemplate.setfNumInputs(const Value: integer);
begin
  fNumInputs := Value;
  SetNumInputs(Value);
  ioChanged;
end;

procedure TVstTemplate.setfNumOutputs(const Value: integer);
begin
  fNumOutputs := Value;
  SetNumOutputs(fNumOutputs);
  ioChanged;
end;

procedure TVstTemplate.SetfInitialDelay(const Value: integer);
begin
  fInitialDelay := Value;
  SetInitialDelay(fInitialDelay);
  ioChanged;
end;

procedure TVstTemplate.SetBufferSize(const Value: integer);
begin
  fBufferSize := Value;
 //InsTmp := nil;
  OutsTmp := nil;
  SetLength(OutsTmp, fNumOutputs, fBufferSize);
 //SetLength(InsTmp, fNumInputs, fBufferSize);
end;

{ TVstParameterProperty }

function TVstParameterProperty.Smooth(i: single): single;
begin
  i1 := i1 + SmoothingFactor * (i - i1);
  i2 := i2 + SmoothingFactor * (i1 - i2);
  Result := i2;
end;

end.

