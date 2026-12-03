package P3Samples {
    private import ACCDomain::SensorSample;
    private import P3Domain::vehicle;

    item cameraSample : SensorSample {
        ref part redefines sourceChannel = vehicle.cameraFront;
        attribute redefines valid = true;
        attribute redefines sampleTimeMs = 1000;
        attribute redefines targetPresent = true;
        attribute redefines targetId = 12;
        attribute redefines distance = 5.5;
        attribute redefines leadSpeed = 25.5;
        attribute redefines confidence = 0.3;
    }
}