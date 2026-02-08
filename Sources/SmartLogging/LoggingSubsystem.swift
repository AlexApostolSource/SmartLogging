//
//  Subsystem.swift
//  SmartLogging
//
//  Created by Alex.personal on 9/8/25.
//
import Foundation

/// Defines the identity of a logging source within the unified logging system.
///
/// Use this protocol to organize logs by module and functionality, enabling effective filtering
/// in the Console app.
public protocol SmartLoggingSubsystem {

	/// The unique identifier for the application or module.
	///
	/// - Format: Reverse DNS notation (e.g., `com.company.app` or `com.company.module`).
	var name: String { get }

	/// The specific functional area or component within the subsystem.
	///
	/// - Example: `Network`, `UI`, `Database`, or `Authentication`.
	var category: SmartLoggingCategory { get }
}


/// Defines the identity of a logging source within the unified logging system.
///
/// Use this protocol to organize logs by module and functionality, enabling effective filtering
/// in the Console app.
public protocol SmartLoggingCategory {
	var name: String { get }
}
