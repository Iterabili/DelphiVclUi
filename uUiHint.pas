unit uUiHint;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, ExtCtrls;

type
  TUiHintWindow = class(THintWindow)
  private
    function Px(const AValue: Integer): Integer;
    procedure ApplyRegion;
    procedure AssignHintFont(const AFont: TFont);
    procedure WMNCPaint(var Message: TMessage); message WM_NCPAINT;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
    procedure Resize; override;
  public
    function CalcHintRect(MaxWidth: Integer; const AHint: string; AData: TCustomData): TRect; override;
    procedure ActivateHint(Rect: TRect; const AHint: string); override;
    procedure ShowAt(const ABounds: TRect; const AText: string);
  end;

  TUiValidationHint = class(TComponent)
  private
    FWindow: TUiHintWindow;
    FTimer: TTimer;
    FHideAt: UInt64;
    procedure TimerTick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowHint(const AControl: TWinControl; const AText: string);
    procedure Hide;
  end;

implementation

uses
  Math, Types, uUiTheme, uUiPaint;

const
  cPadding = 10;
  cRadius = 8;

function TUiHintWindow.Px(const AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, Screen.PixelsPerInch, 96);
end;

procedure TUiHintWindow.AssignHintFont(const AFont: TFont);
begin
  AFont.Assign(Screen.HintFont);
  AFont.Name := cUiFontName;
  AFont.Height := -Px(13);
  AFont.Color := UiColor(urText);
end;

procedure TUiHintWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style and not WS_BORDER;
end;

procedure TUiHintWindow.WMNCPaint(var Message: TMessage);
begin
  Message.Result := 0;
end;

function TUiHintWindow.CalcHintRect(MaxWidth: Integer; const AHint: string; AData: TCustomData): TRect;
begin
  AssignHintFont(Canvas.Font);
  Result := Rect(0, 0, Max(Px(80), MaxWidth - Px(cPadding) * 2), 0);
  DrawText(Canvas.Handle, PChar(AHint), -1, Result, DT_CALCRECT or DT_LEFT or DT_WORDBREAK or DT_NOPREFIX);
  Inc(Result.Right, Px(cPadding) * 2);
  Inc(Result.Bottom, Px(cPadding) * 2 - Px(2));
end;

procedure TUiHintWindow.ActivateHint(Rect: TRect; const AHint: string);
begin
  inherited;
  ApplyRegion;
end;

procedure TUiHintWindow.ShowAt(const ABounds: TRect; const AText: string);
begin
  Caption := AText;
  SetWindowPos(Handle, HWND_TOP, ABounds.Left, ABounds.Top, ABounds.Width, ABounds.Height,
    SWP_NOACTIVATE or SWP_NOOWNERZORDER or SWP_SHOWWINDOW);
  ApplyRegion;
  Invalidate;
end;

procedure TUiHintWindow.Resize;
begin
  inherited;
  ApplyRegion;
end;

procedure TUiHintWindow.ApplyRegion;
var
  vRegion: HRGN;
begin
  if not HandleAllocated then
    Exit;
  vRegion := CreateRoundRectRgn(0, 0, Width + 1, Height + 1, Px(cRadius) * 2, Px(cRadius) * 2);
  SetWindowRgn(Handle, vRegion, True);
end;

procedure TUiHintWindow.Paint;
var
  vRect: TRect;
  vText: string;
begin
  vRect := ClientRect;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := UiColor(urCard);
  Canvas.FillRect(vRect);
  DrawRounded(Canvas, vRect, Px(cRadius), UiColor(urCard), UiColor(urBorder));
  AssignHintFont(Canvas.Font);
  Canvas.Brush.Style := bsClear;
  InflateRect(vRect, -Px(cPadding), -Px(cPadding) + Px(1));
  vText := Caption;
  DrawText(Canvas.Handle, PChar(vText), -1, vRect, DT_LEFT or DT_WORDBREAK or DT_NOPREFIX);
  Canvas.Brush.Style := bsSolid;
end;

constructor TUiValidationHint.Create(AOwner: TComponent);
begin
  inherited;
  FWindow := TUiHintWindow.Create(Self);
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 100;
  FTimer.OnTimer := TimerTick;
end;

procedure TUiValidationHint.ShowHint(const AControl: TWinControl; const AText: string);
var
  vAnchor, vBelow: TPoint;
  vWorkArea, vBounds: TRect;
  vX, vY, vGap: Integer;
begin
  Hide;
  if AText = '' then
    Exit;
  vAnchor := AControl.ClientToScreen(Point(0, 0));
  vBelow := AControl.ClientToScreen(Point(0, AControl.ClientHeight));
  vWorkArea := Screen.MonitorFromPoint(vAnchor).WorkareaRect;
  vBounds := FWindow.CalcHintRect(Min(vWorkArea.Width, AControl.ScaleValue(420)), AText, nil);
  vGap := AControl.ScaleValue(4);
  vX := EnsureRange(vAnchor.X, vWorkArea.Left, Max(vWorkArea.Left, vWorkArea.Right - vBounds.Width));
  vY := vBelow.Y + vGap;
  if vY + vBounds.Height > vWorkArea.Bottom then
    vY := vAnchor.Y - vBounds.Height - vGap;
  vY := EnsureRange(vY, vWorkArea.Top, Max(vWorkArea.Top, vWorkArea.Bottom - vBounds.Height));
  OffsetRect(vBounds, vX, vY);
  FWindow.ActivateHint(vBounds, AText);
  FHideAt := GetTickCount64 + 2500;
  FTimer.Enabled := True;
end;

procedure TUiValidationHint.Hide;
begin
  FTimer.Enabled := False;
  if FWindow.HandleAllocated then
    ShowWindow(FWindow.Handle, SW_HIDE);
end;

procedure TUiValidationHint.TimerTick(Sender: TObject);
begin
  if (GetTickCount64 >= FHideAt) or ((Owner is TCustomForm) and
    (Screen.ActiveCustomForm <> TCustomForm(Owner))) then
    Hide;
end;

initialization
  RegisterClass(TUiValidationHint);
  HintWindowClass := TUiHintWindow;
  if Assigned(Application) and Application.ShowHint then
  begin
    Application.ShowHint := False;
    Application.ShowHint := True;
  end;

finalization
  UnRegisterClass(TUiValidationHint);

end.
