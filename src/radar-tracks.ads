package Radar.Tracks is
   type Snapshot is record
      Sequence : Natural := 0;
      Items    : Scan;
   end record;

   type Read_Result is (Updated, Completed, Source_Failed);

   protected type Store is
      procedure Publish (Items : Scan);
      procedure Close (Failed : Boolean := False);
      entry Wait_For_Update (Value : out Snapshot; Result : out Read_Result);
   private
      Latest     : Snapshot;
      Has_Update : Boolean := False;
      Is_Closed  : Boolean := False;
      Has_Failed : Boolean := False;
   end Store;
end Radar.Tracks;
