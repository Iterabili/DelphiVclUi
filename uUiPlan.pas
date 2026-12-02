unit uUiPlan;

interface

uses
  System.Classes, System.Types, Winapi.Messages, Vcl.Controls, Vcl.Graphics;

type
  TUiPlanItem = class
  public
    Name: string;
    ParentItem: TUiPlanItem;
    Bounds: TRect;
    Color: TColor;
    FillColor: TColor;
    Detail: string;
    Hint: string;
    Highlighted: Boolean;
    constructor Create;
    function Placed: Boolean;
  end;

  TUiPlanSource = class(TComponent)
  protected
    function GetCount: Integer; virtual; abstract;
    function GetItem(const AIndex: Integer): TUiPlanItem; virtual; abstract;
  public
    function ValidatePlacement(const AItem: TUiPlanItem; const ABounds: TRect): string; virtual;
    procedure ApplyPlacement(const AItem: TUiPlanItem; const ABounds: TRect); virtual;
    property Count: Integer read GetCount;
    property Items[const AIndex: Integer]: TUiPlanItem read GetItem;
  end;

  TUiPlan = class(TCustomControl)
  private
    FSource: TUiPlanSource;
    FPlanBounds: TRect;
    FInitialBounds: TRect;
    FZoom: Double;
    FPan: TPointF;
    FPanStart: TPoint;
    FPanButton: TMouseButton;
    FPanning: Boolean;
    FPreviousCursor: TCursor;
    FEditable: Boolean;
    FGridVisible: Boolean;
    FGridStep: Integer;
    FEmptyText, FFooterText: string;
    FSelectedItem, FDragItem: TUiPlanItem;
    FDragStart: TPoint;
    FDragBounds, FPreviewBounds: TRect;
    FDragScale: Double;
    FResizing: Boolean;
    FPlacementHint: string;
    FOnSelectionChanged, FOnPlacementHintChanged, FOnLayoutChanged: TNotifyEvent;
    procedure SetSource(const AValue: TUiPlanSource);
    procedure SetPlanBounds(const AValue: TRect);
    procedure SetEditable(const AValue: Boolean);
    procedure SetGridVisible(const AValue: Boolean);
    procedure SetGridStep(const AValue: Integer);
    procedure SetEmptyText(const AValue: string);
    procedure SetFooterText(const AValue: string);
    procedure SetSelectedItem(const AItem: TUiPlanItem);
    procedure SetPlacementHint(const AValue: string);
    procedure ZoomAt(const AFactor: Double; const APoint: TPoint);
    procedure StopPanning;
    procedure UpdateDrag(const X, Y: Integer);
    function PlacedBounds: TRect;
    function DisplayBounds(const AItem: TUiPlanItem): TRect;
    function AbsoluteBounds(const AItem: TUiPlanItem): TRect;
    function ItemRect(const AItem: TUiPlanItem; const AScale: Double; const AOrigin: TPoint): TRect;
    function ResizeGrip(const ARect: TRect): TRect;
    procedure DrawLabel(const AText: string; const ARect: TRect; const AColor: TColor; const AFlags: Cardinal);
    procedure DrawGrid(const ARect: TRect; const AScale: Double; const AOrigin: TPoint);
    procedure DrawItem(const AItem: TUiPlanItem; const ARect: TRect; const AScale: Double;
      const AOrigin: TPoint);
    procedure DrawInvalidPlacement(const AScale: Double; const AOrigin: TPoint);
    procedure WMCaptureChanged(var AMessage: TMessage); message WM_CAPTURECHANGED;
    procedure CMHintShow(var AMessage: TCMHintShow); message CM_HINTSHOW;
  protected
    function GetPlanBounds: TRect; virtual;
    function GetViewport: TRect; virtual;
    function FitScale(const ABounds, AViewport: TRect): Double;
    procedure LimitPan;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    property Panning: Boolean read FPanning;
  public
    constructor Create(AOwner: TComponent); override;
    procedure DataChanged;
    procedure Projection(out AScale: Double; out AOrigin: TPoint);
    function PlanRectToClient(const ARect: TRect; const AScale: Double; const AOrigin: TPoint): TRect;
    function ItemAt(const X, Y: Integer): TUiPlanItem;
    procedure PanBy(const ADX, ADY: Integer);
    procedure ZoomBy(const AFactor: Double);
    procedure ResetView;
    procedure FocusRect(const ARect: TRect);
    procedure FitPlan;
    procedure FocusItem(const AItem: TUiPlanItem; const AOnlyIfClipped: Boolean = False);
    function CancelPlacement(const AKeepHint: Boolean = False): Boolean;
    property PlanBounds: TRect read FPlanBounds write SetPlanBounds;
    property InitialBounds: TRect read FInitialBounds write FInitialBounds;
    property SelectedItem: TUiPlanItem read FSelectedItem write SetSelectedItem;
    property PlacementHint: string read FPlacementHint;
  published
    property Align;
    property Anchors;
    property Color;
    property Font;
    property ParentColor;
    property ParentFont;
    property ShowHint;
    property Visible;
    property Source: TUiPlanSource read FSource write SetSource;
    property Editable: Boolean read FEditable write SetEditable default False;
    property GridVisible: Boolean read FGridVisible write SetGridVisible default False;
    property GridStep: Integer read FGridStep write SetGridStep default 8;
    property EmptyText: string read FEmptyText write SetEmptyText;
    property FooterText: string read FFooterText write SetFooterText;
    property OnSelectionChanged: TNotifyEvent read FOnSelectionChanged write FOnSelectionChanged;
    property OnPlacementHintChanged: TNotifyEvent read FOnPlacementHintChanged write FOnPlacementHintChanged;
    property OnLayoutChanged: TNotifyEvent read FOnLayoutChanged write FOnLayoutChanged;
    property OnMouseDown;
    property OnDblClick;
    property OnDragOver;
    property OnDragDrop;
  end;

