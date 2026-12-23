import XCTest

/// The 「封」 slip (fold-proto design-ch19 §4): out once in 19-1; all of it on screen in every language and setting. What the pictures look like is for eyes: TEST_RUNNER_LF_SHOTS=/dir.
final class Chapter19SlipUITests: PlaythroughUITests {
    override func testPlaythroughAllLevels() {}

    /// Everything a player has met before 19-1.
    private static let seen = "(stone,door,ink,tab,shadow,press,ride,glue,turn,wet,lamp,gate,roll,crane,fro,trifold,ice,slide,mirror,thaw,reply,ferry)"

    private func start(_ n: Int, _ args: [String] = [], lang: String = "zh-Hans", seen: String = Chapter19SlipUITests.seen) {
        app = XCUIApplication()
        app.launchArguments = ["-probe", "YES", "-noOpener", "YES", "-startLevel", "\(n)", "-fold.slipsSeen", seen, "-AppleLanguages", "(\(lang))"] + args
        app.launchQuietly()
        f = FoldDriver(app: app)
    }
    private func any(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    func testItComesInTheFirstLetterAndOnlyOnce() {
        let first = ReplyUITests.plans.first { $0.chapter == 19 }!.n
        start(first)
        var slip = any("slip")
        XCTAssertTrue(slip.waitForExistence(timeout: 8), "19-1 introduces it")
        XCTAssertTrue(slip.label.contains("封"), slip.label)
        let said = slip.value as? String ?? ""
        XCTAssertTrue(said.contains("蜡是纸") && said.contains("蜡一次只收一个"), said)
        for k in 0..<5 { Thread.sleep(forTimeInterval: 0.8); shot("slip-19-film\(k)") }
        app.terminate()
        start(first + 1, seen: Self.seen.replacingOccurrences(of: ")", with: ",seal)"))
        slip = any("slip")
        XCTAssertTrue(fold.waitForExistence(timeout: 8))
        XCTAssertFalse(slip.waitForExistence(timeout: 3), "19-2: met already")
    }

    func testSlipEverywhere() {
        let first = ReplyUITests.plans.first { $0.chapter == 19 }!.n
        for (what, lang, args) in [("zh", "zh-Hans", []), ("en", "en", []), ("ja", "ja", []), ("ko", "ko", []), ("hc", "zh-Hans", ["-highContrast", "YES"]),
                                   ("ax", "zh-Hans", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]), ("inner", "zh-Hans", ["-duoInnerSim", "YES"])] as [(String, String, [String])] {
            start(first, ["-slipStill", "YES"] + args, lang: lang)
            let slip = any("slip")
            XCTAssertTrue(slip.waitForExistence(timeout: 8), what)
            Thread.sleep(forTimeInterval: 1)
            shot("slip-19-\(what)")
            XCTAssertTrue(app.windows.firstMatch.frame.insetBy(dx: -0.5, dy: -0.5).contains(slip.frame), "\(what): \(slip.frame)")
            app.terminate()
        }
    }

    /// 「物件」 lists it last, with its picture.
    func testObjects() {
        app = XCUIApplication()
        app.launchArguments = ["-fold.slipsSeen", "(reply,ferry,seal)", "-screen", "objects", "-AppleLanguages", "(zh-Hans)"]
        app.launchQuietly()
        let row = any("objects.row.seal")
        XCTAssertTrue(any("objects.title").waitForExistence(timeout: 8))
        for _ in 0..<12 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.isHittable)
        XCTAssertEqual(row.label, "封")
        Thread.sleep(forTimeInterval: 0.6)
        shot("objects-19")
    }
}
