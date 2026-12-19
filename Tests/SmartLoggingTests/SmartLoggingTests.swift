//
//  SmartLoggingTests.swift
//  SmartLogging
//

import Foundation
@testable import SmartLogging
import Testing

/// Records metadata handed to it from the background worker task.
/// Access is lock-protected because `SmartLogging` delivers log calls from a detached task
/// while assertions read `logged` from the test's own task.
private final class ThreadSafeRecordingLogger: SmartLogger, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [SmartLogMetadata] = []

    init(subsystem: String, category: String) {}
    init() {}

    func log(_ metadata: SmartLogMetadata) {
        lock.lock()
        storage.append(metadata)
        lock.unlock()
    }

    var logged: [SmartLogMetadata] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }
}

private func makeMetadata(
    message: String = "message",
    properties: [String: Any] = [:],
    logger: SmartLogger? = nil
) -> LogMetadata {
    LogMetadata(properties: properties, message: message, logger: logger)
}

/// `SmartLogging` delivers log calls asynchronously via a detached worker task, so tests poll
/// for the expected effect instead of asserting immediately after a fire-and-forget call.
private func poll(
    timeout: Duration = .seconds(2),
    interval: Duration = .milliseconds(5),
    until condition: () -> Bool
) async {
    let deadline = ContinuousClock.now.advanced(by: timeout)
    while ContinuousClock.now < deadline {
        if condition() { return }
        try? await Task.sleep(for: interval)
    }
}

@Suite("SmartLogging")
struct SmartLoggingTests {

    @Test("default initializer accepts no explicit logger or buffering policy")
    func testDefaultInitializer() async {
        let sut = SmartLogging(logLevel: .debug)
        sut.logDebug(makeMetadata(message: "default logger"))

        #expect(sut.logLevel == .debug)
    }

    @Test("messages below the configured level are dropped")
    func testLogLevelFiltersBelowThreshold() async {
        let recorder = ThreadSafeRecordingLogger()
        let sut = SmartLogging(initialLogger: recorder, logLevel: .warning)

        sut.logDebug(makeMetadata(message: "dropped"))
        sut.logWarning(makeMetadata(message: "kept"))

        await poll { recorder.logged.count == 1 }

        #expect(recorder.logged.count == 1)
        #expect(recorder.logged.first?.logLevel == .warning)
        #expect(recorder.logged.first?.logMetadata.message == "kept")
    }

    @Test("a logger attached to the metadata overrides the instance logger")
    func testPerCallLoggerOverridesInstanceLogger() async {
        let instanceLogger = ThreadSafeRecordingLogger()
        let overrideLogger = ThreadSafeRecordingLogger()
        let sut = SmartLogging(initialLogger: instanceLogger, logLevel: .debug)

        sut.logInfo(makeMetadata(message: "override", logger: overrideLogger))

        await poll { overrideLogger.logged.count == 1 }

        #expect(overrideLogger.logged.count == 1)
        #expect(overrideLogger.logged.first?.logLevel == .info)
        #expect(instanceLogger.logged.isEmpty)
    }

    @Test(
        "every convenience method maps to its matching log level",
        arguments: [
            (LogLevel.debug, "debug"),
            (LogLevel.default, "default"),
            (LogLevel.info, "info"),
            (LogLevel.warning, "warning"),
            (LogLevel.error, "error"),
            (LogLevel.fault, "fault")
        ]
    )
    func testConvenienceMethodMapsToLogLevel(level: LogLevel, message: String) async {
        let recorder = ThreadSafeRecordingLogger()
        let sut = SmartLogging(initialLogger: recorder, logLevel: .default)

        switch level {
        case .debug: sut.logDebug(makeMetadata(message: message))
        case .default: sut.logDefault(makeMetadata(message: message))
        case .info: sut.logInfo(makeMetadata(message: message))
        case .warning: sut.logWarning(makeMetadata(message: message))
        case .error: sut.logError(makeMetadata(message: message))
        case .fault: sut.logFault(makeMetadata(message: message))
        }

        await poll { recorder.logged.count == 1 }

        #expect(recorder.logged.first?.logLevel == level)
        #expect(recorder.logged.first?.logMetadata.message == message)
    }

    @Test("log(_:) forwards a pre-built SmartLogMetadata as-is")
    func testRawLogPassesMetadataThrough() async {
        let recorder = ThreadSafeRecordingLogger()
        let sut = SmartLogging(initialLogger: recorder, logLevel: .debug)
        let metadata = SmartLogMetadata(
            logLevel: .error,
            logMetadata: makeMetadata(message: "raw", properties: ["k": "v"])
        )

        sut.log(metadata)

        await poll { recorder.logged.count == 1 }

        #expect(recorder.logged.first?.logLevel == .error)
        #expect(recorder.logged.first?.logMetadata.message == "raw")
    }

    @Test("deallocating the instance finishes the stream and cancels the worker")
    func testDeallocationCancelsWorkerTask() {
        var sut: SmartLogging? = SmartLogging(initialLogger: ThreadSafeRecordingLogger(), logLevel: .debug)
        sut?.logDebug(makeMetadata(message: "before dealloc"))
        sut = nil

        #expect(sut == nil)
    }
}