implementation

uses
  Winapi.Windows, System.Math, System.SysUtils, uUiTheme;

const
  cMinZoom = 0.25;
  cMaxZoom = 16.0;
  cWheelZoom = 1.25;

constructor TUiPlanItem.Create;
begin
  inherited Create;
  Color := UiColor(urInfo);
  FillColor := clNone;
end;

function TUiPlanItem.Placed: Boolean;
begin
  Result := (Bounds.Right > Bounds.Left) and (Bounds.Bottom > Bounds.Top);
end;

function TUiPlanSource.ValidatePlacement(const AItem: TUiPlanItem; const ABounds: TRect): string;
begin
  Result := '';
end;

procedure TUiPlanSource.ApplyPlacement(const AItem: TUiPlanItem; const ABounds: TRect);
begin
  AItem.Bounds := ABounds;
end;


constructor TUiPlan.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPlanBounds := Rect(0, 0, 1200, 800);
  FInitialBounds := FPlanBounds;
  FZoom := 1;
  FGridStep := 8;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csClickEvents, csDoubleClicks, csOpaque] - [csCaptureMouse];
  Color := UiColor(urBg);
  ParentFont := False;
  ApplyUiFont(Font);
end;


procedure TUiPlan.SetSource(const AValue: TUiPlanSource);
begin
  if FSource = AValue then
    Exit;
  CancelPlacement;
  SelectedItem := nil;
  if Assigned(FSource) then
    FSource.RemoveFreeNotification(Self);
  FSource := AValue;
  if Assigned(FSource) then
    FSource.FreeNotification(Self);
  DataChanged;
end;

procedure TUiPlan.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FSource) then
  begin
    FSource := nil;
    FSelectedItem := nil;
    CancelPlacement;
    DataChanged;
  end;
end;

procedure TUiPlan.DataChanged;
begin
  if HandleAllocated then
    LimitPan;
  Invalidate;
