import XCTest

/// The 「渡」 slip (fold-proto design-ch18 §4): out once in 18-1, back by its bookmark, again in no letter whose lamp is on her bank; all
/// of it on screen in every language and setting. What the pictures look like is for eyes: TEST_RUNNER_LF_SHOTS=/dir.
final class Chapter18SlipUITests: PlaythroughUITests {
    override func testPlaythroughAllLevels() {}

    /// Everything a player has met before 18-1.
    private static let seen = "(stone,door,ink,tab,shadow,press,ride,glue,turn,wet,lamp,gate,roll,crane,fro,trifold,ice,slide,mirror,thaw,reply)"

    private func start(_ n: Int, _ args: [String] = [], lang: String = "zh-Hans") {
        app = XCUIApplication()
        app.launchArguments = ["-probe", "YES", "-noOpener", "YES", "-startLevel", "\(n)", "-fold.slipsSeen", Self.seen, "-AppleLanguages", "(\(lang))"] + args
        app.launchQuietly()
        f = FoldDriver(app: app)
    }
    private func any(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    func testItComesInTheFirstLetterAndNotWhereHerLampIsOnHerBank() {
        let first = ReplyUITests.plans.first { $0.chapter == 18 }!.n
        start(first)
        var slip = any("slip")
        XCTAssertTrue(slip.waitForExistence(timeout: 8), "18-1 introduces it")
        XCTAssertTrue(slip.label.contains("渡"), slip.label)
        let said = slip.value as? String ?? ""
        XCTAssertTrue(said.contains("折只动一个人") && said.contains("同格就是相遇"), said)
        for k in 0..<5 { Thread.sleep(forTimeInterval: 0.8); shot("slip-18-film\(k)") }
        app.terminate()
        start(first + 1)
        slip = any("slip")
        XCTAssertTrue(fold.waitForExistence(timeout: 8))
        XCTAssertFalse(slip.waitForExistence(timeout: 3), "18-2: the lamp is on her bank")
    }

    func testSlipEverywhere() {
        let first = ReplyUITests.plans.first { $0.chapter == 18 }!.n
        for (what, lang, args) in [("zh", "zh-Hans", []), ("en", "en", []), ("ja", "ja", []), ("ko", "ko", []), ("hc", "zh-Hans", ["-highContrast", "YES"]),
                                   ("ax", "zh-Hans", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]), ("inner", "zh-Hans", ["-duoInnerSim", "YES"])] as [(String, String, [String])] {
            start(first, ["-slipStill", "YES"] + args, lang: lang)
            let slip = any("slip")
            XCTAssertTrue(slip.waitForExistence(timeout: 8), what)
            Thread.sleep(forTimeInterval: 1)
            shot("slip-18-\(what)")
            XCTAssertTrue(app.windows.firstMatch.frame.insetBy(dx: -0.5, dy: -0.5).contains(slip.frame), "\(what): \(slip.frame)")
            app.terminate()
        }
    }

    /// 「物件」 lists it last, with its picture.
    func testObjects() {
        app = XCUIApplication()
        app.launchArguments = ["-fold.slipsSeen", "(reply,ferry)", "-screen", "objects", "-AppleLanguages", "(zh-Hans)"]
        app.launchQuietly()
        let row = any("objects.row.ferry")
        XCTAssertTrue(any("objects.title").waitForExistence(timeout: 8))
        for _ in 0..<12 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.isHittable)
        XCTAssertEqual(row.label, "渡")
        Thread.sleep(forTimeInterval: 0.6)
        shot("objects-18")
    }
}
