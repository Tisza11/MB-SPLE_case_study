package ACCDomain {
    private import ScalarValues::*;

    enum def SensorKind {
        enum radar;
        enum camera;
    }

    part def SensorChannel {
        attribute channelId : String;
        attribute kind : SensorKind;
        attribute supportsConfidence : Boolean;
    }
    
    part def VehicleContext {
      part sensorChannels : SensorChannel[1..2];
  }
  
  item def SensorSample {
      ref part sourceChannel : SensorChannel[1];
      attribute valid : Boolean[1];
      attribute sampleTimeMs : Integer[1];
      attribute targetPresent : Boolean[1];
      attribute targetId : Integer[0..1];
      attribute distance : Real[0..1];
      attribute leadSpeed : Real[0..1];
      attribute confidence : Real[0..1];
  }
}