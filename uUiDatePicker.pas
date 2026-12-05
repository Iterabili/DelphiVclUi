unit uUiDatePicker;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls;

type
  TUiDatePicker = class(TCustomControl)
  private
    FDate: TDateTime;
    FHover: Boolean;
    FPopupOpen: Boolean;
    FPopupClosedAt: Cardinal;
    FTitle: string;
    FDisplayFormat: string;
    FOnChange: TNotifyEvent;
    procedure SetTitle(const AValue: string);
    procedure SetDisplayFormat(const AValue: string);
    function IsDisplayFormatStored: Boolean;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure SetDate(const AValue: TDateTime);
    procedure OpenPopup;
  protected
    procedure Paint; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Date: TDateTime read FDate write SetDate;
  published
    property Align;
    property Anchors;
    property DisplayFormat: string read FDisplayFormat write SetDisplayFormat stored IsDisplayFormatStored;
    property Enabled;
    property Font;
    property Hint;
    property ParentFont;
    property ParentShowHint;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property Title: string read FTitle write SetTitle;
    property Visible;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnEnter;
    property OnExit;
  end;

function AddUiDatePicker(const AParent: TWinControl; const ALeft, ATop, AWidth, AHeight: Integer): TUiDatePicker;

implementation

uses
  Forms, DateUtils, Math, System.Types, System.UITypes, Winapi.GDIPAPI, Winapi.GDIPOBJ, uUiTheme, uUiPaint, uUiCard, uUiPopup;

const
  cUiDateFormat = 'dd.mm.yyyy';

type
  TUiMonthCalendar = class(TCustomControl)
  private
    FMonth: TDateTime;
    FSelectedDate: TDateTime;
    FFocusedDate: TDateTime;
    FHoveredDate: TDateTime;
    FOnPicked: TNotifyEvent;
    function FirstGridDate: TDateTime;
    function CellRect(const AIndex: Integer): TRect;
    function PreviousRect: TRect;
    function NextRect: TRect;
    function TodayRect: TRect;
    function DateAt(const APoint: TPoint): TDateTime;
    procedure SetFocusedDate(const AValue: TDateTime);
    procedure MoveMonth(const AOffset: Integer);
    procedure PickDate(const AValue: TDateTime);
    procedure DrawText(const ARect: TRect; const AText: string; const AColor: TColor);
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMPaletteChanged(var Message: TMessage); message CM_UI_PALETTE_CHANGED;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure OpenAt(const ADate: TDateTime);
    property Date: TDateTime read FSelectedDate;
    property OnPicked: TNotifyEvent read FOnPicked write FOnPicked;
  end;

  TUiCalendarPopup = class(TUiPopup)
  private
    FPicker: TUiDatePicker;
    FCalendar: TUiMonthCalendar;
    procedure CalendarPicked(Sender: TObject);
  protected
    procedure Closed; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor CreatePopup(const APicker: TUiDatePicker);
  end;

function AddUiDatePicker(const AParent: TWinControl; const ALeft, ATop, AWidth, AHeight: Integer): TUiDatePicker;
begin
  Result := TUiDatePicker.Create(AParent);
  Result.Parent := AParent;
  Result.SetBounds(ALeft, ATop, AWidth, AHeight);
end;

constructor TUiMonthCalendar.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  TabStop := True;
  Cursor := crHandPoint;
end;

procedure TUiMonthCalendar.OpenAt(const ADate: TDateTime);
begin
  FSelectedDate := DateOf(ADate);
  FFocusedDate := FSelectedDate;
  if FFocusedDate <= 0 then
    FFocusedDate := SysUtils.Date;
  FMonth := StartOfTheMonth(FFocusedDate);
  Invalidate;
end;

function TUiMonthCalendar.FirstGridDate: TDateTime;
begin
  Result := FMonth - (DayOfTheWeek(FMonth) - 1);
end;

function TUiMonthCalendar.CellRect(const AIndex: Integer): TRect;
var
  vCol, vRow, vMargin, vWidth, vTop, vHeight: Integer;
begin
  vCol := AIndex mod 7;
  vRow := AIndex div 7;
  vMargin := ScaleValue(8);
  vWidth := ClientWidth - 2 * vMargin;
  vTop := ScaleValue(64);
  vHeight := ScaleValue(34);
  Result := Rect(vMargin + vCol * vWidth div 7, vTop + vRow * vHeight,
    vMargin + (vCol + 1) * vWidth div 7, vTop + (vRow + 1) * vHeight);
