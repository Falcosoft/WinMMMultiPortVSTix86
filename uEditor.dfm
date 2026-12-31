object PluginEditorWindow: TPluginEditorWindow
  Left = 250
  Top = 134
  BorderIcons = [biSystemMenu]
  BorderStyle = bsNone
  Caption = 'WinMM Multi Port VSTi'
  ClientHeight = 392
  ClientWidth = 624
  Color = clWindow
  Ctl3D = False
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clMenuText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Scaled = False
  ShowHint = True
  Visible = True
  OnCreate = FormCreate
  PixelsPerInch = 96
  TextHeight = 13
  object Label2: TLabel
    Left = 236
    Top = 364
    Width = 151
    Height = 13
    Caption = 'VST is a trademark of Steinberg'
  end
  object Label5: TLabel
    Left = 147
    Top = 344
    Width = 330
    Height = 13
    Cursor = crHandPoint
    Alignment = taCenter
    Caption = 'WinMM MultiPort VSTi 1.1 x86 by Zoltan Bacsko (Falcosoft)'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clMenuText
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = [fsBold, fsUnderline]
    ParentFont = False
    OnClick = Label5Click
  end
  object lbltrans: TLabel
    Left = 159
    Top = 300
    Width = 63
    Height = 13
    Caption = 'Transpose: 0'
  end
  object Label1: TLabel
    Left = 100
    Top = 20
    Width = 30
    Height = 13
    Caption = 'Port A'
  end
  object Label3: TLabel
    Left = 100
    Top = 76
    Width = 29
    Height = 13
    Caption = 'Port B'
  end
  object Label4: TLabel
    Left = 100
    Top = 132
    Width = 30
    Height = 13
    Caption = 'Port C'
  end
  object Label6: TLabel
    Left = 100
    Top = 188
    Width = 30
    Height = 13
    Caption = 'Port D'
  end
  object Label7: TLabel
    Left = 235
    Top = 20
    Width = 59
    Height = 13
    Caption = 'Midi Out API'
  end
  object Label8: TLabel
    Left = 345
    Top = 20
    Width = 44
    Height = 13
    Caption = 'Channels'
  end
  object Label9: TLabel
    Left = 428
    Top = 20
    Width = 51
    Height = 13
    Caption = 'Delay (ms)'
  end
  object Shape1: TShape
    Tag = 1
    Left = 10
    Top = 44
    Width = 17
    Height = 6
    Hint = 'Click to make this the actual Port'
    Brush.Color = clBlack
  end
  object Shape2: TShape
    Tag = 2
    Left = 10
    Top = 100
    Width = 17
    Height = 6
    Hint = 'Click to make this the actual Port'
    Brush.Color = clBlack
  end
  object Shape3: TShape
    Tag = 3
    Left = 10
    Top = 156
    Width = 17
    Height = 6
    Hint = 'Click to make this the actual Port'
    Brush.Color = clBlack
  end
  object Shape4: TShape
    Tag = 4
    Left = 10
    Top = 212
    Width = 17
    Height = 6
    Hint = 'Click to make this the actual Port'
    Brush.Color = clBlack
  end
  object Label10: TLabel
    Left = 541
    Top = 13
    Width = 34
    Height = 13
    Caption = 'Volume'
  end
  object Label11: TLabel
    Left = 32
    Top = 258
    Width = 77
    Height = 13
    Caption = 'Actual Channels'
  end
  object Label12: TLabel
    Left = 522
    Top = 258
    Width = 53
    Height = 13
    Caption = 'Reset type'
  end
  object par0: TScrollBar
    Left = 159
    Top = 316
    Width = 304
    Height = 17
    Max = 24
    PageSize = 0
    Position = 12
    TabOrder = 0
    OnChange = par0Change
  end
  object cbOutputPortA: TComboBox
    Tag = 1
    Left = 32
    Top = 36
    Width = 174
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    PopupMenu = PopupMenu1
    TabOrder = 1
    OnChange = cbOutputPortAChange
  end
  object cbOutputPortB: TComboBox
    Tag = 2
    Left = 32
    Top = 92
    Width = 174
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    PopupMenu = PopupMenu1
    TabOrder = 2
    OnChange = cbOutputPortAChange
  end
  object cbOutputPortC: TComboBox
    Tag = 3
    Left = 32
    Top = 148
    Width = 174
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    PopupMenu = PopupMenu1
    TabOrder = 3
    OnChange = cbOutputPortAChange
  end
  object cbOutputPortD: TComboBox
    Tag = 4
    Left = 32
    Top = 204
    Width = 174
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    PopupMenu = PopupMenu1
    TabOrder = 4
    OnChange = cbOutputPortAChange
  end
  object Button1: TButton
    Left = 243
    Top = 272
    Width = 138
    Height = 25
    Caption = 'Reset/Resync All Synths'
    TabOrder = 5
    OnClick = Button1Click
  end
  object cbApiA: TComboBox
    Tag = 1
    Left = 220
    Top = 36
    Width = 96
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 6
    OnChange = cbApiAChange
    Items.Strings = (
      'Stream API'
      'Real Time API')
  end
  object cbApiB: TComboBox
    Tag = 2
    Left = 220
    Top = 92
    Width = 96
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 7
    OnChange = cbApiAChange
    Items.Strings = (
      'Stream API'
      'Real Time API')
  end
  object cbApiC: TComboBox
    Tag = 3
    Left = 220
    Top = 148
    Width = 96
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 8
    OnChange = cbApiAChange
    Items.Strings = (
      'Stream API'
      'Real Time API')
  end
  object cbApiD: TComboBox
    Tag = 4
    Left = 220
    Top = 204
    Width = 96
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 9
    OnChange = cbApiAChange
    Items.Strings = (
      'Stream API'
      'Real Time API')
  end
  object cbChsA: TComboBox
    Tag = 1
    Left = 330
    Top = 36
    Width = 84
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 10
    OnChange = cbChsAChange
    Items.Strings = (
      'Ch 01 - 16'
      'Ch 17 - 32'
      'Ch 33 - 48'
      'Ch 49 - 64'
      'Even (2..16)'
      'Odd (1..15)'
      'Custom')
  end
  object cbChsB: TComboBox
    Tag = 2
    Left = 330
    Top = 92
    Width = 84
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 11
    OnChange = cbChsAChange
    Items.Strings = (
      'Ch 01 - 16'
      'Ch 17 - 32'
      'Ch 33 - 48'
      'Ch 49 - 64'
      'Even (2..16)'
      'Odd (1..15)'
      'Custom')
  end
  object cbChsC: TComboBox
    Tag = 3
    Left = 330
    Top = 148
    Width = 84
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 12
    OnChange = cbChsAChange
    Items.Strings = (
      'Ch 01 - 16'
      'Ch 17 - 32'
      'Ch 33 - 48'
      'Ch 49 - 64'
      'Even (2..16)'
      'Odd (1..15)'
      'Custom')
  end
  object cbChsD: TComboBox
    Tag = 4
    Left = 330
    Top = 204
    Width = 84
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 13
    OnChange = cbChsAChange
    Items.Strings = (
      'Ch 01 - 16'
      'Ch 17 - 32'
      'Ch 33 - 48'
      'Ch 49 - 64'
      'Even (2..16)'
      'Odd (1..15)'
      'Custom')
  end
  object UpDown1: TUpDown
    Tag = 1
    Left = 468
    Top = 36
    Width = 17
    Height = 19
    Associate = Edit1
    Min = 0
    Max = 999
    Increment = 5
    Position = 0
    TabOrder = 15
    Thousands = False
    Wrap = True
  end
  object Edit1: TEdit
    Tag = 1
    Left = 428
    Top = 36
    Width = 40
    Height = 19
    MaxLength = 3
    TabOrder = 14
    Text = '0'
    OnChange = Edit1Change
  end
  object Edit2: TEdit
    Tag = 2
    Left = 428
    Top = 92
    Width = 40
    Height = 19
    MaxLength = 3
    TabOrder = 16
    Text = '0'
    OnChange = Edit1Change
  end
  object UpDown2: TUpDown
    Tag = 2
    Left = 468
    Top = 92
    Width = 16
    Height = 19
    Associate = Edit2
    Min = 0
    Max = 999
    Increment = 5
    Position = 0
    TabOrder = 17
    Thousands = False
    Wrap = True
  end
  object Edit3: TEdit
    Tag = 3
    Left = 428
    Top = 148
    Width = 40
    Height = 19
    MaxLength = 3
    TabOrder = 18
    Text = '0'
    OnChange = Edit1Change
  end
  object UpDown3: TUpDown
    Tag = 3
    Left = 468
    Top = 148
    Width = 16
    Height = 19
    Associate = Edit3
    Min = 0
    Max = 999
    Increment = 5
    Position = 0
    TabOrder = 19
    Thousands = False
    Wrap = True
  end
  object Edit4: TEdit
    Tag = 4
    Left = 428
    Top = 204
    Width = 40
    Height = 19
    MaxLength = 3
    TabOrder = 20
    Text = '0'
    OnChange = Edit1Change
  end
  object UpDown4: TUpDown
    Tag = 4
    Left = 468
    Top = 204
    Width = 16
    Height = 19
    Associate = Edit4
    Min = 0
    Max = 999
    Increment = 5
    Position = 0
    TabOrder = 21
    Thousands = False
    Wrap = True
  end
  object MyTrackBar1: TMyTrackBar
    Tag = 1
    Left = 500
    Top = 28
    Width = 120
    Height = 35
    Max = 100
    Orientation = trHorizontal
    PageSize = 10
    Frequency = 10
    Position = 100
    SelEnd = 0
    SelStart = 0
    TabOrder = 22
    ThumbLength = 17
    TickMarks = tmBoth
    TickStyle = tsAuto
    OnChange = MyTrackBar1Change
    OnEnter = tbVolumeEnter
    Tooltips = True
    Selection = False
  end
  object MyTrackBar2: TMyTrackBar
    Tag = 2
    Left = 500
    Top = 84
    Width = 120
    Height = 35
    Max = 100
    Orientation = trHorizontal
    PageSize = 10
    Frequency = 10
    Position = 100
    SelEnd = 0
    SelStart = 0
    TabOrder = 23
    ThumbLength = 17
    TickMarks = tmBoth
    TickStyle = tsAuto
    OnChange = MyTrackBar1Change
    OnEnter = tbVolumeEnter
    Tooltips = True
    Selection = False
  end
  object MyTrackBar3: TMyTrackBar
    Tag = 3
    Left = 500
    Top = 140
    Width = 120
    Height = 35
    Max = 100
    Orientation = trHorizontal
    PageSize = 10
    Frequency = 10
    Position = 100
    SelEnd = 0
    SelStart = 0
    TabOrder = 24
    ThumbLength = 17
    TickMarks = tmBoth
    TickStyle = tsAuto
    OnChange = MyTrackBar1Change
    OnEnter = tbVolumeEnter
    Tooltips = True
    Selection = False
  end
  object MyTrackBar4: TMyTrackBar
    Tag = 4
    Left = 500
    Top = 196
    Width = 120
    Height = 35
    Max = 100
    Orientation = trHorizontal
    PageSize = 10
    Frequency = 10
    Position = 100
    SelEnd = 0
    SelStart = 0
    TabOrder = 25
    ThumbLength = 17
    TickMarks = tmBoth
    TickStyle = tsAuto
    OnChange = MyTrackBar1Change
    OnEnter = tbVolumeEnter
    Tooltips = True
    Selection = False
  end
  object cbActualChs: TComboBox
    Tag = 11
    Left = 32
    Top = 274
    Width = 78
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 26
    OnChange = cbActualChsChange
    OnDropDown = cbActualChsDropDown
    Items.Strings = (
      'Ch 01 - 16'
      'Ch 17 - 32'
      'Ch 33 - 48'
      'Ch 49 - 64')
  end
  object cbResetType: TComboBox
    Tag = 11
    Left = 512
    Top = 274
    Width = 78
    Height = 21
    Style = csDropDownList
    ItemHeight = 13
    TabOrder = 27
    Items.Strings = (
      'Win MM'
      'GM'
      'GS'
      'XG'
      'GM2'
      'MT-32')
  end
  object PopupMenu1: TPopupMenu
    Left = 432
    Top = 260
    object RemoveSynth1: TMenuItem
      Caption = 'Remove Synth'
      OnClick = RemoveSynth1Click
    end
  end
end
