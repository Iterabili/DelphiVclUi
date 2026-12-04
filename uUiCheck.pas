unit uUiCheck;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls;

type
  TUiCheck = class(TCustomControl)
  private
    FChecked: Boolean;
    FMouseFocus: Boolean;
    FGlyph: string;
    FGlyphColor: TColor;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
    procedure SetChecked(const AValue: Boolean);
  protected
    procedure Paint; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Click; override;
    property Glyph: string read FGlyph;
  published
    property Align;
    property Anchors;
    property Caption;
    property Checked: Boolean read FChecked write SetChecked default False;
    property Enabled;
    property Font;
    property Hint;
    property ParentFont;
    property ParentShowHint;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property Visible;
    property OnClick;
    property OnEnter;
    property OnExit;
  end;

  TUiCheckGroup = class(TCustomControl)
  private
    FItems: TStringList;
    FChecks: array of TUiCheck;
    FOnChange: TNotifyEvent;
    FArranging: Boolean;
    function GetItems: TStrings;
    procedure SetItems(const AValue: TStrings);
    function GetChecked(const AIndex: Integer): Boolean;
    procedure SetChecked(const AIndex: Integer; const AValue: Boolean);
    procedure ItemsChanged(Sender: TObject);
    procedure CheckChanged(Sender: TObject);
    procedure ArrangeChecks;
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
  protected
    procedure Loaded; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetItemGlyph(const AIndex: Integer; const AGlyph: string; const AColor: TColor);
    property Checked[const AIndex: Integer]: Boolean read GetChecked write SetChecked;
  published
    property Align;
    property Anchors;
    property Enabled;
    property Font;
    property ParentFont;
    property TabOrder;
    property Visible;
    property Items: TStrings read GetItems write SetItems;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

function AddUiCheck(const AParent: TWinControl; const ACaption: string; const ALeft, ATop, AWidth, AHeight: Integer): TUiCheck;

implementation

uses
  Math, System.Types, System.UITypes, uUiTheme, uUiPaint, uUiCard;

constructor TUiCheckGroup.Create(AOwner: TComponent);
begin
  inherited;
  FItems := TStringList.Create;
  FItems.OnChange := ItemsChanged;
  ParentColor := True;
  Width := 400;
  Height := 32;
end;

destructor TUiCheckGroup.Destroy;
begin
  FreeAndNil(FItems);
  inherited;
end;

function TUiCheckGroup.GetItems: TStrings;
begin
  Result := FItems;
end;

procedure TUiCheckGroup.SetItems(const AValue: TStrings);
begin
  FItems.Assign(AValue);
end;

function TUiCheckGroup.GetChecked(const AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FChecks)) and FChecks[AIndex].Checked;
end;

procedure TUiCheckGroup.SetChecked(const AIndex: Integer; const AValue: Boolean);
begin
  if (AIndex < 0) or (AIndex >= Length(FChecks)) or (FChecks[AIndex].Checked = AValue) then
    Exit;
  FChecks[AIndex].Checked := AValue;
  CheckChanged(FChecks[AIndex]);
end;

procedure TUiCheckGroup.ItemsChanged(Sender: TObject);
var
  I: Integer;
begin
  for I := High(FChecks) downto FItems.Count do
    FChecks[I].Free;
  SetLength(FChecks, FItems.Count);
  for I := 0 to High(FChecks) do
  begin
    if not Assigned(FChecks[I]) then
    begin
      FChecks[I] := TUiCheck.Create(Self);
      FChecks[I].Parent := Self;
      FChecks[I].Checked := True;
      FChecks[I].OnClick := CheckChanged;
    end;
    FChecks[I].Caption := FItems[I];
    FChecks[I].TabOrder := I;
  end;
  ArrangeChecks;
  if not (csLoading in ComponentState) then
    CheckChanged(Self);
end;

procedure TUiCheckGroup.CheckChanged(Sender: TObject);
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TUiCheckGroup.SetItemGlyph(const AIndex: Integer; const AGlyph: string; const AColor: TColor);
begin
  if (AIndex < 0) or (AIndex >= Length(FChecks)) then
    Exit;
  FChecks[AIndex].FGlyph := AGlyph;
  FChecks[AIndex].FGlyphColor := AColor;
  FChecks[AIndex].Invalidate;
  ArrangeChecks;
end;

procedure TUiCheckGroup.ArrangeChecks;
var
  vCheck: TUiCheck;
  vLeft, vTop, vHeight, vWidth, vGap, vAvailable: Integer;
