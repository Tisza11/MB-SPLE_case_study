package P2Product {
    private import ACCProductStructure::*;

    part vehicleACC : ACCProduct {
        attribute redefines productId = "P2";
        attribute redefines restartPolicy = RestartPolicy::ManualConfirm;
        attribute redefines minActiveSpeedMps = 0;
        attribute redefines maxActiveSpeedMps = 36;

        part moduleACCController : ACCAssets::ACCController;
        part moduleMonitor : ACCAssets::Monitor;
        part moduleHMI : ACCAssets::HMI;
        part moduleStopGo : ACCAssets::StopGo;
        part moduleRecorder : ACCAssets::Recorder;
        part redefines channelMonitors[1];

        part monitor_radarFront : ChannelMonitor[1] subsets channelMonitors {
            attribute redefines monitorId = "monitor-radarFront";
            attribute redefines channelId = "radarFront";
            attribute redefines confidenceCheckEnabled = false;
            attribute redefines threshold[0];
        }

        part redefines hmi[1] {
            part redefines clusterDisplay[1];
            part redefines acousticWarning[1];
            part redefines headUpDisplay[0];
            ref part redefines vibrationService[1];
        }

        part redefines steeringWheelVibrationService[1];
        bind hmi.vibrationService = steeringWheelVibrationService;
    }
}