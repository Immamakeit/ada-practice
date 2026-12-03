with Ada.Calendar;
with Ada.Containers;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with ADO;
with ADO.Postgresql;
with ADO.Sessions;
with ADO.Sessions.Factory;
with ADO.Statements;
with Radar.Observations;
with Radar.Observations.Store;
with Radar.OpenSky;
with Radar.Replay;

procedure Track_Observations_Test is
   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Ada.Containers.Count_Type;

   function Fresh_Test_Icao24 return String is
      Epoch : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
      Value : Long_Long_Integer :=
        Long_Long_Integer (Ada.Calendar.Clock - Epoch) mod 16#1000000#;
      Result : String (1 .. 6);
      Hex_Chars : constant String := "0123456789abcdef";
   begin
      for Index in reverse Result'Range loop
         Result (Index) := Hex_Chars (Integer (Value mod 16) + 1);
         Value := Value / 16;
      end loop;
      return Result;
   end Fresh_Test_Icao24;

   Test_Icao : constant String := Fresh_Test_Icao24;

   Item : Radar.Observations.Observation :=
     (Icao24          => To_Unbounded_String ("a1b2c3"),
      Callsign        => To_Unbounded_String ("UAL123"),
      Origin_Country  => To_Unbounded_String ("United States"),
      Observed_At     =>
        (Has_Value => True, Value => Ada.Calendar.Clock - 30.0),
      Last_Contact_At => Ada.Calendar.Clock,
      Longitude       => (Has_Value => True, Value => -122.4),
      Latitude        => (Has_Value => True, Value => 37.6),
      Baro_Altitude   => (Has_Value => True, Value => 10_000.0),
      On_Ground       => False,
      Velocity        => (Has_Value => True, Value => 240.0),
      True_Track      => (Has_Value => True, Value => 180.0),
      Vertical_Rate   => (Has_Value => False, others => <>),
      Geo_Altitude    => (Has_Value => False, others => <>),
      Squawk          => To_Unbounded_String ("1200"),
      Spi             => False,
      Position_Source => (Has_Value => True, Value => 0),
      Category        => (Has_Value => False, others => <>),
      Collected_At    => Ada.Calendar.Clock);
   Factory : ADO.Sessions.Factory.Session_Factory;
   DB      : ADO.Sessions.Master_Session;
   Tracks  : Radar.Observations.Store.Observation_Vectors.Vector;
   Latest  : Radar.Observations.Store.Observation_Vectors.Vector;
   Parsed  : Radar.OpenSky.Observation_Vectors.Vector;

   procedure Require (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "실패: " & Message);
         raise Program_Error;
      end if;
   end Require;
