import Foundation

struct HardwareProfile {
    /// Total unified memory in gigabytes
    static var unifiedMemoryGB: Int {
        Int(ProcessInfo.processInfo.physicalMemory / 1_073_741_824)
    }

    /// Total active CPU cores
    static var cpuCoreCount: Int {
        ProcessInfo.processInfo.activeProcessorCount
    }

    /// Safe AI traffic vehicle cap based on unified memory
    static var recommendedMaxTraffic: Int {
        switch unifiedMemoryGB {
        case ..<16: return 3
        case 16..<32: return 6
        default: return 12
        }
    }

    /// Dynamic Reflections are a major FPS killer on 8GB–16GB Macs under translation
    static var allowDynamicReflections: Bool {
        unifiedMemoryGB >= 24
    }

    /// Lower frame latency (1) reduces input lag on Pro/Max/Ultra chips;
    /// 2 gives base M-series chips a smoother frame-pacing buffer.
    static var recommendedMaxFrameLatency: Int {
        cpuCoreCount >= 10 ? 1 : 2
    }

    /// Suggested default BeamMac preset name for first-time setup
    static var recommendedPreset: String {
        switch unifiedMemoryGB {
        case ..<16: return "smooth"
        case 16..<32: return "balanced"
        default: return "pretty"
        }
    }
}