end;

procedure TUiPlan.SetEditable(const AValue: Boolean);
begin
  if FEditable = AValue then
    Exit;
  CancelPlacement;
  FEditable := AValue;
  DataChanged;
end;

procedure TUiPlan.SetGridStep(const AValue: Integer);
begin
  FGridStep := EnsureRange(AValue, 1, 1024);
  Invalidate;
end;

procedure TUiPlan.SetEmptyText(const AValue: string);
begin
  FEmptyText := AValue;
  Invalidate;
end;

procedure TUiPlan.SetFooterText(const AValue: string);
begin
  if FFooterText = AValue then
    Exit;
  FFooterText := AValue;
  DataChanged;
end;

function TUiPlan.PlacedBounds: TRect;
var
  I: Integer;
  vItem: TUiPlanItem;
begin
  Result := Rect(0, 0, 0, 0);
  if Assigned(FSource) then
    for I := 0 to FSource.Count - 1 do
    begin
      vItem := FSource.Items[I];
      if vItem.Placed and not Assigned(vItem.ParentItem) then
        UnionRect(Result, Result, vItem.Bounds);
    end;
end;

function TUiPlan.GetPlanBounds: TRect;
begin
  if not FEditable then
  begin
    Result := PlacedBounds;
    if not Result.IsEmpty then
      Exit;
  end;
  Result := FPlanBounds;
end;

procedure TUiPlan.FitPlan;
var
  vBounds: TRect;
begin
  if not FEditable then
  begin
    ResetView;
    Exit;
  end;
  vBounds := PlacedBounds;
  if vBounds.IsEmpty then
    vBounds := FInitialBounds;
  FocusRect(vBounds);
end;


procedure TUiPlan.SetPlanBounds(const AValue: TRect);
begin
  if AValue.IsEmpty or (AValue = FPlanBounds) then
    Exit;
  FPlanBounds := AValue;
  DataChanged;
end;

function TUiPlan.GetViewport: TRect;
var
  vPadding: Integer;
begin
  Result := ClientRect;
  vPadding := ScaleValue(12);
  InflateRect(Result, -vPadding, -vPadding);
  Result.Right := Max(Result.Left + 1, Result.Right);
  if FFooterText <> '' then
    Dec(Result.Bottom, ScaleValue(26));
  Result.Bottom := Max(Result.Top + 1, Result.Bottom);
end;

function TUiPlan.FitScale(const ABounds, AViewport: TRect): Double;
begin
  Result := Min(AViewport.Width / Max(1, ABounds.Width), AViewport.Height / Max(1, ABounds.Height));
end;

procedure TUiPlan.Projection(out AScale: Double; out AOrigin: TPoint);
var
  vBounds, vViewport: TRect;
begin
  vBounds := GetPlanBounds;
  vViewport := GetViewport;
  AScale := FitScale(vBounds, vViewport) * FZoom;
  AOrigin := Point(
    Round(vViewport.Left + (vViewport.Width - vBounds.Width * AScale) / 2 - vBounds.Left * AScale + FPan.X),
    Round(vViewport.Top + (vViewport.Height - vBounds.Height * AScale) / 2 - vBounds.Top * AScale + FPan.Y));
end;

function TUiPlan.PlanRectToClient(const ARect: TRect; const AScale: Double; const AOrigin: TPoint): TRect;
begin
  Result := Rect(AOrigin.X + Round(ARect.Left * AScale), AOrigin.Y + Round(ARect.Top * AScale),
    AOrigin.X + Round(ARect.Right * AScale), AOrigin.Y + Round(ARect.Bottom * AScale));
end;

procedure TUiPlan.LimitPan;
var
  vBounds, vViewport: TRect;
  vScale, vWidth, vHeight, vLimitX, vLimitY: Double;