end;

function TUiMonthCalendar.PreviousRect: TRect;
begin
  Result := Rect(ScaleValue(8), ScaleValue(4), ScaleValue(44), ScaleValue(40));
end;

function TUiMonthCalendar.NextRect: TRect;
begin
  Result := PreviousRect;
  OffsetRect(Result, ClientWidth - Result.Right - Result.Left, 0);
end;

function TUiMonthCalendar.TodayRect: TRect;
begin
  Result := Rect(ScaleValue(8), CellRect(41).Bottom + ScaleValue(4), ClientWidth - ScaleValue(8),
    ClientHeight - ScaleValue(4));
end;

function TUiMonthCalendar.DateAt(const APoint: TPoint): TDateTime;
var
  I: Integer;
begin
  for I := 0 to 41 do
    if PtInRect(CellRect(I), APoint) then
      Exit(FirstGridDate + I);
  Result := 0;
end;

procedure TUiMonthCalendar.SetFocusedDate(const AValue: TDateTime);
begin
  if (AValue <= 0) or (AValue > EncodeDate(9999, 12, 31)) then
    Exit;
  FFocusedDate := AValue;
  FMonth := StartOfTheMonth(FFocusedDate);
  FHoveredDate := 0;
  Invalidate;
end;

procedure TUiMonthCalendar.MoveMonth(const AOffset: Integer);
begin
  if ((AOffset < 0) and (FMonth <= EncodeDate(1899, 12, 1))) or
    ((AOffset > 0) and (FMonth >= EncodeDate(9999, 12, 1))) then
    Exit;
  SetFocusedDate(IncMonth(FFocusedDate, AOffset));
end;

procedure TUiMonthCalendar.PickDate(const AValue: TDateTime);
begin
  if (AValue <= 0) or (AValue > EncodeDate(9999, 12, 31)) then
    Exit;
  FSelectedDate := AValue;
  if Assigned(FOnPicked) then
    FOnPicked(Self);
end;

procedure TUiMonthCalendar.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTARROWS or DLGC_WANTALLKEYS;
end;

procedure TUiMonthCalendar.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHoveredDate := 0;
  Invalidate;
end;

procedure TUiMonthCalendar.CMPaletteChanged(var Message: TMessage);
begin
  Invalidate;
end;

procedure TUiMonthCalendar.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  vDate: TDateTime;
begin
  inherited;
  vDate := DateAt(Point(X, Y));
  if FHoveredDate <> vDate then
  begin
    FHoveredDate := vDate;
    Invalidate;
  end;
end;

procedure TUiMonthCalendar.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  vPoint: TPoint;
begin
  inherited;
  if Button <> mbLeft then
    Exit;
  vPoint := Point(X, Y);
  if PtInRect(PreviousRect, vPoint) then
    MoveMonth(-1)
  else if PtInRect(NextRect, vPoint) then
    MoveMonth(1)
  else if PtInRect(TodayRect, vPoint) then
    PickDate(SysUtils.Date)
  else
    PickDate(DateAt(vPoint));
end;

