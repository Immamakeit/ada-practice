package body Radar.Tracks is
   protected body Store is
      procedure Publish (Items : Scan) is
      begin
         if Is_Closed then
            raise Program_Error with "항적 저장소가 닫혔습니다.";
         end if;

         --  읽는 쪽이 느리면 대기 중인 관측값을 새 관측값으로 덮어쓴다.
         Latest := (Sequence => Latest.Sequence + 1, Items => Items);
         Has_Update := True;
      end Publish;

      procedure Close (Failed : Boolean := False) is
      begin
         Has_Failed := Failed;
         Is_Closed := True;
      end Close;

      entry Wait_For_Update (Value : out Snapshot; Result : out Read_Result)
        when Has_Update or Is_Closed
      is
      begin
         Value := Latest;
         if Has_Update then
            Has_Update := False;
            Result := Updated;
         elsif Has_Failed then
            Result := Source_Failed;
         else
            Result := Completed;
         end if;
      end Wait_For_Update;
   end Store;
end Radar.Tracks;
