//
//  SmartLogger.swift
//  SmartLogging
//
//  Created by Alex.personal on 15/8/25.
//
import OSLog

import Foundation

public protocol SmartLogger {
    func log(_ metadata: SmartLogMetadata)
    init(subsystem: String, category: String)
    init()
}

extension Logger: SmartLogger {
    public func log(_ metadata: SmartLogMetadata) {
		if let subsystem = metadata.logMetadata.subsystem {
			let logger = Logger(subsystem: subsystem.name, category: subsystem.category.name)
			logger.log(
				level: metadata.logLevel.asOSLogLevel,
				"\(metadata.logMetadata.message)  \(metadata.logMetadata.properties)"
			)
		} else {
			self.log(
				level: metadata.logLevel.asOSLogLevel,
				"\(metadata.logMetadata.message)  \(metadata.logMetadata.properties)"
			)
		}
    }
}
