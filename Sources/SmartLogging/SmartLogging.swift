import OSLog
import Foundation

// MARK: - Protocols

/// Defines the essential logging operations.
/// Conforms to `Sendable` for safe concurrent access.
public protocol SmartLoggingProtocol: Sendable {
	func logDebug(_ metadata: LogMetadata)
	func logDefault(_ metadata: LogMetadata)
	func logInfo(_ metadata: LogMetadata)
	func logWarning(_ metadata: LogMetadata)
	func logError(_ metadata: LogMetadata)
	func logFault(_ metadata: LogMetadata)
	func log(_ metadata: SmartLogMetadata)
}

// MARK: - Implementation

/// A thread-safe, high-performance logger implementing the Producer-Consumer pattern.
///
/// Uses an `AsyncStream` to decouple log submission (Producer) from processing (Consumer).
/// - **Non-blocking:** Public methods yield in O(1) time.
/// - **Safe:** A single detached background task processes logs sequentially, preventing race conditions.
/// - **Efficient:** Eliminates thread explosion and UI blocking common in unstructured concurrency.
public final class SmartLogging: SmartLoggingProtocol, Sendable {

	// MARK: - Internal Types

	/// Serialized events processed by the worker task.
	public enum LogAction {
		case standard(SmartLogMetadata)
	}

	// MARK: - State Properties

	/// The current global log filtering level.
	public let logLevel: LogLevel

	// MARK: - Stream Components

	/// The stream buffer entry point.
	private let continuation: AsyncStream<LogAction>.Continuation

	/// The single long-lived background task that consumes the stream.
	private let workerTask: Task<Void, Never>

	// MARK: - Initialization

	public init(
		initialLogger: SmartLogger = Logger(),
		logLevel: LogLevel,
		bufferingPolicy: AsyncStream<LogAction>.Continuation.BufferingPolicy = .unbounded
	) {
		self.logLevel = logLevel
		let (stream, continuation) = AsyncStream.makeStream(
			of: LogAction.self,
			bufferingPolicy: bufferingPolicy
		)
		self.continuation = continuation

		// Launch the consumer task.
		// Runs on a detached priority to avoid inheriting the caller's context (e.g., MainActor).
		self.workerTask = Task.detached(priority: .utility) {

			// Local state isolation eliminates the need for locks during processing.
			var activeLogger = initialLogger

			for await action in stream {
				switch action {
				case .standard(let metadata):
					if metadata.logLevel >= logLevel {
						let targetLogger = metadata.logger ?? activeLogger
						targetLogger.log(metadata)
					}
				}
			}
		}
	}

	deinit {
		continuation.finish()
		workerTask.cancel()
	}

	// MARK: - Logging API

	// All logging methods yield to the stream immediately (Fire-and-Forget).

	public func logDebug(_ metadata: LogMetadata) {
		continuation.yield(.standard(SmartLogMetadata(
			logLevel: .debug, logMetadata: metadata, logger: metadata.logger
		)))
	}

	public func logDefault(_ metadata: LogMetadata) {
		continuation.yield(.standard(SmartLogMetadata(
			logLevel: .default, logMetadata: metadata, logger: metadata.logger
		)))
	}

	public func logInfo(_ metadata: LogMetadata) {
		continuation.yield(.standard(SmartLogMetadata(
			logLevel: .info, logMetadata: metadata, logger: metadata.logger
		)))
	}

	public func logWarning(_ metadata: LogMetadata) {
		continuation.yield(.standard(SmartLogMetadata(
			logLevel: .warning, logMetadata: metadata, logger: metadata.logger
		)))
	}

	public func logError(_ metadata: LogMetadata) {
		continuation.yield(.standard(SmartLogMetadata(
			logLevel: .error, logMetadata: metadata, logger: metadata.logger
		)))
	}

	public func logFault(_ metadata: LogMetadata) {
		continuation.yield(.standard(SmartLogMetadata(
			logLevel: .fault, logMetadata: metadata, logger: metadata.logger
		)))
	}

	public func log(_ metadata: SmartLogMetadata) {
		continuation.yield(.standard(metadata))
	}
}
