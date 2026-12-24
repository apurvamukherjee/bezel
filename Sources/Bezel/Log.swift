import os

/// Unified logging: free when nobody is reading, and never called per touch frame.
enum Log {
    static let touch = Logger(subsystem: "com.apurvamukherjee.bezel", category: "touch")
    static let actions = Logger(subsystem: "com.apurvamukherjee.bezel", category: "actions")
    static let app = Logger(subsystem: "com.apurvamukherjee.bezel", category: "app")
}
