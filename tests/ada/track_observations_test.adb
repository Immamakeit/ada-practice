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

procedure Track_Observations_Test is
   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Ada.Containers.Count_Type;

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

   Item.Icao24 := To_Unbounded_String ("ffffff");
   Radar.Observations.Store.Save (DB, Item);
   Radar.Observations.Store.Save (DB, Item);

   Tracks := Radar.Observations.Store.Search
     (DB, "ffffff", Ada.Calendar.Clock - 60.0, Ada.Calendar.Clock);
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
      Query.Add_Param ("ffffff");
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
           & " WHERE icao24 = ? AND last_contact_at = ?");
      Changed : Integer;
   begin
      Delete.Add_Param ("ffffff");
      Delete.Add_Param (Item.Last_Contact_At);
      Delete.Execute (Changed);
   end;

   Ada.Text_IO.Put_Line ("항적 관측값 검증 테스트 통과");
end Track_Observations_Test;
