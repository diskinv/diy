//
//  FileSizeFormatter.swift
//  DiskInventoryY
//
//  Human-readable file size formatting
//

import Foundation

enum FileSizeFormatter {
    private static let byteCountFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useAll]
        formatter.countStyle = .file
        return formatter
    }()

    static func string(from bytes: UInt64) -> String {
        byteCountFormatter.string(fromByteCount: Int64(bytes))
    }
}
