program BelowIconActionsSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.ActnList,
  UniList.Types in '..\src\UniList.Types.pas',
  UniList.Canvas in '..\src\UniList.Canvas.pas',
  UniList.Performance in '..\src\UniList.Performance.pas',
  UniList.Items in '..\src\UniList.Items.pas',
  UniList.Vector in '..\src\UniList.Vector.pas',
  UniList.Text in '..\src\UniList.Text.pas',
  UniList.Columns in '..\src\UniList.Columns.pas',
  UniList.Theme in '..\src\UniList.Theme.pas',
  UniList.Rules in '..\src\UniList.Rules.pas',
  UniList.Search in '..\src\UniList.Search.pas',
  UniList.Control in '..\src\UniList.Control.pas';

type
  TTestList = class(TUniListView)
  public
    RowClicks, RowDoubles: Integer;
    procedure DoItemClick(const AItemIndex: Integer); override;
    procedure DoItemDoubleClick(const AItemIndex: Integer); override;
    procedure Press(const R: TRectF; DoubleClick: Boolean = False);
    procedure Hover(const R: TRectF);
  end;
  TChecks = class
    List: TTestList;
    Calls, LastRow, GenericDoubles: Integer;
    procedure Execute(Sender: TObject);
    procedure DoubleClick(Sender: TObject);
  end;

procedure Check(B: Boolean; const Msg: string);
begin
  if not B then raise Exception.Create(Msg);
end;

procedure TTestList.DoItemClick(const AItemIndex: Integer);
begin
  Inc(RowClicks);
  inherited;
end;

procedure TTestList.DoItemDoubleClick(const AItemIndex: Integer);
begin
  Inc(RowDoubles);
  inherited;
end;

procedure TTestList.Hover(const R: TRectF);
begin
  MouseMove([], R.CenterPoint.X, R.CenterPoint.Y);
end;

procedure TTestList.Press(const R: TRectF; DoubleClick: Boolean);
begin
  Hover(R);
  MouseDown(TMouseButton.mbLeft, [], R.CenterPoint.X, R.CenterPoint.Y);
  MouseUp(TMouseButton.mbLeft, [], R.CenterPoint.X, R.CenterPoint.Y);
  if DoubleClick then
  begin
    MouseDown(TMouseButton.mbLeft, [ssDouble], R.CenterPoint.X, R.CenterPoint.Y);
    MouseUp(TMouseButton.mbLeft, [], R.CenterPoint.X, R.CenterPoint.Y);
  end;
end;

procedure TChecks.Execute(Sender: TObject);
begin
  Inc(Calls);
  LastRow := List.ActionItemIndex;
end;

procedure TChecks.DoubleClick(Sender: TObject);
begin
  Inc(GenericDoubles);
end;

var
  Form, Restored: TForm;
  L, CopyList: TTestList;
  AL: TActionList;
  A: TAction;
  C: TChecks;
  Item: TUniListItem;
  R0, R1, RT, RNext: TRectF;
  Binary, Text: TMemoryStream;
  Lines: TStringList;
  B: TBitmap;
  Sizing: TUniCardSizingMode;
  Layout: TUniCardLayout;
