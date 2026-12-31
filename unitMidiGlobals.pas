unit unitMidiGlobals;

interface

uses classes, consts, windows, messages, math;

const
//  WM_MIDIMSG = WM_APP + 666;
  //Midiiterator sends this message to form contains midiplayer. Useful for Tkeys;

  BitsPerInt = SizeOf(Integer) * 8;

  midiNoteOff 	        = $80;
  midiNoteOn            = $90;
  midiKeyAftertouch 	= $a0;
  midiController 	= $b0;
  midiProgramChange 	= $c0;
  midiChannelAftertouch = $d0;
  midiPitchBend 	= $e0;
  midiSysex       	= $f0;
  midiPort          = $f5;
  midiSysexCont		= $f7;
  midiMeta		= $ff;

  midiStatusMask	= $f0;
  midiStatus		= $80;
  midiChannelMask	= $0f;

 { metaSeqno		= $00;
  metaText		= $01;
  metaCopyright		= $02;
  metaTrackName		= $03;
  metaInstrumentName	= $04;
  metaLyric		= $05;
  metaMarker		= $06;
  metaCuePoint		= $07;
  metaProgramName		= $08;
  metaDeviceName		= $09;
  metaMiscText2		= $0a;
  metaMiscText3		= $0b;
  metaMiscText4		= $0c;
  metaMiscText5		= $0d;
  metaMiscText6		= $0e;
  metaMiscText7		= $0f;
  metaChannelPref	= $20;
  metaMIDIPort  	= $21;
  metaTrackEnd		= $2f;
  metaTempoChange	= $51;
  metaSMPTE		= $54;
  metaTimeSig		= $58;
  metaKeySig		= $59;
  metaSequencer		= $7f; }


 CGM:array [0..5] of byte = ($F0,$7E,$7F,$09,$01,$F7);
 CGS:array [0..10] of byte = ($F0,$41,$10,$42,$12,$40,$00,$7F,$00,$41,$F7);
 CGM2:array [0..5] of byte = ($F0,$7E,$7F,$09,$03,$F7);
 CXG:array [0..8] of byte = ($F0,$43,$10,$4C,$00,$00,$7E,$00,$F7);
 CSC88:array [0..10] of byte = ($F0,$41,$10,$42,$12,$00,$00,$7F,$00,$01,$F7);
 CMT32:array [0..7] of byte = ($F0,$41,$10,$16,$12,$7F,$01,$F7);

 {CNX:array [0..9] of byte = ($50,$2C,$20,$7E,$1F,$00,$00,$7F,$00,$F7); }
 CGMVOL: array[0..4] of byte = ($F0,$7F,$7F,$04,$01);
 FSOFTRESET: array[0..4] of byte = ($F0,$66,$66,$00,$F7);

type
  TTrack = 0..255;
  TChannel = 0..15;
  TNote = 0..127; 
  TController = 0..127;
  TPatchNo = 0..127;
  TBankNo = 0..127;
  TControllerValue = 0..127;
  TScale = array[0..131] of byte;
  PScale = ^Tscale;

  TMyBits = class(TObject)
  private
    FSize: Integer;
    FBits: Pointer;
    procedure Error;
    procedure SetSize(Value: Integer);
    procedure SetBit(Index: Integer; Value: Boolean);
    function GetBit(Index: Integer): Boolean;
  public
    destructor Destroy; override;
    procedure Reset;
    function IsAllZero: Boolean;
    property Bits[Index: Integer]: Boolean read GetBit write SetBit; default;
    property Size: Integer read FSize write SetSize;
  end;

//---------------------------------------------------------------------------
// Four byte MIDI message.  (No running status, but Note off may be Note on
//                           with zero velocity )

  TEventData = packed record    // ** nb takes only 4 bytes
  status, b2, b3, dummy: byte;
  end;
  PEventData = ^TEventData;

