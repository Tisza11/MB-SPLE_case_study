package P3Product {
    private import ACCProductStructure::*;

    part vehicleACC : ACCProduct {
        attribute redefines productId = "P3";
        attribute redefines restartPolicy = RestartPolicy::ManualConfirm;
        attribute redefines minActiveSpeedMps = 0;
        attribute redefines maxActiveSpeedMps = 36;

        part moduleACCController : ACCAssets::ACCController;
        part moduleMonitor : ACCAssets::Monitor;
        part moduleHMI : ACCAssets::HMI;
        part moduleStopGo : ACCAssets::StopGo;
        part moduleFusion : ACCAssets::Fusion;
        part moduleRecorder : ACCAssets::Recorder;
        part redefines channelMonitors[2];

        part monitor_radarFront : ChannelMonitor[1] subsets channelMonitors {
            attribute redefines monitorId = "monitor-radarFront";
            attribute redefines channelId = "radarFront";
            attribute redefines confidenceCheckEnabled = false;
            attribute redefines threshold[0];
        }
        part monitor_cameraFront : ChannelMonitor[1] subsets channelMonitors {
            attribute redefines monitorId = "monitor-cameraFront";
            attribute redefines channelId = "cameraFront";
            attribute redefines confidenceCheckEnabled = true;
            attribute redefines threshold[1] = 0.7;
        }

        part redefines hmi[1] {
            part redefines clusterDisplay[1];
            part redefines acousticWarning[1];
            part redefines headUpDisplay[1];
            ref part redefines vibrationService[0];
        }

        part redefines steeringWheelVibrationService[0];
    }
}