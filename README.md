# SmartLogging

A small logging library for Swift apps. You call it from any context without `await`; a single background task writes the logs in order.

## Features

- Non-blocking: log calls return immediately and are processed off the caller's thread.
- Ordered: one worker task handles every message of an instance, one at a time.
- Six levels, with a minimum level per instance.
- Optional subsystem and category for each message, to filter in Console.
- Uses Apple's `Logger` by default, or any type that conforms to `SmartLogger`.
- Configurable buffering policy.

## Requirements

- iOS 15 or macOS 14
- Swift 5.9 or later

## Installation

In Xcode, choose **File > Add Package Dependencies** and enter `https://github.com/AlexApostolSource/SmartLogging.git`, or add it to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/AlexApostolSource/SmartLogging.git", from: "3.0.0")
]
```

## Usage

```swift
import OSLog
import SmartLogging

let logging = SmartLogging(
    initialLogger: Logger(subsystem: "com.example.app", category: "general"),
    logLevel: .info
)

logging.logInfo(LogMetadata(properties: ["endpoint": "/v1/orders"], message: "Fetching orders"))
logging.logDebug(LogMetadata(properties: [:], message: "Dropped: below .info"))
```

Keep the instance alive for as long as you need it, for example in your dependency container. When it is released, its worker is cancelled and messages still in the buffer can be lost.

### Subsystem and category

```swift
struct Category: SmartLoggingCategory {
    let name: String
}

struct Subsystem: SmartLoggingSubsystem {
    let name: String
    let category: SmartLoggingCategory
}

let payments = Subsystem(name: "com.example.app", category: Category(name: "payments"))

logging.logError(
    LogMetadata(properties: ["code": 402], message: "Payment rejected", subsystem: payments)
)
```

### Custom logger

Conform to `SmartLogger` to send logs somewhere else, such as a file or a test double:

```swift
struct PrintLogger: SmartLogger {
    init() {}
    init(subsystem: String, category: String) {}

    func log(_ metadata: SmartLogMetadata) {
        print("[\(metadata.logLevel)] \(metadata.logMetadata.message)")
    }
}

let console = SmartLogging(initialLogger: PrintLogger(), logLevel: .debug)
```

You can also pass a `logger` in a single `LogMetadata` to override the instance's logger for that message.

### Buffering

Messages are buffered without a limit by default. If you log in bursts and prefer to cap memory, keep only the newest ones:

```swift
let capped = SmartLogging(logLevel: .debug, bufferingPolicy: .bufferingNewest(500))
```

## Levels

From lowest to highest: `.default`, `.debug`, `.info`, `.warning`, `.error`, `.fault`.

`OSLogType` has no warning level, so `.warning` is written as `.info`.

## Migrating from 2.x

| 2.x | 3.0 |
| --- | --- |
| `SmartLogging.shared` | Create and inject your own `SmartLogging` instance |
| `await shared.config(config:)` | `SmartLogging(initialLogger:logLevel:)` |
| `await shared.setGlobalLogLevel(_:)` | Set `logLevel` when you create the instance |
| `await logging.logInfo(_:)` | `logging.logInfo(_:)`, without `await` |
| `logQueue` in `SmartLogger` | Removed; delete it from your custom loggers |

## License

[MIT](LICENSE)