begin
   Parsed := Radar.OpenSky.Parse_State_Vectors
     ("{""states"":["
      & "[""a1b2c3"",""UAL123"",""United States"",1700000000,"
      & "1700000001,-122.4,37.6,10000.0,false,240.0,180.0,0.0,null,"
      & "9900.0,""1200"",false,0,2],"
      & "[""d4e5f6"",null,""United States"",null,1700000002,"
      & "null,null,null,false,null,null,null,null,null,null,false,0,0]]}",
      Ada.Calendar.Clock);
   Require (Parsed.Length = 2, "OpenSky 상태 벡터 수가 다름");
   Require
     (Parsed.First_Element.Icao24 = To_Unbounded_String ("a1b2c3")
      and then Parsed.First_Element.Latitude.Has_Value,
      "OpenSky 위치 벡터 변환 실패");
   Require
     (not Parsed.Last_Element.Latitude.Has_Value
      and then not Parsed.Last_Element.Longitude.Has_Value,
      "위치 누락 상태를 보존하지 못함");

   declare
      Start_Time : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 1, 1);
      End_Time   : constant Ada.Calendar.Time := Start_Time + 100.0;
      Player     : Radar.Replay.Controller :=
        Radar.Replay.Create (Start_Time, End_Time);
   begin
      Radar.Replay.Play (Player, Start_Time);
      Radar.Replay.Set_Speed (Player, 2.0, Start_Time);
      Radar.Replay.Tick (Player, Start_Time + 5.0);
      Require
        (Radar.Replay.Position (Player) = Start_Time + 10.0,
         "재생 속도 배율이 적용되지 않음");
      Radar.Replay.Pause (Player, Start_Time + 7.0);
      Require
        (Radar.Replay.Position (Player) = Start_Time + 14.0
         and then not Radar.Replay.Is_Playing (Player),
         "일시 정지 전에 경과 시간이 반영되지 않음");
      Radar.Replay.Seek (Player, Start_Time - 5.0, Start_Time + 7.0);
      Require (Radar.Replay.Position (Player) = Start_Time, "시작 경계 이동 실패");
      Radar.Replay.Play (Player, Start_Time + 7.0);
      Radar.Replay.Tick (Player, Start_Time + 200.0);
      Require
        (Radar.Replay.Position (Player) = End_Time
         and then not Radar.Replay.Is_Playing (Player),
         "끝 시각 도달 후 재생이 멈추지 않음");
   end;

   ADO.Postgresql.Initialize;
   Factory.Create ("postgresql://db:5432/ada_practice?user=ada_practice");
   DB := Factory.Get_Master_Session;

   Require (Radar.Observations.Is_Valid_Observation (Item), "정상 상태 벡터 거부");

   Item.Latitude.Value := 91.0;
   Require (not Radar.Observations.Is_Valid_Observation (Item), "위도 91도 허용");
   Item.Latitude.Value := 37.6;

   Item.Latitude.Has_Value := False;
   Require
     (not Radar.Observations.Is_Valid_Observation (Item),
      "위도·경도 한쪽만 있는 위치 허용");
   Item.Latitude.Has_Value := True;

   Item.Icao24 := To_Unbounded_String ("xyz123");
   Require (not Radar.Observations.Is_Valid_Observation (Item), "잘못된 ICAO24 허용");
   Item.Icao24 := To_Unbounded_String ("a1b2c3");

   Item.Icao24 := To_Unbounded_String (Test_Icao);
   Radar.Observations.Store.Save (DB, Item);
   Radar.Observations.Store.Save (DB, Item);

   Tracks := Radar.Observations.Store.Search
     (DB, Test_Icao, Ada.Calendar.Clock - 60.0, Ada.Calendar.Clock);
   Require (Tracks.Length = 1, "항공기·시간 범위 조회 결과가 다름");
   Require
     (Tracks.First_Element.Longitude.Has_Value
      and then Tracks.First_Element.Longitude.Value < -122.0,
      "재생 조회 좌표가 저장값과 다름");

   declare
      Query : ADO.Statements.Query_Statement
        := DB.Create_Statement
          ("SELECT latitude, longitude, observed_at, collected_at, COUNT(*) OVER ()"
           & " FROM radar_track_observation"
           & " WHERE icao24 = ? AND last_contact_at = ?");
   begin
      Query.Add_Param (Test_Icao);
      Query.Add_Param (Item.Last_Contact_At);
      Query.Execute;
      Require (Query.Has_Elements, "저장한 관측값을 찾지 못함");
      Require (Query.Get_Long_Float (0) > 37.5, "저장된 위도가 다름");
      Require (Query.Get_Long_Float (1) < -122.0, "저장된 경도가 다름");
      Require
        (Query.Get_Time (2) < Query.Get_Time (3),
         "관측·수집 시각이 구분되지 않음");
      Require (Query.Get_Integer (4) = 1, "중복 관측값이 한 건으로 유지되지 않음");
   end;

   declare
      New_Item : Radar.Observations.Observation := Item;
   begin
      New_Item.Last_Contact_At := Item.Last_Contact_At + 1.0;
      New_Item.Observed_At.Value := Item.Observed_At.Value + 1.0;
      New_Item.Collected_At := Item.Collected_At + 1.0;
      New_Item.Latitude.Value := 38.0;
      Radar.Observations.Store.Save (DB, New_Item);
   end;
   Latest := Radar.Observations.Store.Latest_In_Area
     (DB, 37.0, 39.0, -123.0, -121.0);
   Require (Latest.Length = 1, "표시 범위에서 항공기당 최신 한 건을 반환하지 않음");
   Require
     (Latest.First_Element.Icao24 = To_Unbounded_String (Test_Icao)
      and then Latest.First_Element.Latitude.Value = 38.0,
      "최신 관측값을 선택하지 않음");

   Item.True_Track.Value := 360.0;
   Require (not Radar.Observations.Is_Valid_Observation (Item), "방위각 360도 허용");
   begin
      Radar.Observations.Store.Save (DB, Item);
      Require (False, "저장소가 잘못된 관측값을 받아들임");
   exception
      when Radar.Observations.Store.Invalid_Observation => null;
   end;

   declare
      Delete : ADO.Statements.Update_Statement
        := DB.Create_Statement
          ("DELETE FROM radar_track_observation"
           & " WHERE icao24 = ?");
      Changed : Integer;
   begin
      Delete.Add_Param (Test_Icao);
      Delete.Execute (Changed);
   end;

   Ada.Text_IO.Put_Line ("항적 관측값 검증 테스트 통과");
end Track_Observations_Test;