begin
  if FArranging or not Assigned(FItems) or not Assigned(Parent) or (csLoading in ComponentState) then
    Exit;
  FArranging := True;
  try
    Canvas.Font.Assign(Font);
    vGap := MulDiv(8, CurrentPPI, 96);
    vHeight := Max(MulDiv(24, CurrentPPI, 96), Canvas.TextHeight('Wg') + vGap);
    vAvailable := Max(1, ClientWidth - 2 * vGap);
    vLeft := vGap;
    vTop := vGap div 2;
    for vCheck in FChecks do
    begin
      vWidth := Min(vAvailable, Canvas.TextWidth(vCheck.Caption) + MulDiv(36, CurrentPPI, 96));
      if vCheck.Glyph <> '' then
        vWidth := Min(vAvailable, vWidth + MulDiv(24, CurrentPPI, 96));
      if (vLeft > vGap) and (vLeft + vWidth > ClientWidth - vGap) then
      begin
        vLeft := vGap;
        Inc(vTop, vHeight);
      end;
      vCheck.SetBounds(vLeft, vTop, vWidth, vHeight);
      Inc(vLeft, vWidth + vGap);
    end;
    Height := vTop + vHeight + vGap div 2;
  finally
    FArranging := False;
  end;
end;

procedure TUiCheckGroup.CMFontChanged(var Message: TMessage);
begin
  inherited;
  ArrangeChecks;
end;

procedure TUiCheckGroup.Loaded;
begin
  inherited;
  ArrangeChecks;
end;

procedure TUiCheckGroup.Resize;
begin
  inherited;
  ArrangeChecks;
end;

function AddUiCheck(const AParent: TWinControl; const ACaption: string; const ALeft, ATop, AWidth, AHeight: Integer): TUiCheck;
begin
  Result := TUiCheck.Create(AParent);
  Result.Parent := AParent;
  Result.SetBounds(ALeft, ATop, AWidth, AHeight);
  Result.Caption := ACaption;
end;

constructor TUiCheck.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csCaptureMouse, csClickEvents, csOpaque] - [csDoubleClicks];
  DoubleBuffered := True;
  TabStop := True;
  Cursor := crHandPoint;
  Width := 200;
  Height := 24;
end;

procedure TUiCheck.Click;
begin
  FChecked := not FChecked;
  Invalidate;
  inherited;
end;

procedure TUiCheck.SetChecked(const AValue: Boolean);
begin
  FChecked := AValue;
  Invalidate;
end;

procedure TUiCheck.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TUiCheck.CMTextChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TUiCheck.DoEnter;
begin
  inherited;
  Invalidate;
end;

procedure TUiCheck.DoExit;
begin
  inherited;
  FMouseFocus := False;
  Invalidate;
end;

procedure TUiCheck.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    FMouseFocus := True;
    if CanFocus then
      SetFocus;
  end;
  inherited;
end;

procedure TUiCheck.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key = VK_SPACE then
  begin
    Key := 0;
    Click;
  end;
end;

procedure TUiCheck.Paint;
var
  vBox, vTextRect, vGlyphRect: TRect;
  vSize: Integer;
  vFill, vBorder: TColor;
  vCaption, vGlyph: string;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := SurfaceOf(Self);
  Canvas.FillRect(ClientRect);

  vSize := ScaleValue(18);
  vBox := Rect(0, (Height - vSize) div 2, vSize, (Height - vSize) div 2 + vSize);
  if not Enabled then
  begin
    vFill := UiColor(urDisabledFill);
    vBorder := UiColor(urDisabledFill);
  end
  else if FChecked then
  begin
    vFill := UiColor(urAccent);
    vBorder := UiColor(urAccent);
  end
  else
  begin
    vFill := UiColor(urCard);
    if Focused and not FMouseFocus then
      vBorder := UiColor(urAccent)
    else
      vBorder := UiColor(urMuted);
  end;
  DrawRounded(Canvas, vBox, ScaleValue(4), vFill, vBorder);
  if FChecked then
    DrawCheckMark(Canvas, vBox, UiContrastText(vFill), ScaleValue(2));

  Canvas.Font.Assign(Font);
  if Enabled then
    Canvas.Font.Color := UiColor(urText)
  else
    Canvas.Font.Color := UiColor(urDisabledText);
  Canvas.Brush.Style := bsClear;
  vTextRect := Rect(vSize + ScaleValue(8), 0, Width, Height);
  if FGlyph <> '' then
  begin
    vGlyph := FGlyph;
    vGlyphRect := vTextRect;
    vGlyphRect.Right := Min(vGlyphRect.Right, vGlyphRect.Left + ScaleValue(20));
    Canvas.Font.Name := UiIconFontName;
    if Enabled and (UiContrast(FGlyphColor, SurfaceOf(Self)) >= 3) then
      Canvas.Font.Color := FGlyphColor;
    Canvas.TextRect(vGlyphRect, vGlyph, [tfCenter, tfVerticalCenter, tfSingleLine, tfNoPrefix]);
    Canvas.Font.Assign(Font);
    if Enabled then
      Canvas.Font.Color := UiColor(urText)
    else
      Canvas.Font.Color := UiColor(urDisabledText);
    vTextRect.Left := vGlyphRect.Right + ScaleValue(4);
  end;
  vCaption := Caption;
  Canvas.TextRect(vTextRect, vCaption, [tfLeft, tfVerticalCenter, tfSingleLine, tfNoPrefix, tfEndEllipsis]);
end;

initialization
  RegisterClass(TUiCheckGroup);

finalization
  UnRegisterClass(TUiCheckGroup);

end.