//---------------------------------------------------------------------------
// Midi event
  PMidiEventData = ^TMidiEventData;
  TMidiEventData = packed record // ** nb takes 11 bytes
    pos : LongInt;               // Position in ticks from start of song.
    sysexSize : word;            // Size of sysex or meta message
    data : TEventData;           // Event data
   // OnOffEvent : PMidiEventData; //falco :unecessary space holder escpedially under 64 bit. Needed only for clipboard operations.
  end;

 { TMidiEventClipboardHeader = packed record
    noEvents, startPosn : Integer;
  end;
  PMidiEventClipboardHeader = ^TMidiEventClipboardHeader; }


{const
  ControllerNames : array [TController] of string [20] = (
  '',              'Mod. Wheel',        'Breath Controller',           '',
  'Foot Control',  'Portamento Time',   'Data Entry Slider',           'Volume',
  'Balance',       '',                  'Pan',                         'Expression',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  'Sustain',       'Portamento',        'Sostenuto',                   'Soft Pedal',
  'General 4',     'Hold 2',            '',                   			  '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  'General 5',     'General 6',         'General 7',                   'General 8',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  'Tremolo Depth', 'Chorus Depth',      'Detune',                      'Phaser Depth',
  'Data Entry +1', 'Data Entry -1',     'Non reg lsb',                 'Non reg msb',
  'Reg msb',       'Reg lsb',           '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              '',                  '',                            '',
  '',              'Reset Controllers', 'Local Mode',                  'All Notes Off',
  'Omni Mode Off', 'Omni Mode On',      'Mono Mode On',                '');  }

//function AdjustForTimesig (n, beatDiv : Integer) : Integer;
function UnAdjustForTimesig (n : double; beatDiv : Integer) : double;
function GetBPM (tempo:double; beatDiv : Integer) : double;
function SwapLong (value : LongInt) : LongInt;
function GetNoteName (Note : Word) : string;

implementation

uses sysutils;


{ TMyBits }

destructor TMyBits.Destroy;
begin
  SetSize(0);
  inherited Destroy;
end;

procedure TMyBits.Error;
begin
  raise EBitsError.CreateRes(@SBitsIndexError);
end;

procedure TMyBits.SetSize(Value: Integer);
var
  NewMem: Pointer;
  NewMemSize: Integer;
  OldMemSize: Integer;

  function Min(X, Y: Integer): Integer;
  begin
    Result := X;
    if X > Y then Result := Y;
  end;

begin
  if Value <> Size then
  begin
    if Value < 0 then Error;
    NewMemSize := ((Value + BitsPerInt - 1) div BitsPerInt) * SizeOf(Integer);
    OldMemSize := ((Size + BitsPerInt - 1) div BitsPerInt) * SizeOf(Integer);
    if NewMemSize <> OldMemSize then
    begin
      NewMem := nil;
      if NewMemSize <> 0 then
      begin
        GetMem(NewMem, NewMemSize);
        FillChar(NewMem^, NewMemSize, 0);
      end;
      if OldMemSize <> 0 then
      begin
        if NewMem <> nil then
          Move(FBits^, NewMem^, Min(OldMemSize, NewMemSize));
        FreeMem(FBits, OldMemSize);
      end;
      FBits := NewMem;
    end;
    FSize := Value;
  end;
end;

procedure TMyBits.Reset;
var
 MemSize: Integer;
begin
  MemSize := ((FSize + BitsPerInt - 1) div BitsPerInt) * SizeOf(Integer);
  FillChar(Fbits^, MemSize, 0);
end;

procedure TMyBits.SetBit(Index: Integer; Value: Boolean); assembler;
{$IFDEF WIN64}
asm
        CMP     Index,[RCX].FSize
        JAE     @@Size

@@1:    MOV     RAX,[RCX].FBits
        OR      Value,Value
        JZ      @@2
        BTS     [RAX],Index
        RET

@@2:    BTR     [RAX],Index
        RET

@@Size: CMP     Index,0
        JL      TBits.Error
        PUSH    RCX
        PUSH    RDX
        PUSH    R8
        INC     Index
        CALL    TBits.SetSize
        POP     R8
        POP     RDX
        POP     RCX
        JMP     @@1
