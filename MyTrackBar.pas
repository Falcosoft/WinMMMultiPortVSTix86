unit MyTrackBar;

interface

uses
  Windows, Messages, Sysutils, Classes, Graphics, Controls, ComCtrls, Commctrl, themes;

type

  TWMNotifyTRB = packed record { TWMNotify }
    Msg: Cardinal;
    IDCtrl: Longint;
    case Integer of
      0: (NMHdr: PNMHdr);
      1: (NMCustomDraw: PNMCustomDraw;
        Result: LRESULT);
  end;

  Tchangedetail = procedure(sender: TObject; scrollcode: smallint) of object;

  TMyTrackBar = class(TTrackBar)
  private
    fOnChangeDetail: Tchangedetail;
    Ftooltips: boolean;
    Fselection: boolean;
    fwin10: boolean;
    { Private declarations }
  protected
    { Protected declarations }
    procedure CNNotify(var Message: TWMNotifyTRB); message CN_Notify;
    procedure CNHScroll(var Message: TWMHScroll); message CN_HSCROLL;
    procedure CNVScroll(var Message: TWMVScroll); message CN_VSCROLL;
    procedure WMMouseWheel(var message: TMSHMouseWheel); message WM_MOUSEWHEEL;
    procedure WMLButtonDblClk(var Message: TWMLButtonDblClk); message WM_LBUTTONDBLCLK;
  public
    procedure CreateParams(var Params: TCreateParams); override;
    constructor Create(AOwner: TComponent); override;
  published
    property Tooltips: boolean read Ftooltips write Ftooltips;
    property Selection: boolean read Fselection write Fselection;
    property OnChangeDetail: Tchangedetail read fOnChangeDetail write fOnChangeDetail;
  end;

procedure Register;

implementation

const
  TBS_ENABLESELRANGE = $0020;
  TBS_TOOLTIPS = $0100;
  CDRF_SKIPPOSTPAINT = $100;

procedure Register;
begin
  RegisterComponents('Win32', [TMyTrackBar]);
end;

{ TMyTrackBar }

procedure TMyTrackBar.CNHScroll(var Message: TWMHScroll);
begin
  inherited;
  if Assigned(fOnChangeDetail) then
    fOnChangeDetail(Self, message.ScrollCode);
end;

procedure TMyTrackBar.CNVScroll(var Message: TWMVScroll);
begin
  inherited;
  if Assigned(fOnChangeDetail) then
    fOnChangeDetail(Self, message.ScrollCode);
end;

procedure TMyTrackBar.WMMouseWheel(var message: TMSHMouseWheel);
begin
  if message.WheelDelta < 0 then
    position := position + linesize
  else
    position := position - linesize;

  if Assigned(fOnChangeDetail) then
    fOnChangeDetail(Self, sb_endscroll);
end;

procedure TMyTrackBar.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Controlstyle := ControlStyle + [csDoubleClicks];
  if not Fselection then
    params.Style := params.Style and (not TBS_ENABLESELRANGE);
  if Ftooltips then
    params.style := params.Style or TBS_TOOLTIPS;
end;

procedure TMyTrackBar.CNNotify(var Message: TWMNotifyTRB);
var
  Info: PNMCustomDraw;
  Details: TThemedElementDetails;
  PaintRect: trect;

begin
  if not ThemeServices.ThemesEnabled or (not enabled) then
  begin
    inherited;
    exit;
  end;
  with Message do
    if (NMHdr.code = NM_CUSTOMDRAW) and (NMHdr.hwndFrom = Handle) then
    begin
      Info := Pointer(NMHdr);
      case Info.dwDrawStage of
        CDDS_PREPAINT: Result := CDRF_NOTIFYITEMDRAW;
        CDDS_ITEMPREPAINT:
          begin

            if Info.dwItemSpec = TBCD_THUMB then
            begin

              PaintRect := info.rc;
              if (info.uItemState and CDIS_SELECTED) = 0 then
              begin
                if not fwin10 then
                begin
                  if orientation = trHorizontal then
                    Details := ThemeServices.GetElementDetails(ttbThumbNormal)
                  else
                    Details := ThemeServices.GetElementDetails(ttbThumbVertNormal);
                end
                else
                  Details := ThemeServices.GetElementDetails(tsSpinRoot);
              end
              else
              begin
              // postmessage(handle,$128,65537,0);  //disable focusRect //cause flicker on newer Delphi
                if orientation = trHorizontal then
                  Details := ThemeServices.GetElementDetails(ttbThumbPressed)
                else
                  Details := ThemeServices.GetElementDetails(ttbThumbVertPressed);
              end;

              ThemeServices.DrawElement(info.hdc, Details, PaintRect);
             // PaintRect := ThemeServices.ContentRect(Handle, Details, PaintRect);

              Result := CDRF_SKIPDEFAULT;
            end
            else
              Result := CDRF_SKIPPOSTPAINT;
          end;
      end;
    end
    else
      inherited;
end;

constructor TMyTrackBar.Create(AOwner: TComponent);
begin
  inherited;
  fwin10 := ((Win32MajorVersion = 6) and (Win32MinorVersion = 4)) or (Win32MajorVersion = 10);
end;

procedure TMyTrackBar.WMLButtonDblClk(var Message: TWMLButtonDblClk);
begin

  if tag <> 0 then
  begin
   if min > 0 then position := round(max / 2)
   else
   position := round((max + min) / 2);
   if Assigned(fOnChangeDetail) then
      fOnChangeDetail(Self, sb_endscroll);
   inherited;
  end;

end;

end.

