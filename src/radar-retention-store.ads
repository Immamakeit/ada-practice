with Ada.Calendar;
with ADO.Sessions;

package Radar.Retention.Store is
   type Policy is record
      Max_Age_Days : Long_Long_Integer := 0;
      Max_Storage_Bytes : Long_Long_Integer := 0;
   end record;

   type Cleanup_Result is record
      Configured : Boolean := False;
      Used_Before : Long_Long_Integer := 0;
      Used_After : Long_Long_Integer := 0;
      Deleted_Rows : Natural := 0;
      Completed_At : Ada.Calendar.Time := Ada.Calendar.Clock;
   end record;

   function Read_Policy (DB : in out ADO.Sessions.Master_Session)
                         return Policy;

   function Logical_Usage (DB : in out ADO.Sessions.Master_Session)
                           return Long_Long_Integer;

   function Cleanup (DB : in out ADO.Sessions.Master_Session;
                     Limits : Policy)
                     return Cleanup_Result;
end Radar.Retention.Store;
