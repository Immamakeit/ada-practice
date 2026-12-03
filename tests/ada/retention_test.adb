with Ada.Calendar;
with Ada.Text_IO;
with ADO.Postgresql;
with ADO.Sessions;
with ADO.Sessions.Factory;
with ADO.Statements;
with Radar.Retention.Store;

procedure Retention_Test is
   use type Ada.Calendar.Time;

   Factory : ADO.Sessions.Factory.Session_Factory;
   DB : ADO.Sessions.Master_Session;

   procedure Execute_SQL (Command : String) is
      Statement : ADO.Statements.Update_Statement
        := DB.Create_Statement (Command);
      Changed : Integer;
   begin
      Statement.Execute (Changed);
   end Execute_SQL;

   procedure Require (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "실패: " & Message);
         raise Program_Error;
      end if;
   end Require;

   function Count_Payload (Payload : String) return Integer is
      Query : ADO.Statements.Query_Statement
        := DB.Create_Statement
          ("SELECT COUNT(*) FROM radar_track_observation WHERE payload = ?");
   begin
      Query.Add_Param (Payload);
      Query.Execute;
      return Query.Get_Integer (0);
   end Count_Payload;

   function Fingerprint (Command : String) return String is
      Query : ADO.Statements.Query_Statement := DB.Create_Statement (Command);
   begin
      Query.Execute;
      return Query.Get_String (0);
   end Fingerprint;
begin
   ADO.Postgresql.Initialize;
   Factory.Create ("postgresql://db:5432/ada_practice?user=ada_practice");
   DB := Factory.Get_Master_Session;

   Execute_SQL
     ("CREATE TEMP TABLE radar_track_observation ("
      & "id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,"
      & "collected_at TIMESTAMPTZ NOT NULL, payload TEXT NOT NULL)");
   Execute_SQL
     ("CREATE TEMP TABLE radar_retention_run ("
      & "id SMALLINT PRIMARY KEY, completed_at TIMESTAMPTZ NOT NULL,"
      & "max_age_days BIGINT NOT NULL, max_storage_bytes BIGINT NOT NULL,"
      & "used_before_bytes BIGINT NOT NULL, used_after_bytes BIGINT NOT NULL,"
      & "deleted_rows BIGINT NOT NULL, result_status VARCHAR(16) NOT NULL)");
   declare
      Users_Before : constant String := Fingerprint
        ("SELECT MD5(COALESCE(STRING_AGG(CAST(id AS text) || ':' "
         & "|| CAST(status AS text), ',' ORDER BY id), '')) FROM awa_user");
      Settings_Before : constant String := Fingerprint
        ("SELECT MD5(COALESCE(STRING_AGG(CAST(user_id AS text) || ':' "
         & "|| CAST(settings AS text), ',' ORDER BY user_id), '')) "
         & "FROM radar_user_settings");
   begin
   Execute_SQL
     ("INSERT INTO radar_track_observation (collected_at, payload) VALUES "
      & "(CURRENT_TIMESTAMP - INTERVAL '10 days', 'SAME_SIZE_RECORD'), "
      & "(CURRENT_TIMESTAMP - INTERVAL '2 days', 'SAME_SIZE_RECORD'), "
      & "(CURRENT_TIMESTAMP - INTERVAL '1 day', 'SAME_SIZE_RECORD')");

   declare
      By_Age : constant Radar.Retention.Store.Cleanup_Result
        := Radar.Retention.Store.Cleanup
          (DB, (Max_Age_Days => 5, Max_Storage_Bytes => 1_000_000_000));
   begin
      Require (By_Age.Configured, "기간 보관 정책이 적용되지 않음");
      Require (By_Age.Deleted_Rows = 1, "기간 만료 항적을 한 건 삭제하지 않음");
      Require
        (Count_Payload ("SAME_SIZE_RECORD") = 2,
         "기간 내 항적까지 삭제함");
   end;

   declare
      Size_Query : ADO.Statements.Query_Statement
        := DB.Create_Statement
          ("SELECT CAST(pg_column_size(observation) AS text)"
           & " FROM radar_track_observation observation"
           & " WHERE collected_at = (SELECT MAX(collected_at)"
           & " FROM radar_track_observation)");
      One_Row_Bytes : Long_Long_Integer;
      By_Size : Radar.Retention.Store.Cleanup_Result;
   begin
      Size_Query.Execute;
      One_Row_Bytes := Long_Long_Integer'Value (Size_Query.Get_String (0));
      By_Size := Radar.Retention.Store.Cleanup
        (DB, (Max_Age_Days => 36_500, Max_Storage_Bytes => One_Row_Bytes));
      Require (By_Size.Deleted_Rows = 1, "용량 초과에서 가장 오래된 행을 지우지 않음");
      Require
        (Count_Payload ("SAME_SIZE_RECORD") = 1,
         "용량 제한에 맞춰 최신 행 하나만 보존하지 않음");
      Require (By_Size.Used_After <= One_Row_Bytes, "용량 한도를 지키지 않음");
      Radar.Retention.Store.Record_Run
        (DB,
         (Max_Age_Days => 36_500, Max_Storage_Bytes => One_Row_Bytes),
         By_Size);
      declare
         Summary : constant Radar.Retention.Store.Run_Summary
           := Radar.Retention.Store.Last_Run (DB);
      begin
         Require (Summary.Has_Run, "마지막 정리 결과를 저장하지 않음");
         Require (Summary.Deleted_Rows = 1, "저장된 정리 삭제 수가 다름");
         Require
           (Summary.Used_After = By_Size.Used_After,
            "저장된 실행 후 사용량이 다름:"
            & Long_Long_Integer'Image (Summary.Used_After)
            & "/" & Long_Long_Integer'Image (By_Size.Used_After));
      end;
   end;
      Require
        (Fingerprint
           ("SELECT MD5(COALESCE(STRING_AGG(CAST(id AS text) || ':' "
            & "|| CAST(status AS text), ',' ORDER BY id), '')) FROM awa_user")
         = Users_Before,
         "보관 정리 전후 사용자 계정이 달라짐");
      Require
        (Fingerprint
           ("SELECT MD5(COALESCE(STRING_AGG(CAST(user_id AS text) || ':' "
            & "|| CAST(settings AS text), ',' ORDER BY user_id), '')) "
            & "FROM radar_user_settings") = Settings_Before,
         "보관 정리 전후 개인 설정이 달라짐");
      Ada.Text_IO.Put_Line ("항적 보관 정리 테스트 통과");
   end;
end Retention_Test;