begin
  vBounds := GetPlanBounds;
  vViewport := GetViewport;
  vScale := FitScale(vBounds, vViewport) * FZoom;
  vWidth := vBounds.Width * vScale;
  vHeight := vBounds.Height * vScale;
  vLimitX := (vViewport.Width + vWidth) / 2 - Min(vWidth, Min(vViewport.Width, ScaleValue(32)));
  vLimitY := (vViewport.Height + vHeight) / 2 - Min(vHeight, Min(vViewport.Height, ScaleValue(32)));
  FPan.X := EnsureRange(FPan.X, -vLimitX, vLimitX);
  FPan.Y := EnsureRange(FPan.Y, -vLimitY, vLimitY);
end;

procedure TUiPlan.ZoomAt(const AFactor: Double; const APoint: TPoint);
var
  vOldScale, vNewScale, vNewZoom: Double;
  vOldOrigin, vNewOrigin: TPoint;
begin
  vNewZoom := EnsureRange(FZoom * AFactor, cMinZoom, cMaxZoom);
  if SameValue(vNewZoom, FZoom) then
    Exit;
  Projection(vOldScale, vOldOrigin);
  FZoom := vNewZoom;
  Projection(vNewScale, vNewOrigin);
  FPan.X := FPan.X + APoint.X - vNewOrigin.X - (APoint.X - vOldOrigin.X) * vNewScale / vOldScale;
  FPan.Y := FPan.Y + APoint.Y - vNewOrigin.Y - (APoint.Y - vOldOrigin.Y) * vNewScale / vOldScale;
  LimitPan;
  Invalidate;
end;

procedure TUiPlan.ZoomBy(const AFactor: Double);
var
  vViewport: TRect;
begin
  vViewport := GetViewport;
  ZoomAt(AFactor, vViewport.CenterPoint);
end;

procedure TUiPlan.PanBy(const ADX, ADY: Integer);
begin
  FPan.X := FPan.X + ADX;
  FPan.Y := FPan.Y + ADY;
  LimitPan;
  Invalidate;
end;

procedure TUiPlan.ResetView;
begin
  FZoom := 1;
  FPan := PointF(0, 0);
  Invalidate;
end;

procedure TUiPlan.FocusRect(const ARect: TRect);
var
  vBounds, vViewport: TRect;
  vTargetCenter, vViewportCenter, vOrigin: TPoint;
  vScale: Double;
begin
  if ARect.IsEmpty then
    Exit;
  vBounds := GetPlanBounds;
  vViewport := GetViewport;
  vViewportCenter := vViewport.CenterPoint;
  vTargetCenter := ARect.CenterPoint;
  FZoom := EnsureRange(0.9 * FitScale(ARect, vViewport) / FitScale(vBounds, vViewport), cMinZoom, cMaxZoom);
  FPan := PointF(0, 0);
  Projection(vScale, vOrigin);
  FPan := PointF(vViewportCenter.X - vOrigin.X - vTargetCenter.X * vScale,
    vViewportCenter.Y - vOrigin.Y - vTargetCenter.Y * vScale);
  LimitPan;
  Invalidate;
end;

procedure TUiPlan.Resize;
begin
  inherited;
  if (FZoom > 0) and HandleAllocated then
    LimitPan;
  Invalidate;
end;

procedure TUiPlan.SetSelectedItem(const AItem: TUiPlanItem);
begin
  if FSelectedItem = AItem then
    Exit;
  FSelectedItem := AItem;
  SetPlacementHint('');
  Invalidate;
  if Assigned(FOnSelectionChanged) then
    FOnSelectionChanged(Self);
end;

procedure TUiPlan.SetGridVisible(const AValue: Boolean);
begin
  if FGridVisible = AValue then
    Exit;
  FGridVisible := AValue;
  Invalidate;
end;

procedure TUiPlan.SetPlacementHint(const AValue: string);
begin
  if FPlacementHint = AValue then
    Exit;
  FPlacementHint := AValue;
  if Assigned(FOnPlacementHintChanged) then
    FOnPlacementHintChanged(Self);
