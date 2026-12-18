let suite = "recovery-" + UUID().uuidString
guard let defaults = UserDefaults(suiteName: suite) else { return }
defer { defaults.removePersistentDomain(forName: suite) }
let manager = PlayerManager(defaults: defaults)
let db = try SpiritTrials()
manager.update { $0.spirit = SpiritJourney(); $0.spirit?.enter(db); $0.coins = 71 }
manager.update { $0.coins = 72 }
defaults.set(Data([0xff, 0x00]), forKey: "envoy.pact.v1")
let restored = PlayerManager(defaults: defaults)
guard restored.status.coins == 71, restored.status.spirit?.discoveries == manager.status.spirit?.discoveries else { throw CocoaError(.fileReadCorruptFile) }
restored.reset()
defaults.set(Data(), forKey: "envoy.pact.v1")
guard PlayerManager(defaults: defaults).status.spirit == nil else { throw CocoaError(.fileReadUnknown) }
print("recovery and reset OK")
