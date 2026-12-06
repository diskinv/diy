//
//  FileKindStatistic.swift
//  DiskInventoryY
//
//  Statistics for a file type/kind
//

import SwiftUI

struct FileKindStatistic: Identifiable, Hashable {
    let id = UUID()
    let kindName: String
    let count: Int
    let totalSize: UInt64
    let color: Color

    var formattedSize: String {
        FileSizeFormatter.string(from: totalSize)
    }

    var formattedCount: String {
        count.formatted()
    }
}
