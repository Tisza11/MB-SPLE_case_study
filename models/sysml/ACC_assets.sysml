package ACCAssets {

    // Shared by all four reference profiles.
    part def ACCController;
    
    port def SensorSampleInput {
      in item sample : ACCDomain::SensorSample;
  }
  
  part def Monitor {
      port sampleIn : SensorSampleInput;
  }
  
  part def SensorSampleSource {
      port sampleOut : ~SensorSampleInput;
  }
  
  part def ChannelMonitoringPath {
      part source : SensorSampleSource;
      part monitor : Monitor;
  
      connect source.sampleOut to monitor.sampleIn;
  }
  
    part def HMI;

    // Selected according to the product configuration.
    part def StopGo;
    part def Fusion;
    part def Recorder;
    part def Update;
}