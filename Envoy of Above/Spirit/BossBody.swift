//
//  BossBody.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated struct BossBody: Codable, Identifiable {
    enum Weapon: String, Codable, CaseIterable {
        case hound, hook, mirror, fork, bell, scale, brush, brazier, maul, coin
        case blades, wheel, fan, spear, pearl, lamp, axe, bow, crown
    }

    let id, trim, robe, mark: String
    let weapon: Weapon
    let shoulder, torso, hem, crown, sleeve, breath, swing, tone: Double

    var valid: Bool {
        [shoulder, torso, hem, crown, sleeve].allSatisfy {
            (5...80).contains($0)
        }
            && [trim, robe].allSatisfy {
                $0.count == 7 && $0.first == "#"
                    && $0.dropFirst().allSatisfy(\.isHexDigit)
            }
            && (0.25...3).contains(breath) && (0.1...2).contains(abs(swing))
            && (80...1600).contains(tone) && mark.count == 1
    }
}
