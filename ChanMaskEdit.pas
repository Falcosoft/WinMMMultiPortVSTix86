unit ChanMaskEdit;

interface

uses
  Windows, Messages, SysUtils, Classes, Controls, Forms, StdCtrls;

type
  TChMaskForm = class(TForm)
    CheckBox1: TCheckBox;
    CheckBox2: TCheckBox;
    CheckBox3: TCheckBox;
    CheckBox4: TCheckBox;
    CheckBox5: TCheckBox;
    CheckBox6: TCheckBox;
    CheckBox7: TCheckBox;
    CheckBox8: TCheckBox;
    CheckBox9: TCheckBox;
    CheckBox10: TCheckBox;
    CheckBox11: TCheckBox;
    CheckBox12: TCheckBox;
    CheckBox13: TCheckBox;
    CheckBox14: TCheckBox;
    CheckBox15: TCheckBox;
    CheckBox16: TCheckBox;
    Button1: TButton;
    Button2: TButton;
    procedure FormShow(Sender: TObject);
    procedure CheckBox1Click(Sender: TObject);
    procedure CreateParams(var Para: TCreateParams);override;
  private
    { Private declarations }
  public
    { Public declarations }
   ChMask: Integer;
  end;

var
  ChMaskForm: TChMaskForm;

implementation

{$R *.DFM}

procedure TChMaskForm.CreateParams(var Para: TCreateParams);  // falco: fix z-order bug!!!
begin
  inherited;
  Para.Style := Para.Style or WS_POPUP;
  { WinXP Window manager requires this for proper Z-Ordering }
   Para.WndParent := GetActiveWindow;
  //Para.WndParent := Application.MainForm.Handle;
end;

procedure TChMaskForm.FormShow(Sender: TObject);
begin
 CheckBox1.Checked := ChMask and 1 <> 0;
 CheckBox2.Checked := ChMask and 2 <> 0;
 CheckBox3.Checked := ChMask and 4 <> 0;
 CheckBox4.Checked := ChMask and 8 <> 0;

 CheckBox5.Checked := ChMask and 16 <> 0;
 CheckBox6.Checked := ChMask and 32 <> 0;
 CheckBox7.Checked := ChMask and 64 <> 0;
 CheckBox8.Checked := ChMask and 128 <> 0;

 CheckBox9.Checked := ChMask and 256 <> 0;
 CheckBox10.Checked := ChMask and 512 <> 0;
 CheckBox11.Checked := ChMask and 1024 <> 0;
 CheckBox12.Checked := ChMask and 2048 <> 0;

 CheckBox13.Checked := ChMask and 4096 <> 0;
 CheckBox14.Checked := ChMask and 8192 <> 0;
 CheckBox15.Checked := ChMask and 16384 <> 0;
 CheckBox16.Checked := ChMask and 32768 <> 0;
end;

procedure TChMaskForm.CheckBox1Click(Sender: TObject);
begin
  if  TCheckBox(Sender).Checked then
    ChMask := ChMask or TCheckBox(Sender).Tag
  else
    ChMask := ChMask and (not TCheckBox(Sender).Tag);
end;

end.
