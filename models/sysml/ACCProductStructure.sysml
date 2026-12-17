package ACCProductStructure {
    private import ScalarValues::*;

    enum def RestartPolicy {
        enum None;
        enum ManualConfirm;
        enum AutoWindowThenConfirm;
    }

    part def ChannelMonitor {
        attribute monitorId : String[1];
        attribute channelId : String[1];
        attribute confidenceCheckEnabled : Boolean[1];
        attribute threshold : Real[0..1];
    }

    part def ClusterDisplay;
    part def AcousticWarning;
    part def HeadUpDisplay;
    part def SteeringWheelVibrationService;

    part def HMIManager {
        part clusterDisplay : ClusterDisplay[1];
        part acousticWarning : AcousticWarning[1];
        part headUpDisplay : HeadUpDisplay[0..1];
        ref part vibrationService : SteeringWheelVibrationService[0..1];
    }

    part def ACCProduct {
        attribute productId : String[1];
        attribute restartPolicy : RestartPolicy[1];
        attribute minActiveSpeedMps : Integer[1];
        attribute maxActiveSpeedMps : Integer[1];

        part channelMonitors : ChannelMonitor[1..2];
        part hmi : HMIManager[1];
        part steeringWheelVibrationService : SteeringWheelVibrationService[0..1];
    }
}