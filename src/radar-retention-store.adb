with ADO.Statements;

package body Radar.Retention.Store is
   function Read_Policy (DB : in out ADO.Sessions.Master_Session)
                         return Policy is
      Query : ADO.Statements.Query_Statement
        := DB.Create_Statement
          ("SELECT CAST(max_age_days AS text), CAST(max_storage_bytes AS text)"
           & " FROM radar_retention_config WHERE id = 1");
      Result : Policy;
   begin
      Query.Execute;
      if Query.Has_Elements then
         Result.Max_Age_Days := Long_Long_Integer'Value (Query.Get_String (0));
         Result.Max_Storage_Bytes :=
           Long_Long_Integer'Value (Query.Get_String (1));
      end if;
      return Result;
   end Read_Policy;

   function Logical_Usage (DB : in out ADO.Sessions.Master_Session)
                           return Long_Long_Integer is
      Query : ADO.Statements.Query_Statement
        := DB.Create_Statement
          ("SELECT CAST(COALESCE(SUM(CAST(pg_column_size(observation) AS bigint)), 0) AS text)"
           & " FROM radar_track_observation observation");
   begin
      Query.Execute;
      return Long_Long_Integer'Value (Query.Get_String (0));
   end Logical_Usage;

   function Cleanup (DB : in out ADO.Sessions.Master_Session;
                     Limits : Policy)
                     return Cleanup_Result is
      Result : Cleanup_Result;
   begin
      if Limits.Max_Age_Days <= 0 or else Limits.Max_Storage_Bytes <= 0 then
         return Result;
      end if;

      Result.Configured := True;
      Result.Used_Before := Logical_Usage (DB);
      declare
         Delete : ADO.Statements.Update_Statement
           := DB.Create_Statement
             ("WITH policy AS ("
              & " SELECT CAST(? AS bigint) AS max_age_days,"
              & " CAST(? AS bigint) AS max_storage_bytes),"
              & " row_sizes AS ("
              & " SELECT observation.id, observation.collected_at,"
              & " CAST(pg_column_size(observation) AS bigint) AS row_bytes"
              & " FROM radar_track_observation observation),"
              & " age_expired AS ("
              & " SELECT row_sizes.id FROM row_sizes CROSS JOIN policy"
              & " WHERE row_sizes.collected_at < CURRENT_TIMESTAMP"
              & " - (policy.max_age_days * INTERVAL '1 day')),"
              & " age_remaining AS ("
              & " SELECT row_sizes.* FROM row_sizes"
              & " WHERE NOT EXISTS (SELECT 1 FROM age_expired"
              & " WHERE age_expired.id = row_sizes.id)),"
              & " remaining_usage AS ("
              & " SELECT CAST(COALESCE(SUM(row_bytes), 0) AS bigint) AS total_bytes"
              & " FROM age_remaining),"
              & " ranked AS ("
              & " SELECT age_remaining.id, age_remaining.row_bytes,"
              & " SUM(age_remaining.row_bytes) OVER"
              & " (ORDER BY age_remaining.collected_at, age_remaining.id)"
              & " AS bytes_through_row FROM age_remaining),"
              & " capacity_expired AS ("
              & " SELECT ranked.id FROM ranked CROSS JOIN remaining_usage"
              & " CROSS JOIN policy WHERE remaining_usage.total_bytes"
              & " > policy.max_storage_bytes AND ranked.bytes_through_row"
              & " - ranked.row_bytes < remaining_usage.total_bytes"
              & " - policy.max_storage_bytes),"
              & " expired AS (SELECT id FROM age_expired UNION"
              & " SELECT id FROM capacity_expired)"
              & " DELETE FROM radar_track_observation observation"
              & " USING expired WHERE observation.id = expired.id");
         Changed : Integer;
      begin
         Delete.Add_Param (Limits.Max_Age_Days);
         Delete.Add_Param (Limits.Max_Storage_Bytes);
         Delete.Execute (Changed);
         if Changed > 0 then
            Result.Deleted_Rows := Natural (Changed);
         end if;
      end;
      Result.Used_After := Logical_Usage (DB);
      Result.Completed_At := Ada.Calendar.Clock;
      return Result;
   end Cleanup;

   procedure Record_Run (DB : in out ADO.Sessions.Master_Session;
                         Limits : Policy;
                         Result : Cleanup_Result) is
      Store : ADO.Statements.Update_Statement
        := DB.Create_Statement
          ("INSERT INTO radar_retention_run"
           & " (id, completed_at, max_age_days, max_storage_bytes,"
           & " used_before_bytes, used_after_bytes, deleted_rows, result_status)"
           & " VALUES (1, ?, CAST(? AS bigint), CAST(? AS bigint),"
           & " CAST(? AS bigint), CAST(? AS bigint), CAST(? AS bigint), 'completed')"
           & " ON CONFLICT (id) DO UPDATE SET"
           & " completed_at = EXCLUDED.completed_at,"
           & " max_age_days = EXCLUDED.max_age_days,"
           & " max_storage_bytes = EXCLUDED.max_storage_bytes,"
           & " used_before_bytes = EXCLUDED.used_before_bytes,"
           & " used_after_bytes = EXCLUDED.used_after_bytes,"
           & " deleted_rows = EXCLUDED.deleted_rows,"
           & " result_status = EXCLUDED.result_status");
      Changed : Integer;
   begin
      Store.Add_Param (Result.Completed_At);
      Store.Add_Param (Limits.Max_Age_Days);
      Store.Add_Param (Limits.Max_Storage_Bytes);
      Store.Add_Param (Result.Used_Before);
      Store.Add_Param (Result.Used_After);
      Store.Add_Param (Long_Long_Integer (Result.Deleted_Rows));
      Store.Execute (Changed);
   end Record_Run;

   function Last_Run (DB : in out ADO.Sessions.Master_Session)
                      return Run_Summary is
      Query : ADO.Statements.Query_Statement
        := DB.Create_Statement
          ("SELECT CAST(completed_at AS text), CAST(max_age_days AS text),"
           & " CAST(max_storage_bytes AS text), CAST(used_before_bytes AS text),"
           & " CAST(used_after_bytes AS text), CAST(deleted_rows AS text),"
           & " result_status FROM radar_retention_run WHERE id = 1");
      Result : Run_Summary;
   begin
      Query.Execute;
      if Query.Has_Elements then
         Result.Has_Run := True;
         Result.Completed_At := Ada.Strings.Unbounded.To_Unbounded_String
           (Query.Get_String (0));
         Result.Limits.Max_Age_Days := Long_Long_Integer'Value
           (Query.Get_String (1));
         Result.Limits.Max_Storage_Bytes := Long_Long_Integer'Value
           (Query.Get_String (2));
         Result.Used_Before := Long_Long_Integer'Value (Query.Get_String (3));
         Result.Used_After := Long_Long_Integer'Value (Query.Get_String (4));
         Result.Deleted_Rows := Long_Long_Integer'Value (Query.Get_String (5));
         Result.Status := Ada.Strings.Unbounded.To_Unbounded_String
           (Query.Get_String (6));
      end if;
      return Result;
   end Last_Run;
end Radar.Retention.Store;
