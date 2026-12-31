object ChMaskForm: TChMaskForm
  Left = 931
  Top = 357
  BorderStyle = bsDialog
  Caption = 'Channel Mask'
  ClientHeight = 284
  ClientWidth = 248
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = False
  Position = poDefault
  Scaled = False
  OnShow = FormShow
  PixelsPerInch = 96
  TextHeight = 13
  object CheckBox1: TCheckBox
    Tag = 1
    Left = 28
    Top = 16
    Width = 80
    Height = 17
    Caption = 'Channel 1'
    TabOrder = 0
    OnClick = CheckBox1Click
  end
  object CheckBox2: TCheckBox
    Tag = 2
    Left = 28
    Top = 44
    Width = 80
    Height = 17
    Caption = 'Channel 2'
    TabOrder = 1
    OnClick = CheckBox1Click
  end
  object CheckBox3: TCheckBox
    Tag = 4
    Left = 28
    Top = 72
    Width = 80
    Height = 17
    Caption = 'Channel 3'
    TabOrder = 2
    OnClick = CheckBox1Click
  end
  object CheckBox4: TCheckBox
    Tag = 8
    Left = 28
    Top = 100
    Width = 80
    Height = 17
    Caption = 'Channel 4'
    TabOrder = 3
    OnClick = CheckBox1Click
  end
  object CheckBox5: TCheckBox
    Tag = 16
    Left = 28
    Top = 128
    Width = 80
    Height = 17
    Caption = 'Channel 5'
    TabOrder = 4
    OnClick = CheckBox1Click
  end
  object CheckBox6: TCheckBox
    Tag = 32
    Left = 28
    Top = 156
    Width = 80
    Height = 17
    Caption = 'Channel 6'
    TabOrder = 5
    OnClick = CheckBox1Click
  end
  object CheckBox7: TCheckBox
    Tag = 64
    Left = 28
    Top = 184
    Width = 80
    Height = 17
    Caption = 'Channel 7'
    TabOrder = 6
    OnClick = CheckBox1Click
  end
  object CheckBox8: TCheckBox
    Tag = 128
    Left = 28
    Top = 212
    Width = 80
    Height = 17
    Caption = 'Channel 8'
    TabOrder = 7
    OnClick = CheckBox1Click
  end
  object CheckBox9: TCheckBox
    Tag = 256
    Left = 140
    Top = 16
    Width = 80
    Height = 17
    Caption = 'Channel 9'
    TabOrder = 8
    OnClick = CheckBox1Click
  end
  object CheckBox10: TCheckBox
    Tag = 512
    Left = 140
    Top = 44
    Width = 80
    Height = 17
    Caption = 'Channel 10'
    TabOrder = 9
    OnClick = CheckBox1Click
  end
  object CheckBox11: TCheckBox
    Tag = 1024
    Left = 140
    Top = 72
    Width = 80
    Height = 17
    Caption = 'Channel 11'
    TabOrder = 10
    OnClick = CheckBox1Click
  end
  object CheckBox12: TCheckBox
    Tag = 2048
    Left = 140
    Top = 100
    Width = 80
    Height = 17
    Caption = 'Channel 12'
    TabOrder = 11
    OnClick = CheckBox1Click
  end
  object CheckBox13: TCheckBox
    Tag = 4096
    Left = 140
    Top = 128
    Width = 80
    Height = 17
    Caption = 'Channel 13'
    TabOrder = 12
    OnClick = CheckBox1Click
  end
  object CheckBox14: TCheckBox
    Tag = 8192
    Left = 140
    Top = 156
    Width = 80
    Height = 17
    Caption = 'Channel 14'
    TabOrder = 13
    OnClick = CheckBox1Click
  end
  object CheckBox15: TCheckBox
    Tag = 16384
    Left = 140
    Top = 184
    Width = 80
    Height = 17
    Caption = 'Channel 15'
    TabOrder = 14
    OnClick = CheckBox1Click
  end
  object CheckBox16: TCheckBox
    Tag = 32768
    Left = 140
    Top = 212
    Width = 80
    Height = 17
    Caption = 'Channel 16'
    TabOrder = 15
    OnClick = CheckBox1Click
  end
  object Button1: TButton
    Left = 40
    Top = 246
    Width = 75
    Height = 25
    Caption = 'OK'
    ModalResult = 1
    TabOrder = 16
  end
  object Button2: TButton
    Left = 132
    Top = 246
    Width = 75
    Height = 25
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 17
  end
end
