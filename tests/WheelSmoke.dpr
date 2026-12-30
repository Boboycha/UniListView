program WheelSmoke;

{$IFDEF MSWINDOWS}
{$APPTYPE CONSOLE}
{$ENDIF}

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Diagnostics, System.Math,
  FMX.Forms, FMX.Controls, FMX.Graphics, FMX.Types, FMX.Filter.Effects,
  UniList.Control, UniList.Items, UniList.Columns, UniList.Types;

type
  TProbe = class(TUniListView)
  public
    Elapsed: Int64;
    Frames: Integer;
    procedure Paint; override;
    procedure Wheel(D: Integer; Shift: TShiftState = []);
    procedure ClickAt(X, Y: Single);
  end;

procedure TProbe.Paint;
var T: TStopwatch;
begin
  T := TStopwatch.StartNew;
  inherited;
  Inc(Elapsed, T.ElapsedTicks);
  Inc(Frames);
end;

procedure TProbe.Wheel(D: Integer; Shift: TShiftState);
var H: Boolean;
begin
  H := False;
  MouseWheel(Shift, D, H);
  if not H then raise Exception.Create('wheel not handled');
end;

procedure TProbe.ClickAt(X, Y: Single);
begin
  MouseDown(TMouseButton.mbLeft, [], X, Y);
  MouseUp(TMouseButton.mbLeft, [], X, Y);
end;

procedure Check(OK: Boolean; const Msg: string);
begin
  if not OK then raise Exception.Create(Msg);
end;

var
  Host: TForm;
  L: TProbe;
  I: Integer;
  Mode: TUniViewMode;
  Img: TBitmap;
  StartY, Slow, Fast: Single;
  Report: TStringList;
  Item: TUniListItem;

procedure Frame;
begin
  Img := L.MakeScreenshot;
  Img.Free;
end;

begin
  Report := TStringList.Create;
  try
    Application.Initialize;
    Host := TForm.CreateNew(nil);
    try
      Host.SetBounds(20, 20, 1040, 700);
      L := TProbe.Create(Host);
      L.Parent := Host;
      L.SetBounds(0, 0, 1000, 600);
      L.BeginUpdate;
      try
        L.Columns.Clear;
        for I := 0 to 4 do
        begin
          with L.Columns.Add do
          begin
            FieldName := 'f' + I.ToString;
            Caption := FieldName;
            Width := 240;
          end;
        end;
        for I := 1 to 1031 do
        begin
          Item := L.AddItem('Server ' + I.ToString, 'Group / node', 'Ready');
          Item.SetField('f0', 'Server ' + I.ToString);
          Item.SetField('f1', 'Group');
          Item.SetField('f2', 'Ready');
          Item.SetField('f3', 'node-' + I.ToString);
          Item.SetField('f4', 'Development');
        end;
      finally
        L.EndUpdate;
      end;
      Host.Show;
      Application.ProcessMessages;
      for Mode := Low(TUniViewMode) to High(TUniViewMode) do
      begin
        L.ViewMode := Mode;
        L.ScrollY := 0;
        Frame;
        L.Wheel(-3);
        Slow := L.ScrollY;
        L.ScrollY := 0;
        L.Wheel(-120);
        Fast := L.ScrollY;
        L.ScrollY := 0;
        for I := 1 to 40 do L.Wheel(-3);
        Report.Add(Format('mode %d slow %.2f wheel %.2f 40 small %.2f', [Ord(Mode), Slow, Fast, L.ScrollY]));
        L.Frames := 0;
        L.Elapsed := 0;
        for I := 1 to 40 do
        begin
          L.Wheel(-120);
          Frame;
        end;
        Check(L.Frames >= 40, 'Paint count');
        Report.Add(Format('Paint %d frames mean %.3f ms', [L.Frames,
          L.Elapsed * 1000.0 / TStopwatch.Frequency / L.Frames]));
        Check(SameValue(Fast, 48, 0.01) and SameValue(Slow, 1.2, 0.01), 'delta');
        Check(SameValue(L.ScrollY, 41 * Fast, 0.1), 'event splitting');
        L.Wheel(-240);
        Check(SameValue(L.ScrollY, 43 * Fast, 0.1), 'fast wheel');
        StartY := L.ScrollY;
        for I := 5 downto 0 do L.Wheel(-(1 shl I));
        Check(SameValue(L.ScrollY - StartY, 25.2, 0.01), 'momentum');
        L.Wheel(-10000000);
        Check(SameValue(L.ScrollY, L.ContentHeight - L.Height, 0.1), 'bottom');
        L.Wheel(10000000);
        Check(L.ScrollY = 0, 'top');
        L.Wheel(-30, [ssHorizontal]);
        Check(L.ScrollY = 0, 'horizontal event moved vertically');
        if Mode = uvmList then Check(SameValue(L.ScrollX, 12, 0.01), 'horizontal');
        L.ScrollX := 0;
      end;
      L.ViewMode := uvmList;
      L.Height := 144;
      Frame;
      L.ShowColumnChooser;
      L.Wheel(120);
      L.Wheel(-3);
      L.Wheel(3);
      for I := 1 to 40 do L.Wheel(-3);
      L.ClickAt(520, 25);
      Check(L.Columns[0].Visible and not L.Columns[1].Visible, 'chooser step');
      Check(L.ScrollY = 0, 'chooser leaked');
      L.Wheel(-1200);
      L.ClickAt(520, 116);
      Check(L.Columns[1].Visible, 'chooser reset');
      Report.Add('PASS');
    finally
      Host.Free;
    end;
  except
    on E: Exception do
    begin
      Report.Add(E.Message);
      ExitCode := 1;
    end;
  end;
  Report.SaveToFile(ChangeFileExt(ParamStr(0), '.txt'));
  Report.Free;
end.
