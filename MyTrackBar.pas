unit MyTrackBar;

interface

uses
  Windows, Messages, Sysutils, Classes, Graphics, Controls, ComCtrls, Commctrl, themes, FSMPDarkMode;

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
    function DrawDarkTicks(DC: HDC): Boolean;
    procedure DrawDarkThumb(DC: HDC; const Bounds: TRect; ItemState: UINT);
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

function TMyTrackBar.DrawDarkTicks(DC: HDC): Boolean;
var
  Channel, Thumb: TRect;
  Style: Longint;
  Count, I, FirstPixel, LastPixel, TickStep: Integer;
  TickValue, RangeMin, RangeMax: Longint;
  AutoTick: Int64;
  Dpi, Gap, TickLength, SavedDC: Integer;
  Vertical, BeforeThumb, AfterThumb: Boolean;
  TickPen: HPEN;
  TickColor: COLORREF;

  procedure DrawMark(Axis, Length: Integer);
  begin
    if Vertical then
    begin
      if BeforeThumb then
      begin
        MoveToEx(DC, Thumb.Left - Gap, Axis, nil);
        LineTo(DC, Thumb.Left - Gap - Length, Axis);
      end;
      if AfterThumb then
      begin
        MoveToEx(DC, Thumb.Right + Gap, Axis, nil);
        LineTo(DC, Thumb.Right + Gap + Length, Axis);
      end;
    end
    else
    begin
      if BeforeThumb then
      begin
        MoveToEx(DC, Axis, Thumb.Top - Gap, nil);
        LineTo(DC, Axis, Thumb.Top - Gap - Length);
      end;
      if AfterThumb then
      begin
        MoveToEx(DC, Axis, Thumb.Bottom + Gap, nil);
        LineTo(DC, Axis, Thumb.Bottom + Gap + Length);
      end;
    end;
  end;

  procedure DrawLogicalMark(Value: Int64);
  var
    Pixel: Integer;
    Span: Int64;
  begin
    if (Value <= RangeMin) or (Value >= RangeMax) then Exit;
    Span := Int64(RangeMax) - RangeMin;
    if Span <= 0 then Exit;
    Pixel := FirstPixel + Integer(((Value - RangeMin) *
      (LastPixel - FirstPixel) + Span div 2) div Span);
    DrawMark(Pixel, TickLength);
  end;

