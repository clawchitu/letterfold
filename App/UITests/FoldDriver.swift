import XCTest

/// Real one-finger drags on the book, shared by the chapter 3–4 tests and the playthrough.
struct FoldDriver {
    let app: XCUIApplication
    /// The vertical-crease spread (the Duo's inner display, -duoInnerSim): columns 0–3 left of the crease, 4–7 right.
    var vertical = false
    /// Where a closing and an opening drag take hold (normalised screen height); a smaller book, at the largest text, sits lower.
    var grip = (close: 0.30, open: 0.88)
    var fold: XCUIElement { app.descendants(matching: .any)["fold.page"] }
    /// The physical angle on the fold control (180 flat … 0 shut).
    func phys() -> Int { Int((fold.value as? String ?? "").filter(\.isNumber)) ?? -1 }
    func point(_ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
    func drag(_ y0: Double, _ y1: Double, speed: CGFloat = 400, hold: TimeInterval = 0.35) {
        point(y0).press(forDuration: 0.08, thenDragTo: point(y1), withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: hold)
        usleep(700_000)
    }
    /// One drag of `dy` (normalised screen height; > 0 pulls down = closes). Returns how many degrees it closed.
    @discardableResult func pull(_ dy: Double) -> Int {
        let before = phys()
        if vertical {
            // the vertical-crease spread (the Duo's inner display): the right page turns leftwards over the left one
            let x0 = dy > 0 ? 0.74 : 0.26
            // never less than 12 pt: the app takes a finger that moved under 10 for a tap (8 pt in -duoInnerSim's narrow window walked her on)
            let least = 12 / app.frame.width, by = dy == 0 ? 0 : (dy > 0 ? 1 : -1) * max(abs(dy), least)
            dragX(x0, min(0.98, max(0.02, x0 - by)))
            return before - phys()
        }
        let y0 = dy > 0 ? grip.close : grip.open
        drag(y0, min(0.97, max(0.04, y0 + dy)))
        return before - phys()
    }
    /// A horizontal drag across the book's middle row (the vertical-crease spread).
    func dragX(_ x0: Double, _ x1: Double, speed: CGFloat = 400, hold: TimeInterval = 0.35) {
        let p = { (x: Double) in app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)) }
        p(x0).press(forDuration: 0.08, thenDragTo: p(x1), withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: hold)
        usleep(700_000)
    }
    /// Lean the page to a physical angle with real drags, correcting like a hand would: each drag teaches it how far
    /// the page goes per point here (the gain changes with the angle). Small corrections go the safe way first
    /// (towards standing, never towards shut), then come back. Chapters 3–4 lean freely: the page stays where let go.
    @discardableResult func lean(to target: Int, tol: Int = 2) -> Int {
        var k = 0.0026                                     // screen fraction per degree, learnt as we go
        for _ in 0..<16 {
            let delta = Double(phys() - target)            // > 0: close more
            if abs(delta) <= Double(tol) { return phys() }
            let low = target < 45 && delta > 0 && phys() < 62            // creeping down towards shut: never overshoot
            var want: Double
            if low { want = min(max(delta * 0.4, 2), 6) }
            else if abs(delta) < 9 { want = delta > 0 ? -12 : delta - 12 }   // the safe way first, then back
            else { want = delta * 0.85 }
            let used = k, moved = pull(want * k)
            let landed = phys()
            // a detent says nothing about the gain, except that a drag that left the page where it was (shut) was too short
            if [0, 90, 180].contains(landed) { if moved == 0 { k = min(0.012, k * 1.5) }; continue }
            if moved != 0 && (moved > 0) == (want > 0) {
                let learnt = k * want / Double(moved)
                k = min(0.012, max(0.0008, low ? min(k, learnt) : learnt))
            } else if moved == 0 { k = min(0.012, k * 1.4) }
            // as in `creep`: a drag the app half took for a tap (14 pt: 46 → 47) says little about the gain, or the next ones go from end to end
            if !vertical && !low && abs(want * used) * app.frame.height < 20 { k = min(k, used * 1.5) }
            if !low && abs(delta) < 9 && delta > 0 { pull((12 + delta) * k * 0.9) }
            print("LEAN to \(target): now \(phys()) k=\(k)")
        }
        return phys()
    }
    /// For a figure riding a shadow: move towards a physical angle without ever passing it, either way (past the
    /// shadow's reach it would drop). Each drag covers about half of what is left.
    @discardableResult func creep(to target: Int, tol: Int = 3) -> Int {
        // past upright (91°–134°) a let-go page drops back to 90°: no drag can rest there, so a target in reach of 90°
        // means "ride up to standing". Do it in one sweep, through 90° and let go short of the lean window (≤ 134°) —
        // creeping up in small drags would stop in the lamp window again and again, and in ch. 13 every stop is a rest
        // that melts (13-5 take: the rides' stops at 60° / 70° / 82° melted the ice it must land on). The gain is
        // about 0.0035 / ° below 60°, 0.0057 / ° from 60° to 90° (the creep logs); aim ~10° past upright.
        let p0 = phys()
        if target > 90 && target - tol <= 90 && p0 > 0 && p0 < 90 {
            let below = Double(max(0, 60 - p0)), mid = Double(min(30, 90 - max(60, p0)))
            pull(-(below * 0.0035 + mid * 0.0057 + 0.05))
            print("CREEP to \(target) (one sweep to upright): now \(phys())")
            if abs(phys() - target) <= tol { return phys() }
        }
        var k = 0.0022
        for _ in 0..<20 {
            let delta = Double(phys() - target)
            if abs(delta) <= Double(tol) { return phys() }
            let want = delta * (abs(delta) > 12 ? 0.5 : 0.7)
            // never less than 12 pt (side-on `pull` sees to that): under 10 the page does not move at all, 12 are a degree or two, less than any
            // gap left here (over `tol`), so it does not go back and forth
            let by = vertical ? want * k : (want > 0 ? 1 : -1) * max(abs(want * k), 12 / app.frame.height)
            let used = k, from = phys(), moved = pull(by)
            // side-on, as in `lean`: a page that left a detent, or fell into one, says nothing about the gain (90 → 87 taught it 5 times too much)
            if vertical && moved != 0 && ([0, 90, 180].contains(from) || [0, 90, 180].contains(phys())) { k = min(k, 0.0022) }
            else if moved != 0 && (moved > 0) == (want > 0) { k = min(0.012, max(0.0008, k * want / Double(moved) * 0.9)) }
            else if moved == 0 { k = min(0.012, k * 1.5) }
            // the app takes the first 10 pt of a finger for a tap that may still come: what a drag hardly longer moves says little about the gain
            // (36, 36, 36, 35 taught it three times too much, and the next one shut the book). Half as long again at most; a page held by a
            // lock (20-4, 74°) does come loose that way
            if !vertical && abs(by) * app.frame.height < 20 { k = min(k, used * 1.5) }
            print("CREEP to \(target): now \(phys()) k=\(k)")
        }
        return phys()
    }

    func tile(_ c: Int, _ r: Int) -> XCUIElement { app.descendants(matching: .any)["tile-\(c)-\(r)"] }
    func isHere(_ c: Int, _ r: Int) -> Bool { tile(c, r).label.contains("你在这里") }
    func walk(_ c: Int, _ r: Int, wait: TimeInterval = 1.6) {
        XCTAssertTrue(tile(c, r).waitForExistence(timeout: 3), "tile-\(c)-\(r)")
        // the -duoInnerSim window (466 pt, not the real 951 pt inner display) squeezes the book to its 30 pt minimum
        // squares and clips the right page's outer column: tap a square's inner (crease-side) half on the right page
        if vertical { tile(c, r).coordinate(withNormalizedOffset: CGVector(dx: c < 4 ? 0.3 : 0.35, dy: 0.5)).tap() }
        else { tile(c, r).tapVisible(c) }
        Thread.sleep(forTimeInterval: wait)
    }
    /// The UI-test probe (-probe YES): the locked gaps, the camera pitch and the finale seal.
    func probe() -> (lock: String, cam: Int, seal: Bool) {
        let v = app.descendants(matching: .any)["probe.state"].value as? String ?? ""
        var lock = "", cam = -1, seal = false
        for part in v.split(separator: ";") {
            let kv = part.split(separator: "=", maxSplits: 1).map(String.init)
            guard kv.count == 2 || (kv.count == 1 && part.hasSuffix("=")) else { continue }
            let val = kv.count == 2 ? kv[1] : ""
            switch kv[0] { case "lock": lock = val; case "cam": cam = Int(val) ?? -1; case "seal": seal = val == "1"; default: break }
        }
        return (lock, cam, seal)
    }
    /// One field of the probe (split, aha, me = where the figure is drawn).
    func probe(_ key: String) -> String {
        let v = app.descendants(matching: .any)["probe.state"].value as? String ?? ""
        for part in v.split(separator: ";") where part.hasPrefix(key + "=") { return String(part.dropFirst(key.count + 1)) }
        return ""
    }
}

extension XCUIElement {
    /// Tap the part of a square a hand can see: with the top page leaning over, a bottom-page square by the crease is
    /// partly under it (the drawn-on-top page takes that touch), so aim away from the crease (columns 0–3 are the
    /// bottom page, lower on screen; 4–7 the top page, higher).
    func tapVisible(_ c: Int) { coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: c < 4 ? 0.75 : 0.3)).tap() }
}

extension XCUIApplication {
    /// Every test but CardOfferUITests: the Christmas card does not come out of the cover by itself (in December it would, over the test).
    func launchQuietly() { launchArguments += ["-cardOffer", "NO"]; launch() }
}
