//
//  Item.swift
//  homepage-builder-app
//
//  Created by 吉田響 on 2026/02/04.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
