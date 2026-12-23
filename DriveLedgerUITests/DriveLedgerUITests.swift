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
    dashboard.name = "DriveLedger – Demo Dashboard"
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