end;

function TUiPlan.DisplayBounds(const AItem: TUiPlanItem): TRect;
begin
  if (AItem = FDragItem) and (FPlacementHint = '') then
    Result := FPreviewBounds
  else
    Result := AItem.Bounds;
end;

procedure TUiPlan.FocusItem(const AItem: TUiPlanItem; const AOnlyIfClipped: Boolean);
var
  vRect, vVisible: TRect;
  vScale: Double;
  vOrigin: TPoint;
begin
  if not Assigned(AItem) or not AItem.Placed then
    Exit;
  if AOnlyIfClipped then
  begin
    Projection(vScale, vOrigin);
    vRect := ItemRect(AItem, vScale, vOrigin);
    if IntersectRect(vVisible, vRect, GetViewport) and (vVisible = vRect) then
      Exit;
  end;
  FocusRect(AbsoluteBounds(AItem));
end;

function TUiPlan.AbsoluteBounds(const AItem: TUiPlanItem): TRect;
var
  vParentBounds: TRect;
begin
  Result := DisplayBounds(AItem);
  if Assigned(AItem.ParentItem) then
  begin
    vParentBounds := DisplayBounds(AItem.ParentItem);
    OffsetRect(Result, vParentBounds.Left, vParentBounds.Top);
  end;
end;

function TUiPlan.ItemRect(const AItem: TUiPlanItem; const AScale: Double;
  const AOrigin: TPoint): TRect;
begin
  Result := PlanRectToClient(AbsoluteBounds(AItem), AScale, AOrigin);
end;

function TUiPlan.ResizeGrip(const ARect: TRect): TRect;
begin
  Result := ARect;
  Result.Left := Max(Result.Left, Result.Right - ScaleValue(10));
  Result.Top := Max(Result.Top, Result.Bottom - ScaleValue(10));
end;

function TUiPlan.ItemAt(const X, Y: Integer): TUiPlanItem;
var
  I: Integer;
  vItem: TUiPlanItem;
  vScale: Double;
  vOrigin: TPoint;
begin
  if not Assigned(FSource) or ((FFooterText <> '') and (Y >= GetViewport.Bottom + ScaleValue(12))) then
    Exit(nil);
  Projection(vScale, vOrigin);
  for I := FSource.Count - 1 downto 0 do
  begin
    vItem := FSource.Items[I];
    if vItem.Placed and PtInRect(ItemRect(vItem, vScale, vOrigin), Point(X, Y)) then
      Exit(vItem);
  end;
  Result := nil;
end;

procedure TUiPlan.CMHintShow(var AMessage: TCMHintShow);
var
  vItem: TUiPlanItem;
  vOrigin, vCursor: TPoint;
  vScale: Double;
begin
  AMessage.Result := 1;
  if FEditable then
    Exit;
  vCursor := AMessage.HintInfo.CursorPos;
  vItem := ItemAt(vCursor.X, vCursor.Y);
  if not Assigned(vItem) then
    Exit;
  AMessage.HintInfo.HintStr := vItem.Hint;
  if AMessage.HintInfo.HintStr = '' then
    AMessage.HintInfo.HintStr := vItem.Name;
  Projection(vScale, vOrigin);
  AMessage.HintInfo.CursorRect := ItemRect(vItem, vScale, vOrigin);
  AMessage.Result := 0;
end;

procedure TUiPlan.DrawLabel(const AText: string; const ARect: TRect; const AColor: TColor;
  const AFlags: Cardinal);
var
  vRect: TRect;
begin
  vRect := ARect;
  InflateRect(vRect, -ScaleValue(4), 0);
  if vRect.Width <= 0 then
    Exit;
  Canvas.Font.Color := AColor;
  Canvas.Brush.Style := bsClear;
  DrawText(Canvas.Handle, PChar(AText), Length(AText), vRect,
    AFlags or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX or DT_VCENTER);
  Canvas.Brush.Style := bsSolid;
