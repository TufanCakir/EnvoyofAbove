let t = CFAbsoluteTimeGetCurrent()
let db = try SpiritTrials()
let campaign = try Campaign.bundled.get()
let scene = GameScene(size: CGSize(width: 390, height: 844))
let view = SKView(frame: CGRect(x: 0,y: 0,width: 390,height: 844))
scene.configure(level: .hellArena,fighter: campaign.fighters[0],pact: campaign.pact)
view.presentScene(scene)
let suite = UUID().uuidString
guard let defaults = UserDefaults(suiteName:suite) else {return}
defer { defaults.removePersistentDomain(forName:suite) }
let manager = PlayerManager(defaults: defaults)
scene.spiritManager = manager

print("init ms",(CFAbsoluteTimeGetCurrent()-t)*1000)
var loads=[Double](), updates=[Double](), nodes=[Int]()
@MainActor func countNodes(_ n: SKNode) -> Int { 1 + n.children.reduce(0){ $0 + countNodes($1) } }
var clock = 0.0
for stage in db.stages {
 var s = SpiritJourney()
 s.completed = db.stages.prefix(while: {$0.id != stage.id}).map(\.id)
 s.enter(db)
 manager.update { $0.spirit = s }
 let start=CFAbsoluteTimeGetCurrent()
 try scene.loadRealm(stage,state:s)
 loads.append((CFAbsoluteTimeGetCurrent()-start)*1000)
 nodes.append(countNodes(scene))
 scene.setMovement(x:0,y:1)
 scene.isPaused = false
 for _ in 0..<120 {
 let a=CFAbsoluteTimeGetCurrent()
 clock += 1.0/60
 scene.update(clock)
 updates.append((CFAbsoluteTimeGetCurrent()-a)*1000)
 }
}
print("nodes",nodes.min() ?? 0,nodes.max() ?? 0)
print("load mean",loads.reduce(0,+)/16,"ms, update p50/p95",updates.sorted()[960],updates.sorted()[1824])
let start=CFAbsoluteTimeGetCurrent()
let track = try MusicSynth.renderBundledTrack(index:15)
print("audio",track.audio.count,(CFAbsoluteTimeGetCurrent()-start)*1000)
let before = CFAbsoluteTimeGetCurrent()
for _ in 0..<100 { manager.update { $0.coins += 1 } }
print("save ms", (CFAbsoluteTimeGetCurrent()-before)*10)
