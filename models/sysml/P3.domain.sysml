package P3Domain {
    private import ACCDomain::*;

    part vehicle : VehicleContext {
        part radarFront : SensorChannel[1] subsets sensorChannels {
            attribute redefines channelId = "radarFront";
            attribute redefines kind = SensorKind::radar;
            attribute redefines supportsConfidence = false;
        }
        
        part cameraFront : SensorChannel[1] subsets sensorChannels {
            attribute redefines channelId = "cameraFront";
            attribute redefines kind = SensorKind::camera;
            attribute redefines supportsConfidence = true;
        }
    }
}