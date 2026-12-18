let db = try SpiritTrials()
let campaign = try Campaign.bundled.get()
let scene = GameScene(size: CGSize(width: 390, height: 844))
let view = SKView(frame: CGRect(x: 0,y: 0,width: 390,height: 844))
scene.configure(level: .hellArena,fighter: campaign.fighters[0],pact: campaign.pact)
view.presentScene(scene)
let suite = "walk-" + UUID().uuidString
guard let defaults = UserDefaults(suiteName:suite) else { return }
defer { defaults.removePersistentDomain(forName:suite) }
var manager = PlayerManager(defaults:defaults)
scene.spiritManager = manager
var clock = 0.0
var ticks = 0
var gate = ""
scene.onDoor = { gate = $0 }
@MainActor func advance() {
 clock += 1.0/30
 ticks += 1
 scene.update(clock)
}
@MainActor func fight() {
 guard let player = scene.childNode(withName:"//player") else { return }
 let nearby = player.parent?.children.contains { node in
    node.childNode(withName:"hp") != nil && hypot(node.position.x-player.position.x,node.position.y-player.position.y) < 178
 } ?? false
 guard nearby else { return }
 if scene.combat.health < 78 { scene.cast(db.laws.rules.seals[0]) }
 if ticks % 12 == 0 { scene.cast(db.laws.rules.seals[1]) }
 if !scene.performAttack("heavy-attack") { scene.performAttack("attack") }
}
@MainActor func walk(_ map: Dungeon, to index: Int) throws {
 guard let player = scene.childNode(withName:"//player") else { throw CocoaError(.fileReadUnknown) }
 let route = map.route(to:index)
 var cell = Int(-player.position.y/map.tileSize)*map.columns + Int(player.position.x/map.tileSize)
 for _ in 0..<map.cells.count {
    if cell == index { break }
    guard route.indices.contains(cell), route[cell] >= 0 else { throw CocoaError(.fileReadCorruptFile) }
    cell = route[cell]
    let goal = map.center(cell)
    for count in 0..<55 {
        let dx = goal.x-player.position.x, dy = goal.y-player.position.y
        if hypot(dx,dy) < 6 { break }
        scene.setMovement(x:dx/12,y:dy/12)
        advance()
        fight()
        if count == 54 || scene.combat.health <= 0 { print("blocked",cell,scene.combat.health); throw CocoaError(.fileReadUnknown) }
    }
 }
 scene.stopMovement()
 advance()
}
var results = [String]()
for stage in db.stages {
 let progress = manager.status.journey.completed
 if progress < stage.quest.chapter {
    let chapter = campaign.story.chapters[progress]
    scene.chapter = chapter
    scene.chapterNumber = progress + 1
    var json = try JSONSerialization.jsonObject(with: GameJSON.hellArena.data()) as! [String:Any]
    var generator = json["generator"] as! [String:Any]
    generator["seed"] = 729
    json["generator"] = generator
    let level = try JSONDecoder().decode(LevelDefinition.self,from:JSONSerialization.data(withJSONObject:json))
    let floor = try Dungeon(level,seed:UInt64(729+progress),content:try DungeonEncounters(),bossName:chapter.boss)
    try scene.loadLevel(level)
    scene.isPaused = false
    advance()
    guard let boss = floor.encounters.first(where:{if case .boss = $0.value{return true};return false}),
        let exit = floor.encounters.first(where:{if case .exit = $0.value{return true};return false}) else {break}
    try walk(floor,to:boss.key)
    for _ in 0..<420 { advance(); fight() }
    try walk(floor,to:exit.key)
    try scene.interact()
    guard gate == "finish" else {print("chapter blocked",chapter.boss,scene.combat.health);break}
    results.append(chapter.boss)
    manager.update { $0.spirit?.completeChapter(chapter.boss, db); $0.journey.completed = progress + 1; $0.journey.inHell = true }
    try scene.loadLevel(.ashHall)
 }
 var s = manager.status.spirit ?? SpiritJourney()
 s.enter(db)
 manager.update { $0.spirit = s }
 try scene.loadRealm(stage,state:s)
 scene.isPaused = false
 advance()
 let map = try Dungeon(stage.map.definition(name:stage.place.name),seed:729)
 try walk(map,to:stage.map.index(stage.map.shrine))
 try scene.interact()
 guard gate == "shrine" else {print("no shrine",stage.id);break}
 manager.update { $0.spirit?.rite("shield",db) }
 try walk(map,to:stage.map.index(stage.map.trail))
 try scene.interact()
 try walk(map,to:stage.map.index(stage.map.guardian))
 for i in 0..<720 {
    guard let state = manager.status.spirit else {break}
    if scene.canReachGuardian() && state.canResolve("seal",db) { scene.resolveGuardian("seal");break }
    if scene.canReachGuardian() && state.canResolve("defeat",db) { scene.resolveGuardian("defeat");break }
    if let player = scene.childNode(withName:"//player"),let foe = scene.childNode(withName:"//"+stage.spirit.name) {
        let dx = foe.position.x-player.position.x,dy = foe.position.y-player.position.y
        if hypot(dx,dy) > 85 {scene.setMovement(x:dx/12,y:dy/12)} else {scene.stopMovement()}
    }
    if i % 45 == 0 { scene.cast(db.laws.rules.seals[0]) }
    advance()
    fight()
 }
 guard manager.status.spirit?.completed.last == stage.id else { print("unresolved",stage.id,scene.combat.health,manager.status.spirit?.wounds ?? 0);break }
 try walk(map,to:stage.map.index(stage.map.gate))
 try scene.interact()
 guard gate == "gate" else {print("gate failed",stage.id,scene.combat.interaction ?? "none");break}
 results.append(stage.id)
 manager = PlayerManager(defaults:defaults)
 scene.spiritManager = manager
 try scene.loadLevel(.ashHall)
}
guard results.count == 19, manager.status.spirit?.completed.count == 16 else { throw CocoaError(.fileReadUnknown) }
print(results,ticks,manager.status.spirit?.history["seal"] ?? 0)