end;

procedure TUiPlan.DrawGrid(const ARect: TRect; const AScale: Double; const AOrigin: TPoint);
var
  vRect: TRect;
  vStep, I, vPixel: Integer;
begin
  if not IntersectRect(vRect, ARect, ClientRect) then
    Exit;
  vStep := FGridStep;
  while vStep * AScale < ScaleValue(6) do
    vStep := vStep * 4;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := UiSurfaceTint(UiColor(urBorder), 25);
  for I := Ceil((vRect.Left - AOrigin.X) / (AScale * vStep)) to
    Floor((vRect.Right - 1 - AOrigin.X) / (AScale * vStep)) do
  begin
    vPixel := AOrigin.X + Round(I * vStep * AScale);
    Canvas.MoveTo(vPixel, vRect.Top);
    Canvas.LineTo(vPixel, vRect.Bottom);
  end;
  for I := Ceil((vRect.Top - AOrigin.Y) / (AScale * vStep)) to
    Floor((vRect.Bottom - 1 - AOrigin.Y) / (AScale * vStep)) do
  begin
    vPixel := AOrigin.Y + Round(I * vStep * AScale);
    Canvas.MoveTo(vRect.Left, vPixel);
    Canvas.LineTo(vRect.Right, vPixel);
  end;
end;

procedure TUiPlan.DrawInvalidPlacement(const AScale: Double; const AOrigin: TPoint);
var
  vRect: TRect;
begin
  if not Assigned(FDragItem) or (FPlacementHint = '') then
    Exit;
  vRect := FPreviewBounds;
  if Assigned(FDragItem.ParentItem) then
    OffsetRect(vRect, FDragItem.ParentItem.Bounds.Left, FDragItem.ParentItem.Bounds.Top);
  vRect := PlanRectToClient(vRect, AScale, AOrigin);
  vRect.Right := Max(vRect.Left + ScaleValue(4), vRect.Right);
  vRect.Bottom := Max(vRect.Top + ScaleValue(4), vRect.Bottom);
  Canvas.Pen.Width := ScaleValue(2);
  Canvas.Pen.Color := UiColor(urDanger);
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(vRect);
  Canvas.Brush.Style := bsSolid;
end;

procedure TUiPlan.DrawItem(const AItem: TUiPlanItem; const ARect: TRect;
  const AScale: Double; const AOrigin: TPoint);
var
  vNameRect, vDetailsRect, vGridRect: TRect;
  vGridOrigin: TPoint;
  vSelected, vGroup: Boolean;
begin
  vGroup := not Assigned(AItem.ParentItem);
  vSelected := (FEditable and (AItem = FSelectedItem)) or AItem.Highlighted;
  if AItem.FillColor <> clNone then
    Canvas.Brush.Color := AItem.FillColor
  else if vGroup then
    Canvas.Brush.Color := UiSurfaceTint(AItem.Color, 90)
  else
    Canvas.Brush.Color := UiColor(urCard);
  Canvas.Pen.Color := AItem.Color;
  Canvas.Pen.Width := 1;
  if vSelected then
  begin
    Canvas.Brush.Color := UiColor(urRowSelected);
    Canvas.Pen.Color := UiColor(urAccent);
    Canvas.Pen.Width := ScaleValue(2);
  end;
  Canvas.Rectangle(ARect);
  if FEditable and FGridVisible then
  begin
    if vGroup then
      vGridOrigin := ARect.TopLeft
    else
      vGridOrigin := ItemRect(AItem.ParentItem, AScale, AOrigin).TopLeft;
    vGridRect := ARect;
    InflateRect(vGridRect, -ScaleValue(2), -ScaleValue(2));
    if not vGridRect.IsEmpty then
      DrawGrid(vGridRect, AScale, vGridOrigin);
  end;

  vNameRect := ARect;
  vNameRect.Bottom := Min(ARect.Bottom, ARect.Top + Canvas.TextHeight('Wg') + ScaleValue(3));
  DrawLabel(AItem.Name, vNameRect, UiColor(urText), DT_LEFT);

  if AItem.Detail <> '' then
  begin
    vDetailsRect := ARect;
    vDetailsRect.Top := vNameRect.Bottom;
    vDetailsRect.Bottom := Min(ARect.Bottom, vDetailsRect.Top + Canvas.TextHeight('Wg'));
    if vDetailsRect.Height >= Canvas.TextHeight('Wg') then
      DrawLabel(AItem.Detail, vDetailsRect, UiColor(urText), DT_LEFT);
  end;