procedure TUiMonthCalendar.KeyDown(var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_LEFT: SetFocusedDate(FFocusedDate - 1);
    VK_RIGHT: SetFocusedDate(FFocusedDate + 1);
    VK_UP: SetFocusedDate(FFocusedDate - 7);
    VK_DOWN: SetFocusedDate(FFocusedDate + 7);
    VK_PRIOR: MoveMonth(-1);
    VK_NEXT: MoveMonth(1);
    VK_HOME: SetFocusedDate(FMonth);
    VK_END: SetFocusedDate(DateOf(EndOfTheMonth(FMonth)));
    VK_RETURN, VK_SPACE: PickDate(FFocusedDate);
  else
    inherited;
    Exit;
  end;
  Key := 0;
end;

procedure TUiMonthCalendar.DrawText(const ARect: TRect; const AText: string; const AColor: TColor);
var
  vRect: TRect;
  vText: string;
begin
  Canvas.Font.Color := AColor;
  Canvas.Brush.Style := bsClear;
  vRect := ARect;
  vText := AText;
  Canvas.TextRect(vRect, vText, [tfCenter, tfVerticalCenter, tfSingleLine, tfNoPrefix]);
end;

procedure TUiMonthCalendar.Paint;
var
  I: Integer;
  vRect, vMarker: TRect;
  vDate, vFirst, vToday, vLastDate: TDateTime;
  vText, vSurface, vFill, vBorder: TColor;
begin
  vSurface := UiColor(urCard);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := vSurface;
  Canvas.FillRect(ClientRect);
  Canvas.Font.Assign(Font);
  Canvas.Font.Name := cUiFontSemibold;
  DrawText(PreviousRect, #$2039, UiColor(urText));
  DrawText(NextRect, #$203A, UiColor(urText));
  DrawText(Rect(ScaleValue(44), 0, ClientWidth - ScaleValue(44), ScaleValue(44)),
    FormatDateTime('mmmm yyyy', FMonth), UiColor(urText));
  Canvas.Font.Assign(Font);
  for I := 0 to 6 do
  begin
    vRect := CellRect(I);
    vRect.Bottom := vRect.Top;
    vRect.Top := ScaleValue(42);
    DrawText(vRect, FormatSettings.ShortDayNames[(I + 1) mod 7 + 1], UiColor(urMuted));
  end;

  vFirst := FirstGridDate;
  vToday := SysUtils.Date;
  vLastDate := EncodeDate(9999, 12, 31);
  for I := 0 to 41 do
  begin
    vDate := vFirst + I;
    if (vDate <= 0) or (vDate > vLastDate) then
      Continue;
    vRect := CellRect(I);
    InflateRect(vRect, -ScaleValue(2), -ScaleValue(2));
    vText := UiColor(urText);
    vFill := vSurface;
    if MonthOf(vDate) <> MonthOf(FMonth) then
      vText := UiColor(urMuted);
    if vDate = FHoveredDate then
      vFill := UiColor(urHover);
    if vDate = FSelectedDate then
    begin
      vFill := UiColor(urAccent);
      vText := UiContrastText(vFill);
    end;
    vBorder := vFill;
    if vDate = FFocusedDate then
      vBorder := UiColor(urAccent)
    else if vDate = vToday then
      vBorder := UiColor(urInfo);
    if (vFill <> vSurface) or (vBorder <> vFill) then
      DrawRounded(Canvas, vRect, ScaleValue(6), vFill, vBorder);
    DrawText(vRect, IntToStr(DayOf(vDate)), vText);
    if vDate = vToday then
    begin
      vMarker := Rect((vRect.Left + vRect.Right) div 2 - ScaleValue(4), vRect.Bottom - ScaleValue(4),
        (vRect.Left + vRect.Right) div 2 + ScaleValue(4), vRect.Bottom - ScaleValue(2));
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := vText;
      Canvas.FillRect(vMarker);
    end;
  end;
  vRect := TodayRect;
  DrawRounded(Canvas, vRect, ScaleValue(5), UiColor(urCard), UiColor(urBorder));
  DrawText(vRect, 'Сегодня', UiColor(urText));
end;

constructor TUiCalendarPopup.CreatePopup(const APicker: TUiDatePicker);
begin
  inherited CreateFor(APicker);
  FPicker := APicker;
  FPicker.FreeNotification(Self);

  FCalendar := TUiMonthCalendar.Create(Self);
  FCalendar.Parent := Self;
  FCalendar.Font.Assign(APicker.Font);
  FCalendar.OpenAt(APicker.Date);
  FCalendar.OnPicked := CalendarPicked;
  FCalendar.SetBounds(1, 1, ScaleValue(290), FCalendar.CellRect(41).Bottom + ScaleValue(42));
  ClientWidth := FCalendar.Width + 2;
  ClientHeight := FCalendar.Height + 2;
  ActiveControl := FCalendar;
  PlaceBelow(APicker);
end;

procedure TUiCalendarPopup.CalendarPicked(Sender: TObject);
begin
  if not Assigned(FPicker) then
    Exit;
  FPicker.Date := FCalendar.Date;
  PostMessage(Handle, WM_CLOSE, 0, 0);
  if Assigned(FPicker.FOnChange) then
    FPicker.FOnChange(FPicker);
end;

procedure TUiCalendarPopup.Closed;
begin
  if Assigned(FPicker) then
  begin
    FPicker.FPopupOpen := False;
    FPicker.FPopupClosedAt := GetTickCount;
  end;
end;

procedure TUiCalendarPopup.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FPicker) then
  begin
    FPicker := nil;
    if HandleAllocated then
      PostMessage(Handle, WM_CLOSE, 0, 0);
  end;
end;

constructor TUiDatePicker.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque] - [csDoubleClicks];
  DoubleBuffered := True;
  TabStop := True;
  Cursor := crHandPoint;
  Width := 160;
  Height := 34;
  FDate := Trunc(Now);
  FDisplayFormat := cUiDateFormat;
end;

procedure TUiDatePicker.SetDisplayFormat(const AValue: string);
begin
  if AValue = '' then
    FDisplayFormat := cUiDateFormat
  else
    FDisplayFormat := AValue;
  Invalidate;
end;

function TUiDatePicker.IsDisplayFormatStored: Boolean;
begin
  Result := FDisplayFormat <> cUiDateFormat;
end;

procedure TUiDatePicker.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TUiDatePicker.SetTitle(const AValue: string);
begin
  ChangeTitle(Self, Font, FTitle, AValue);
  Invalidate;
end;

procedure TUiDatePicker.SetDate(const AValue: TDateTime);
begin
  FDate := AValue;
  Invalidate;
end;

procedure TUiDatePicker.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHover := True;
  Invalidate;
end;

procedure TUiDatePicker.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHover := False;
  Invalidate;
end;

procedure TUiDatePicker.DoEnter;
begin
  inherited;
  Invalidate;
end;

procedure TUiDatePicker.DoExit;
begin
  inherited;
  Invalidate;
end;

procedure TUiDatePicker.OpenPopup;
begin
  if FPopupOpen or (GetTickCount - FPopupClosedAt < cPopupReopenGuardMs) then
    Exit;
  FPopupOpen := True;
  try
    TUiCalendarPopup.CreatePopup(Self).Show;
  except
    FPopupOpen := False;
    raise;
  end;
  Invalidate;
end;

procedure TUiDatePicker.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then
  begin
    if CanFocus then
      SetFocus;
    OpenPopup;
  end;
end;

procedure TUiDatePicker.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key in [VK_RETURN, VK_SPACE, VK_DOWN] then
  begin
    Key := 0;
    OpenPopup;
  end
  else if Key = VK_DELETE then
  begin
    Key := 0;
    Date := 0;
    if Assigned(FOnChange) then
      FOnChange(Self);
  end;
end;

procedure TUiDatePicker.Paint;
var
  vBorder, vFill: TColor;
  vTextRect: TRect;
  vText: string;
  vArrowX, vArrowY, vArrowSize, vTop: Integer;
  vGraphics: TGPGraphics;
  vPen: TGPPen;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := SurfaceOf(Self);
  Canvas.FillRect(ClientRect);
  if Focused then
    vBorder := UiColor(urAccent)
  else
    vBorder := UiColor(urBorder);
  if not Enabled then
    vFill := UiColor(urDisabledFill)
  else if FHover then
    vFill := UiColor(urHover)
  else
    vFill := UiColor(urCard);
  vTop := TitleHeight(Self, FTitle, Font);
  DrawTitle(Canvas, Self, FTitle, Font);
  DrawRounded(Canvas, Rect(0, vTop, Width, Height), ScaleValue(6), vFill, vBorder);

  Canvas.Font.Assign(Font);
  Canvas.Font.Color := UiColor(urText);
  Canvas.Brush.Style := bsClear;
  vTextRect := Rect(ScaleValue(10), vTop, Width - ScaleValue(28), Height);
  if not Enabled then
    Canvas.Font.Color := UiColor(urDisabledText);
  if FDate > 0 then
    vText := FormatDateTime(FDisplayFormat, FDate)
  else
  begin
    vText := 'не указана';
    Canvas.Font.Color := UiColor(urMuted);
  end;
  Canvas.TextRect(vTextRect, vText, [tfLeft, tfVerticalCenter, tfSingleLine, tfNoPrefix]);

  vArrowSize := ScaleValue(4);
  vArrowX := Width - ScaleValue(16);
  vArrowY := (vTop + Height) div 2 - vArrowSize div 2;
  vGraphics := TGPGraphics.Create(Canvas.Handle);
  vPen := TGPPen.Create(ToGpColor(UiColor(urMuted)), ScaleValue(2));
  try
    vGraphics.SetSmoothingMode(SmoothingModeAntiAlias);
    vGraphics.DrawLine(vPen, vArrowX - vArrowSize, vArrowY, vArrowX, vArrowY + vArrowSize);
    vGraphics.DrawLine(vPen, vArrowX, vArrowY + vArrowSize, vArrowX + vArrowSize, vArrowY);
  finally
    vPen.Free;
    vGraphics.Free;
  end;
end;

end.