begin
  try
    Application.Initialize;
    RegisterClass(TTestList);
    RegisterClass(TActionList);
    RegisterClass(TAction);
    Form := TForm.CreateNew(nil);
    C := TChecks.Create;
    try
      Form.Width := 500; Form.Height := 640;
      L := TTestList.Create(Form); L.Name := 'Cards'; L.Parent := Form;
      L.SetBounds(0, 0, 470, 600); L.CardWidth := 420; L.CardHeight := 72;
      L.CardMinWidth := 300;
      L.CardTemplate.AutoCardHeight := False;
      L.CardTemplate.ShowIcon := True; L.CardTemplate.ShowActions := True;
      L.Actions.Clear;
      C.List := L;
      AL := TActionList.Create(Form); AL.Name := 'Commands';
      A := TAction.Create(Form); A.Name := 'LinkAction'; A.ActionList := AL;
      A.Hint := 'Open example link'; A.OnExecute := C.Execute;
      with L.Actions.Add do
      begin
        Check(Placement = uapTrailing, 'default streaming compatibility');
        Name := 'link'; Icon := uviGitlab; Placement := uapBelowIcon;
        Width := 24; Action := A; Visibility := ucavAlways; VisibleField := 'has_link';
      end;
      with L.Actions.Add do
      begin
        Name := 'copy'; Icon := uviCopy; Placement := uapBelowIcon;
        Width := 24; Caption := 'Copy example link'; Action := A;
        Visibility := ucavAlways; VisibleField := 'has_link';
      end;
      with L.Actions.Add do begin Name := 'edit'; Icon := uviEdit; Visibility := ucavAlways; end;
      L.BeginUpdate;
      Item := L.AddItem('Example item', 'Metadata and ordinary trailing action');
      Item.SetField('icon2', 'database'); Item.SetField('has_link', True);
      Item := L.AddItem('No link', 'Below-icon actions are hidden');
      Item.SetField('has_link', False);
      L.EndUpdate;
      L.OnDblClick := C.DoubleClick;
      Form.Show; Application.ProcessMessages;
      Check(Ord(uviStarFilled) = 13, 'existing enum ordinals');
      for Layout := uclGrid to uclFullWidth do
        for Sizing in [ucsmFixed, ucsmResponsive] do
        begin
          L.CardLayout := Layout; L.CardSizingMode := Sizing;
          R0 := L.ActionBounds(0, 0); R1 := L.ActionBounds(0, 1); RT := L.ActionBounds(0, 2);
          Check(not R0.IsEmpty and not R1.IsEmpty, 'visible bounds');
          Check(R0.Left < RT.Left, Format('below-icon column versus trailing layout=%d sizing=%d left=%f trailing=%f',
            [Ord(Layout), Ord(Sizing), R0.Left, RT.Left]));
          Check(R0.Top >= L.ContentPadding + L.CardTemplate.IconBoxSize +
            L.CardTemplate.IconSize * 0.64 + 8, 'secondary icon badge preserved');
          Check(R1.Top >= R0.Bottom + 3.9, 'vertical stack gap');
          RNext := L.ActionBounds(1, 2);
          Check(R1.Bottom < RNext.Top, 'fixed-height card reserves stack');
          Check(L.ActionBounds(1, 0).IsEmpty, 'per-row visibility');
          L.Hover(R0); Check(L.Hint = A.Hint, 'bound action tooltip');
          L.Press(R0, True);
          Check(C.LastRow = 0, 'bound action item context');
          Check((L.RowClicks = 0) and (L.RowDoubles = 0) and
            (C.GenericDoubles = 0), 'action must not open item');
        end;
      A.Hint := '';
      L.Hover(L.ActionBounds(0, 1));
      Check(L.Hint = 'Copy example link', 'caption tooltip fallback');
      A.Hint := 'Open example link';
      A.Enabled := False;
      L.Press(L.ActionBounds(0, 0));
      Check(L.RowClicks = 0, 'disabled action must not open item');
      A.Enabled := True;
      Check(C.Calls = 8, 'exact bound callback count');
      L.ViewMode := uvmList;
      Check(not L.ActionBounds(0, 0).IsEmpty, 'list fallback bounds');
      L.Press(L.ActionBounds(0, 0));
      Check((C.Calls = 9) and (L.RowClicks = 0), 'list fallback action dispatch');
      L.ViewMode := uvmCards; L.CardLayout := uclGrid;
      L.Actions[2].Action := A;
      L.Press(L.ActionBounds(0, 2));
      Check((C.Calls = 10) and (L.RowClicks = 1), 'legacy trailing action item-click preserved');
      A.OnExecute := nil; L.OnDblClick := nil;
      Binary := TMemoryStream.Create; Text := TMemoryStream.Create;
      Lines := TStringList.Create;
      Restored := TForm.CreateNew(nil);
      try
        Binary.WriteComponent(Form); Binary.Position := 0;
        ObjectBinaryToText(Binary, Text); Text.Position := 0; Lines.LoadFromStream(Text);
        Check(Pos('Placement = uapBelowIcon', Lines.Text) > 0, 'FMX property streamed');
        Check(Pos('Icon = uviGitlab', Lines.Text) > 0, 'FMX enum streamed');
        Binary.Position := 0; Binary.ReadComponent(Restored);
        CopyList := Restored.FindComponent('Cards') as TTestList;
        Check((CopyList.Actions[0].Placement = uapBelowIcon) and
          (CopyList.Actions[1].Icon = uviCopy) and
          (CopyList.Actions[2].Placement = uapTrailing), 'FMX resource readback');
        Check(CopyList.Actions[0].Action = Restored.FindComponent('LinkAction'), 'bound Action fixup');
        CopyList.Actions.Assign(L.Actions);
        Check(CopyList.Actions[0].Placement = uapBelowIcon, 'collection Assign');
      finally
        Restored.Free; Lines.Free; Text.Free; Binary.Free;
      end;
      if ParamCount > 0 then
      begin
        B := L.MakeScreenshot;
        try B.SaveToFile(ParamStr(1)); finally B.Free; end;
      end;
      Writeln('BelowIconActionsSmoke: PASS');
    finally
      Form.Free; C.Free;
    end;
  except
    on E: Exception do begin Writeln(E.ClassName + ': ' + E.Message); Halt(1); end;
  end;
end.