end;

procedure TUiPlan.Paint;
var
  vScale: Double;
  vOrigin: TPoint;
  vItem: TUiPlanItem;
  vRect: TRect;
  vHasItems: Boolean;
  I: Integer;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Font.Assign(Font);
  Projection(vScale, vOrigin);
  Canvas.Font.Height := -EnsureRange(Round(17 * vScale), ScaleValue(8), ScaleValue(15));

  vHasItems := False;
  if FEditable then
  begin
    Canvas.Pen.Color := UiColor(urBorder);
    Canvas.Pen.Width := 1;
    vRect := PlanRectToClient(FPlanBounds, vScale, vOrigin);
    Canvas.Rectangle(vRect);
    if FGridVisible then
    begin
      InflateRect(vRect, -1, -1);
      DrawGrid(vRect, vScale, vOrigin);
    end;
  end;
  if Assigned(FSource) then
  begin
    for I := 0 to FSource.Count - 1 do
    begin
      vItem := FSource.Items[I];
      if vItem.Placed and not Assigned(vItem.ParentItem) then
      begin
        vHasItems := True;
        DrawItem(vItem, ItemRect(vItem, vScale, vOrigin), vScale, vOrigin);
      end;
    end;
    for I := 0 to FSource.Count - 1 do
    begin
      vItem := FSource.Items[I];
      if vItem.Placed and Assigned(vItem.ParentItem) then
        DrawItem(vItem, ItemRect(vItem, vScale, vOrigin), vScale, vOrigin);
    end;
  end;
  if FEditable and Assigned(FSelectedItem) and FSelectedItem.Placed then
  begin
    Canvas.Brush.Color := UiColor(urAccent);
    Canvas.FillRect(ResizeGrip(ItemRect(FSelectedItem, vScale, vOrigin)));
  end;
  if not FEditable and Assigned(FSelectedItem) and FSelectedItem.Placed then
  begin
    Canvas.Pen.Color := UiColor(urAccent);
    Canvas.Pen.Width := ScaleValue(3);
    Canvas.Brush.Style := bsClear;
    Canvas.Rectangle(ItemRect(FSelectedItem, vScale, vOrigin));
    Canvas.Brush.Style := bsSolid;
  end;
  if FEditable then
    DrawInvalidPlacement(vScale, vOrigin);

  Canvas.Font.Assign(Font);
  if not vHasItems and (FEmptyText <> '') then
    DrawLabel(FEmptyText, ClientRect, UiColor(urMuted), DT_CENTER);
  if FFooterText <> '' then
  begin
    vRect := ClientRect;
    vRect.Top := vRect.Bottom - ScaleValue(26);
    Canvas.Brush.Color := Color;
    Canvas.FillRect(vRect);
    DrawLabel(FFooterText, vRect, UiColor(urMuted), DT_CENTER);
  end;
end;

procedure TUiPlan.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  vOrigin, vMouse: TPoint;
  vItem: TUiPlanItem;