begin
  Result := False;
  { Selection-range arrows remain native. FSMP's ordinary sliders use no range. }
  if Fselection then Exit;
  Count := SendMessage(Handle, TBM_GETNUMTICS, 0, 0);
  if Count = 0 then
  begin
    Result := True;
    Exit;
  end;
  FillChar(Channel, SizeOf(Channel), 0);
  FillChar(Thumb, SizeOf(Thumb), 0);
  SendMessage(Handle, TBM_GETCHANNELRECT, 0, Longint(@Channel));
  SendMessage(Handle, TBM_GETTHUMBRECT, 0, Longint(@Thumb));
  Style := GetWindowLong(Handle, GWL_STYLE);
  Vertical := (Style and TBS_VERT) <> 0;
  { Windows reports this channel rectangle in horizontal coordinates even for
    a vertical trackbar. The thumb rectangle is already in client coordinates. }
  if Vertical then
    Channel := Rect(Channel.Top, Channel.Left, Channel.Bottom, Channel.Right);
  if IsRectEmpty(Channel) or IsRectEmpty(Thumb) then Exit;
  BeforeThumb := (Style and (TBS_TOP or TBS_BOTH)) <> 0;
  AfterThumb := ((Style and TBS_TOP) = 0) or ((Style and TBS_BOTH) <> 0);
  if Vertical then
  begin
    FirstPixel := Channel.Top + (Thumb.Bottom - Thumb.Top) div 2;
    LastPixel := Channel.Bottom - (Thumb.Bottom - Thumb.Top) div 2 - 1;
  end
  else
  begin
    FirstPixel := Channel.Left + (Thumb.Right - Thumb.Left) div 2;
    LastPixel := Channel.Right - (Thumb.Right - Thumb.Left) div 2 - 1;
  end;
  if LastPixel < FirstPixel then Exit;
  RangeMin := SendMessage(Handle, TBM_GETRANGEMIN, 0, 0);
  RangeMax := SendMessage(Handle, TBM_GETRANGEMAX, 0, 0);
  if RangeMax = RangeMin then LastPixel := FirstPixel;
  Dpi := GetDeviceCaps(DC, LOGPIXELSX);
  if Dpi <= 0 then Dpi := 96;
  Gap := MulDiv(2, Dpi, 96);
  TickLength := MulDiv(3, Dpi, 96);
  if Gap < 1 then Gap := 1;
  if TickLength < 1 then TickLength := 1;
  TickColor := RGB(128, 128, 128);
  if not Enabled then TickColor := RGB(96, 96, 96);
  SavedDC := SaveDC(DC);
  if SavedDC = 0 then Exit;
  TickPen := CreatePen(PS_SOLID, 1, TickColor);
  try
    if TickPen = 0 then Exit;
    SelectObject(DC, TickPen);
    SetROP2(DC, R2_COPYPEN);
    { Automatic GETTIC indices enumerate unit increments on Windows, even when
      GETNUMTICS reflects a larger frequency. Generate the displayed intervals
      from the VCL Frequency setting instead. Manual ticks use the native array. }
    if RangeMax > RangeMin then
    begin
      if (Style and TBS_AUTOTICKS) <> 0 then
      begin
        TickStep := Frequency;
        if TickStep > 0 then
        begin
          AutoTick := Int64(RangeMin) + TickStep;
          while AutoTick < RangeMax do
          begin
            DrawLogicalMark(AutoTick);
            AutoTick := AutoTick + TickStep;
          end;
        end;
      end
      else
        for I := 0 to Count - 3 do
        begin
          TickValue := SendMessage(Handle, TBM_GETTIC, I, 0);
          DrawLogicalMark(TickValue);
        end;
    end;
    { The native tick array excludes endpoints; draw them from the same bounds. }
    DrawMark(FirstPixel, TickLength + 1);
    DrawMark(LastPixel, TickLength + 1);
    Result := True;
  finally
    RestoreDC(DC, SavedDC);
    if TickPen <> 0 then DeleteObject(TickPen);
  end;
end;

procedure TMyTrackBar.DrawDarkThumb(DC: HDC; const Bounds: TRect; ItemState: UINT);
var
  R, EdgeRect, GripRect: TRect;
  CenterX, CenterY: Integer;
  FaceColor, LightColor, ShadowColor, BorderColor, GripColor: COLORREF;
  Brush: HBRUSH;

  procedure PaintRect(const Area: TRect; Color: COLORREF);
  var
    FillBrush: HBRUSH;
  begin
    FillBrush := CreateSolidBrush(Color);
    if FillBrush = 0 then Exit;
    try
      Windows.FillRect(DC, Area, FillBrush);
    finally
      DeleteObject(FillBrush);
    end;
  end;

begin
  if IsRectEmpty(Bounds) then Exit;
  BorderColor := RGB(48, 48, 48);
  if not Enabled or ((ItemState and CDIS_DISABLED) <> 0) then
  begin
    FaceColor := RGB(96, 96, 96);
    LightColor := RGB(120, 120, 120);
    ShadowColor := RGB(64, 64, 64);
    GripColor := RGB(72, 72, 72);
  end
  else if (ItemState and CDIS_SELECTED) <> 0 then
  begin
    FaceColor := DarkModeSysColor(COLOR_HIGHLIGHT);
    LightColor := RGB(64, 64, 64);   { Inset upper/left edge when pressed. }
    ShadowColor := RGB(144, 144, 144);
    GripColor := RGB(48, 48, 48);
  end
  else if (ItemState and CDIS_HOT) <> 0 then
  begin
    FaceColor := RGB(152, 152, 152);
    LightColor := RGB(192, 192, 192);
    ShadowColor := RGB(88, 88, 88);
    GripColor := RGB(112, 112, 112);
  end
  else
  begin
    FaceColor := RGB(128, 128, 128);
    LightColor := RGB(168, 168, 168);
    ShadowColor := RGB(72, 72, 72);
    GripColor := RGB(96, 96, 96);
  end;

  PaintRect(Bounds, FaceColor);
  Brush := CreateSolidBrush(BorderColor);
  if Brush <> 0 then
  try
    Windows.FrameRect(DC, Bounds, Brush);
  finally
    DeleteObject(Brush);
  end;
  R := Bounds;
  InflateRect(R, -1, -1);
  if IsRectEmpty(R) then Exit;
  { All strokes stay inside the native thumb rectangle. Separate face and
    opposing bevel edges keep the thumb distinct from the flat channel. }
  EdgeRect := Rect(R.Left, R.Top, R.Right, R.Top + 1);
  PaintRect(EdgeRect, LightColor);
  EdgeRect := Rect(R.Left, R.Top, R.Left + 1, R.Bottom);
  PaintRect(EdgeRect, LightColor);
  EdgeRect := Rect(R.Left + 1, R.Bottom - 1, R.Right, R.Bottom);
  PaintRect(EdgeRect, ShadowColor);
  EdgeRect := Rect(R.Right - 1, R.Top + 1, R.Right, R.Bottom);
  PaintRect(EdgeRect, ShadowColor);
  if (R.Right - R.Left >= 7) and (R.Bottom - R.Top >= 7) then
  begin
    CenterX := (Bounds.Left + Bounds.Right) div 2;
    CenterY := (Bounds.Top + Bounds.Bottom) div 2;
    if Orientation = trVertical then
      GripRect := Rect(CenterX - 2, CenterY, CenterX + 3, CenterY + 1)
    else
      GripRect := Rect(CenterX, CenterY - 2, CenterX + 1, CenterY + 3);
    PaintRect(GripRect, GripColor);
  end;
end;

procedure TMyTrackBar.CNNotify(var Message: TWMNotifyTRB);
var
  Info: PNMCustomDraw;
  Details: TThemedElementDetails;
  PaintRect: trect;
  DarkBrush: HBRUSH;
  SavedDC: Integer;
  FillColor: COLORREF;

begin
  { Legacy custom drawing is entirely GDI-based and needs no visual style. }
  if DarkModeActive and
    (Message.NMHdr.code = NM_CUSTOMDRAW) and (Message.NMHdr.hwndFrom = Handle) then
  begin
    Info := Pointer(Message.NMHdr);
    if Info.dwDrawStage = CDDS_PREPAINT then
    begin
      Message.Result := CDRF_NOTIFYITEMDRAW;
      Exit;
    end;
    if (Info.dwDrawStage = CDDS_ITEMPREPAINT) and
      (Info.dwItemSpec = TBCD_TICS) and DrawDarkTicks(Info.hdc) then
    begin
      Message.Result := CDRF_SKIPDEFAULT;
      Exit;
    end;
    if (Info.dwDrawStage = CDDS_ITEMPREPAINT) and
      ((Info.dwItemSpec = TBCD_THUMB) or (Info.dwItemSpec = TBCD_CHANNEL)) then
    begin
      PaintRect := Info.rc;
      SavedDC := SaveDC(Info.hdc);
      if SavedDC <> 0 then
      begin
        try
          if Info.dwItemSpec = TBCD_THUMB then
            DrawDarkThumb(Info.hdc, PaintRect, Info.uItemState)
          else
          begin
            FillColor := DarkModeSysColor(COLOR_BTNSHADOW);
            DarkBrush := CreateSolidBrush(FillColor);
            try
              FillRect(Info.hdc, PaintRect, DarkBrush);
            finally
              DeleteObject(DarkBrush);
            end;
          end;
        finally
          RestoreDC(Info.hdc, SavedDC);
        end;
        Message.Result := CDRF_SKIPDEFAULT;
        Exit;
      end;
    end;
    { Keep native tick positions, scale and keyboard behavior. }
    Message.Result := CDRF_DODEFAULT;
    Exit;
  end;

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

