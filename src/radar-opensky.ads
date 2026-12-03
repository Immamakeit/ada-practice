with Ada.Calendar;
with Ada.Containers.Vectors;
with Radar.Observations;

package Radar.OpenSky is
   use type Radar.Observations.Observation;

   package Observation_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Radar.Observations.Observation);

   Invalid_Response : exception;

   -- OpenSky 상태 벡터 JSON을 검증된 관측값 목록으로 변환한다.
   function Parse_State_Vectors
     (JSON        : String;
      Collected_At : Ada.Calendar.Time)
      return Observation_Vectors.Vector;
end Radar.OpenSky;