begin
  if Assigned(FDragItem) and (Button <> mbLeft) then
    Exit;
  if Button in [mbMiddle, mbRight] then
  begin
    if not FPanning then
    begin
      FPanButton := Button;
      FPanStart := Point(X, Y);
      FPreviousCursor := Cursor;
      FPanning := True;
      Cursor := crSizeAll;
      MouseCapture := True;
    end;
    Exit;
  end;
  inherited;
  if not FEditable or Panning or (Button <> mbLeft) then
    Exit;
  Projection(FDragScale, vOrigin);
  vMouse := Point(X, Y);
  vItem := FSelectedItem;
  if not Assigned(vItem) or not vItem.Placed or
    not PtInRect(ResizeGrip(ItemRect(vItem, FDragScale, vOrigin)), vMouse) then
    vItem := ItemAt(X, Y);
  SelectedItem := vItem;
  FDragItem := FSelectedItem;
  if Panning or not Assigned(FDragItem) then
    Exit;
  FResizing := PtInRect(ResizeGrip(ItemRect(FDragItem, FDragScale, vOrigin)), vMouse);
  FDragStart := vMouse;
  FDragBounds := FDragItem.Bounds;
  FPreviewBounds := FDragBounds;
  SetPlacementHint('');
  MouseCapture := True;
end;

procedure TUiPlan.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  if FPanning then
  begin
    PanBy(X - FPanStart.X, Y - FPanStart.Y);
    FPanStart := Point(X, Y);
  end
  else
    inherited;
  if not Panning and Assigned(FDragItem) then
    UpdateDrag(X, Y);
end;

procedure TUiPlan.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  vChanged: Boolean;
begin
  if FPanning and (Button = FPanButton) then
  begin
    StopPanning;
    MouseCapture := False;
    Exit;
  end;
  if (Button = mbLeft) and Assigned(FDragItem) then
  begin
    UpdateDrag(X, Y);
    vChanged := (FPlacementHint = '') and (FPreviewBounds <> FDragBounds);
    if vChanged then
      FSource.ApplyPlacement(FDragItem, FPreviewBounds);
    CancelPlacement(FPlacementHint <> '');
    if vChanged and Assigned(FOnLayoutChanged) then
      FOnLayoutChanged(Self);
  end;
  inherited;
end;

procedure TUiPlan.UpdateDrag(const X, Y: Integer);
var
  vDX, vDY: Double;

  function Snap(const AOrigin: Integer; const ADelta: Double): Integer;
  begin
    if Abs(ADelta) < FGridStep / 2 then
      Exit(AOrigin);
    Result := Round((AOrigin + ADelta) / FGridStep) * FGridStep;
  end;

begin
  FPreviewBounds := FDragBounds;
  vDX := (X - FDragStart.X) / FDragScale;
  vDY := (Y - FDragStart.Y) / FDragScale;
  if FResizing then
  begin
    FPreviewBounds.Right := Snap(FDragBounds.Right, vDX);
    FPreviewBounds.Bottom := Snap(FDragBounds.Bottom, vDY);
  end
  else
    OffsetRect(FPreviewBounds, Snap(FDragBounds.Left, vDX) - FDragBounds.Left,
      Snap(FDragBounds.Top, vDY) - FDragBounds.Top);

  SetPlacementHint(FSource.ValidatePlacement(FDragItem, FPreviewBounds));
  Invalidate;
end;

function TUiPlan.CancelPlacement(const AKeepHint: Boolean): Boolean;
begin
  Result := Assigned(FDragItem);
  if not AKeepHint then
    SetPlacementHint('');
  if Result then
  begin
    FDragItem := nil;
    MouseCapture := False;
    Invalidate;
  end;
end;

procedure TUiPlan.StopPanning;
begin
  if not FPanning then
    Exit;
  FPanning := False;
  Cursor := FPreviousCursor;
end;

procedure TUiPlan.WMCaptureChanged(var AMessage: TMessage);
begin
  inherited;
  StopPanning;
  if Assigned(FDragItem) then
    CancelPlacement;
end;

function TUiPlan.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if not Assigned(FDragItem) then
    ZoomAt(Power(cWheelZoom, WheelDelta / WHEEL_DELTA), ScreenToClient(MousePos));
  Result := True;
end;

end.