end;
{$ELSE}
asm
        CMP     Index,[EAX].FSize
        JAE     @@Size

@@1:    MOV     EAX,[EAX].FBits
        OR      Value,Value
        JZ      @@2
        BTS     [EAX],Index
        RET

@@2:    BTR     [EAX],Index
        RET

@@Size: CMP     Index,0
        JL      TBits.Error
        PUSH    Self
        PUSH    Index
        PUSH    ECX {Value}
        INC     Index
        CALL    TBits.SetSize
        POP     ECX {Value}
        POP     Index
        POP     Self
        JMP     @@1
end;
{$ENDIF}

function TMyBits.GetBit(Index: Integer): Boolean; assembler;
{$IFDEF WIN64}
asm
        CMP     Index,[RCX].FSize
        JAE     TBits.Error
        MOV     RAX,[RCX].FBits
        BT      [RAX],Index
        SBB     RAX,RAX
        AND     RAX,1
end;
{$ELSE}
asm
        CMP     Index,[EAX].FSize
        JAE     TBits.Error
        MOV     EAX,[EAX].FBits
        BT      [EAX],Index
        SBB     EAX,EAX
        AND     EAX,1
end;
{$ENDIF}

function TMyBits.IsAllZero: Boolean;
var
  i, MemSize: integer;
  pt: PINT64;
begin
  Result := True;
  pt := FBits;
  MemSize := ((FSize + BitsPerInt - 1) shr 5) * SizeOf(Integer);

  for i := 0 to (MemSize shr 3) - 1 do
  begin
   if pt^ <> 0 then
   begin
    Result := False;
    Exit;
   end;
   Inc(pt);
  end;
end;

(*---------------------------------------------------------------------*
 | function SwapLong () : LongInt;                                     |
 |                                                                     |
 | Byte swaps a four-byte integer eg: $01020304 becomes $04030201      |
 |                                                                     |
 | Parameters:                                                         |
 |   value : LongInt      The integer to swap                          |
 |                                                                     |
 | The function returns the swapped integer                            |
 *---------------------------------------------------------------------*)
function SwapLong (value : LongInt) : LongInt;
var
  r : packed record case Integer of
    1 : (a : byte; b : word; c : byte);
    2 : (l : longint);
  end;
  t : byte;

begin
  r.l := value;
  r.b := swap (r.b);
  t := r.a; r.a := r.c; r.c := t;
  result := r.l;
end;


{function AdjustForTimesig (n, beatDiv : Integer) : Integer;
begin
  if BeatDiv > 2 then
    result := n shr (BeatDiv - 2)
  else
    if BeatDiv < 2 then
      result := n shl (2 - BeatDiv)
    else
      result := n;
end; }



function UnAdjustForTimesig (n : double; beatDiv : Integer) : double;
begin
  if BeatDiv > 2 then
    result := n * (1 shl (BeatDiv - 2))
  else
    if BeatDiv < 2 then
      result := n / (1 shl (2 - BeatDiv))
    else
      result := n;
end;

function GetBPM (tempo : double; beatDiv : Integer) : double;
begin
  result := UnAdjustForTimesig (60000 / tempo, beatDiv);
end;

function GetNoteName (Note : Word) : string;
var
  ch : char;
  Octave : Integer;
begin
  //Octave := DivMod16(Note, 12, Note);   //falco optimized
  Octave := Note div 12;
  Note := Note mod 12;
  case Note of
    0, 1 : ch := 'C';
    2, 3 : ch := 'D';
    4 : ch := 'E';
    5, 6 : ch := 'F';
    7, 8 : ch := 'G';
    9, 10 : ch := 'A';
    11 : ch := 'B';
    else ch := '?'
  end;

  if Note in [1, 3, 6, 8, 10] then
    result := ch + '#' + IntToStr (Octave)
  else
    result := ch + IntToStr (Octave);
end;

initialization

finalization

end.
