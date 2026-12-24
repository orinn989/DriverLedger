import XCTest

final class DriveLedgerUITests: XCTestCase {
  @MainActor
  func testDemoIsLabeledAndCanBeDisabled() {
    let app = XCUIApplication()
    app.launch()

    let tabs = app.tabBars.firstMatch
    let settings = tabs.buttons["Cá nhân"]
    XCTAssertTrue(settings.waitForExistence(timeout: 5))
    for title in ["Tổng quan", "Chuyến xe", "Thu chi", "Báo cáo", "Cá nhân"] {
      XCTAssertTrue(tabs.buttons[title].exists)
    }

    settings.tap()
    let toggle = app.switches["demoToggle"]
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    if toggle.value as? String == "1" {
      setSwitch(toggle, on: false)
    }

    tabs.buttons["Tổng quan"].tap()
    let enableDemo = app.buttons["enableDemo"]
    let demoBanner = app.descendants(matching: .any).matching(identifier: "demoBanner").firstMatch
    XCTAssertTrue(enableDemo.waitForExistence(timeout: 5))
    XCTAssertFalse(demoBanner.exists)
    enableDemo.tap()
    XCTAssertTrue(demoBanner.waitForExistence(timeout: 5))
    let dashboard = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    dashboard.name = "demo-dashboard"
    dashboard.lifetime = .keepAlways
    add(dashboard)

    tabs.buttons["Chuyến xe"].tap()
    XCTAssertTrue(demoBanner.waitForExistence(timeout: 5))
    XCTAssertTrue(
      app.descendants(matching: .any)
        .matching(NSPredicate(format: "label CONTAINS %@", "Đã hủy")).firstMatch.exists)

    tabs.buttons["Thu chi"].tap()
    XCTAssertTrue(demoBanner.waitForExistence(timeout: 5))

    tabs.buttons["Báo cáo"].tap()
    XCTAssertTrue(demoBanner.waitForExistence(timeout: 5))
    XCTAssertTrue(
      app.descendants(matching: .any).matching(identifier: "reportPeriod").firstMatch.exists)

    settings.tap()
    XCTAssertEqual(toggle.value as? String, "1")
    setSwitch(toggle, on: false)
    tabs.buttons["Tổng quan"].tap()
    XCTAssertTrue(enableDemo.waitForExistence(timeout: 5))
    XCTAssertFalse(demoBanner.exists)
  }

  @MainActor
  func testPersistedLedgerFeedsDashboardAndReportsAfterRelaunch() {
    let app = XCUIApplication()
    app.launchArguments = ["-DriveLedgerDemoEnabled", "NO"]
    app.launchEnvironment["DRIVELEDGER_UI_TEST_STORE_ID"] = UUID().uuidString
    app.launch()

    assertPersistedSummary(in: app, screenshot: "persisted-dashboard")
    let tabs = app.tabBars.firstMatch
    tabs.buttons["Chuyến xe"].tap()
    XCTAssertTrue(
      app.descendants(matching: .any)
        .matching(NSPredicate(format: "label CONTAINS %@", "Điểm đón kiểm thử"))
        .firstMatch.waitForExistence(timeout: 5))
    tabs.buttons["Thu chi"].tap()
    XCTAssertTrue(
      app.descendants(matching: .any)
        .matching(NSPredicate(format: "label CONTAINS %@", "Chi phí kiểm thử"))
        .firstMatch.waitForExistence(timeout: 5))

    app.terminate()
    app.launch()
    assertPersistedSummary(in: app, screenshot: "persisted-reopened-dashboard")
  }

  @MainActor
  private func assertPersistedSummary(in app: XCUIApplication, screenshot: String) {
    let profit = app.descendants(matching: .any).matching(identifier: "todayProfit").firstMatch
    XCTAssertTrue(profit.waitForExistence(timeout: 10))
    XCTAssertTrue(profit.label.contains("200.000"), profit.label)
    XCTAssertFalse(app.buttons["enableDemo"].exists)
    XCTAssertFalse(
      app.descendants(matching: .any).matching(identifier: "demoBanner").firstMatch.exists)
    attachScreenshot(named: screenshot)

    app.tabBars.firstMatch.buttons["Báo cáo"].tap()
    let period = app.descendants(matching: .any).matching(identifier: "reportPeriod").firstMatch
    XCTAssertTrue(period.waitForExistence(timeout: 5))
    period.tap()
    app.buttons["Hôm nay"].tap()
    let report = app.descendants(matching: .any).matching(identifier: "reportProfit").firstMatch
    XCTAssertTrue(report.waitForExistence(timeout: 5))
    XCTAssertTrue(report.label.contains("200.000"), report.label)
    attachScreenshot(named: "\(screenshot)-report")
    app.tabBars.firstMatch.buttons["Tổng quan"].tap()
  }

  @MainActor
  private func attachScreenshot(named name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  /// Taps the trailing control of a Form row, because the row's center is the label.
  @MainActor
  private func setSwitch(_ toggle: XCUIElement, on: Bool) {
    let expected = on ? "1" : "0"
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    let changed = NSPredicate(format: "value == %@", expected)
    let result = XCTWaiter().wait(
      for: [XCTNSPredicateExpectation(predicate: changed, object: toggle)], timeout: 5)
    XCTAssertEqual(result, .completed)
  }
}
