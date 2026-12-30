program BreadcrumbSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Types, System.UITypes,
  FMX.Forms, FMX.Graphics, FMX.Types, FMX.Filter.Effects,
  UniList.Types, UniList.Columns, UniList.Items, UniList.Control, UniList.Canvas;

type
  TProbe = class(TUniListView)
  public
    LastId: string;
    procedure Clicked(Sender: TObject; const Id: string);
    procedure CheckClick(X: Single; const Expected: string);
    procedure Snapshot(const Name: string);
  end;

procedure TProbe.Clicked(Sender: TObject; const Id: string);
begin
  LastId := Id;
end;

procedure TProbe.CheckClick(X: Single; const Expected: string);
begin
  LastId := '-';
  MouseDown(TMouseButton.mbLeft, [], X, 12);
  MouseUp(TMouseButton.mbLeft, [], X, 12);
  if LastId <> Expected then
    raise Exception.CreateFmt('x=%.2f expected "%s", got "%s"', [X, Expected, LastId]);
  if CardTreeCurrentNodeId <> '4' then CardTreeNavigateToNode('4');
end;

procedure TProbe.Snapshot(const Name: string);
var
  Image: TBitmap;
begin
  Application.ProcessMessages;
  Image := MakeScreenshot;
  try
    Image.SaveToFile(ExtractFilePath(ParamStr(0)) + Name + '.png');
  finally
    Image.Free;
  end;
end;

const
  Titles: array[0..5] of string = ('Группы', 'iiiiiiii', 'WWWWWWWW', 'Журнал', 'Тест', 'server');
var
  Host: TForm;
  List: TProbe;
  Item: TUniListItem;
  Font: IUniFont;
  Left, Right: array[0..4] of Single;
  I, Pass: Integer;
  Gap, FullWidth: Single;
begin
  try
    Application.Initialize;
    Host := TForm.CreateNew(nil);
    try
      Host.SetBounds(10, 10, 900, 360);
      List := TProbe.Create(Host);
      List.Parent := Host;
      List.SetBounds(0, 0, 560, 140);
      List.ViewMode := uvmCards;
      List.FontFamily := 'Segoe UI';
      List.FontSize := 16;
      List.TreeKeyField := 'id';
      List.TreeParentField := 'parentid';
      List.TreeMode := True;
      List.CardTreeEnabled := True;
      List.CardTreeMode := ctmNavigate;
      List.CardTreeRootCaption := Titles[0];
      List.CardTreeShowBackButton := False;
      List.CardTreeBreadcrumbSpacing := 4;
      List.OnCardTreeBreadcrumbClick := List.Clicked;
      for I := 1 to 5 do
      begin
        Item := List.AddItem(Titles[I], '');
        Item.ID := I.ToString;
        if I > 1 then Item.ParentID := (I - 1).ToString;
      end;
      Host.Show;
      if not List.CardTreeTryNavigateToNode('4') then raise Exception.Create('Navigation failed');
      Font := TUniFontFactory.Create(TUniTypefaceFactory.MakeFromName(List.FontFamily,
        TUniFontStyle.Normal), List.FontSize);
      for Pass := 1 to 2 do
      begin
        if Pass = 2 then
        begin
          List.Scale.Point := PointF(1.5, 1.5);
          List.CardTreeBreadcrumbSeparator := '>>';
          List.CardTreeBreadcrumbSpacing := 6;
        end;
        Gap := Font.MeasureText(List.CardTreeBreadcrumbSeparator) + 2 * List.CardTreeBreadcrumbSpacing;
        Left[0] := List.ContentPadding;
        for I := 0 to 4 do
        begin
          if I > 0 then Left[I] := Right[I-1] + Gap;
          Right[I] := Left[I] + Font.MeasureText(Titles[I]);
        end;
        FullWidth := Right[4] + List.ContentPadding;
        List.Width := FullWidth + 1;
        List.Snapshot('wide' + Pass.ToString);
        for I := 1 to 4 do
        begin
          List.CheckClick(Left[I] - Gap / 2, '-');
          List.CheckClick(Left[I] + 1, I.ToString);
          List.CheckClick(Right[I] - 1, I.ToString);
        end;
        List.Width := FullWidth - 1;
        List.CheckClick(Left[1] + Font.MeasureText('...') + Gap + 1, '3');
        List.Width := FullWidth - 60;
        List.Snapshot('narrow' + Pass.ToString);
        List.Width := FullWidth + 1;
        List.CheckClick(Right[2] - 1, '2');
      end;
      Writeln('BreadcrumbSmoke PASS');
    finally
      Host.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln(E.Message);
      Halt(1);
    end;
  end;
end.
