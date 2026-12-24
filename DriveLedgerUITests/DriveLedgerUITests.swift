import XCTest

final class DriveLedgerUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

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
    XCTAssertFalse(app.buttons["addTrip"].exists)
    XCTAssertTrue(
      app.descendants(matching: .any)
        .matching(NSPredicate(format: "label CONTAINS %@", "Đã hủy")).firstMatch.exists)

    tabs.buttons["Thu chi"].tap()
    XCTAssertTrue(demoBanner.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["addTransaction"].exists)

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
      app.buttons
        .matching(NSPredicate(format: "label CONTAINS %@", "Điểm đón kiểm thử"))
        .firstMatch.waitForExistence(timeout: 5))
    tabs.buttons["Thu chi"].tap()
    XCTAssertTrue(
      app.buttons
        .matching(NSPredicate(format: "label CONTAINS %@", "Chi phí kiểm thử"))
        .firstMatch.waitForExistence(timeout: 5))

    app.terminate()
    app.launch()
    assertPersistedSummary(in: app, screenshot: "persisted-reopened-dashboard")
  }

  @MainActor
  func testTripCanBeCreatedEditedAndDeletedWithoutTouchingDemoData() {
    let app = XCUIApplication()
    app.launchArguments = ["-DriveLedgerDemoEnabled", "NO"]
    app.launchEnvironment["DRIVELEDGER_UI_TEST_STORE_ID"] = UUID().uuidString
    app.launch()
    XCTAssertTrue(app.tabBars.buttons["Chuyến xe"].waitForExistence(timeout: 10))
    app.tabBars.buttons["Chuyến xe"].tap()
    app.buttons["addTrip"].tap()
    let start = app.textFields["tripStart"]
    XCTAssertTrue(start.waitForExistence(timeout: 5))
    enterText("Chuyen tao moi", in: start, app: app)
    let destination = app.textFields["tripDestination"]
    enterText("Diem den moi", in: destination, app: app)
    app.buttons["saveTrip"].tap()
    let created = app.buttons
      .matching(NSPredicate(format: "label CONTAINS %@", "Chuyen tao moi")).firstMatch
    XCTAssertTrue(created.waitForExistence(timeout: 10))
    created.tap()
    app.buttons["editTrip"].tap()
    XCTAssertTrue(app.textFields["tripDestination"].waitForExistence(timeout: 5))
    enterText(" da sua", in: app.textFields["tripDestination"], app: app)
    app.buttons["saveTrip"].tap()
    let updated = app.staticTexts
      .matching(NSPredicate(format: "label CONTAINS %@", "Diem den moi da sua")).firstMatch
    XCTAssertTrue(updated.waitForExistence(timeout: 10))
    app.buttons["Xóa chuyến xe"].tap()
    app.buttons.matching(identifier: "confirmDeleteTrip").firstMatch.tap()
    XCTAssertTrue(app.buttons["addTrip"].waitForExistence(timeout: 10))
    XCTAssertFalse(created.exists)
    app.terminate()
    app.launch()
    app.tabBars.buttons["Chuyến xe"].tap()
    XCTAssertFalse(created.exists)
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
  func testTransactionAndTripPaymentUseThePersistedLedger() {
    let app = XCUIApplication()
    app.launchArguments = ["-DriveLedgerDemoEnabled", "NO"]
    app.launchEnvironment["DRIVELEDGER_UI_TEST_STORE_ID"] = UUID().uuidString
    app.launch()
    XCTAssertTrue(app.tabBars.buttons["Thu chi"].waitForExistence(timeout: 10))
    app.tabBars.buttons["Thu chi"].tap()
    app.buttons["addTransaction"].tap()
    let title = app.textFields["transactionTitle"]
    XCTAssertTrue(title.waitForExistence(timeout: 5))
    enterText("Khoan chi moi", in: title, app: app)
    enterText("100000", in: app.textFields["transactionAmount"], app: app)
    app.buttons["saveTransaction"].tap()
    let created = app.buttons
      .matching(NSPredicate(format: "label CONTAINS %@", "Khoan chi moi")).firstMatch
    XCTAssertTrue(created.waitForExistence(timeout: 10))
    created.tap()
    XCTAssertTrue(app.buttons["editTransaction"].waitForExistence(timeout: 5))
    app.buttons["Xóa thu chi"].tap()
    app.buttons.matching(identifier: "confirmDeleteTransaction").firstMatch.tap()
    XCTAssertTrue(app.buttons["addTransaction"].waitForExistence(timeout: 10))
    XCTAssertFalse(created.exists)

    app.tabBars.buttons["Chuyến xe"].tap()
    app.buttons
      .matching(NSPredicate(format: "label CONTAINS %@", "Điểm đón kiểm thử")).firstMatch.tap()
    let settlement = app.buttons["tripSettlement"]
    for _ in 0..<4 where !settlement.isHittable { app.swipeUp() }
    XCTAssertTrue(settlement.exists)
    settlement.tap()
    let addPayment = app.buttons["addTripPayment"]
    XCTAssertTrue(addPayment.waitForExistence(timeout: 5))
    if !addPayment.isHittable { app.swipeUp() }
    addPayment.tap()
    XCTAssertTrue(app.buttons["saveTripPayment"].waitForExistence(timeout: 5))
    app.buttons["saveTripPayment"].tap()
    let receivable = app.descendants(matching: .any).matching(identifier: "tripReceivable")
      .firstMatch
    XCTAssertTrue(receivable.waitForExistence(timeout: 10))
    let settled = NSPredicate(format: "NOT (label CONTAINS %@)", "250.000")
    XCTAssertEqual(
      XCTWaiter().wait(
        for: [XCTNSPredicateExpectation(predicate: settled, object: receivable)], timeout: 10),
      .completed)
    attachScreenshot(named: "settled-trip")
    app.terminate()
    app.launch()
    app.tabBars.buttons["Thu chi"].tap()
    XCTAssertFalse(created.exists)
  }

  @MainActor
  private func attachScreenshot(named name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  func testDashboardLightAtLargestTextSize() throws {
    try auditLargestText(appearance: "light", settings: false)
  }
  @MainActor
  func testDashboardDarkAtLargestTextSize() throws {
    try auditLargestText(appearance: "dark", settings: false)
  }
  @MainActor
  func testSettingsLightAtLargestTextSize() throws {
    try auditLargestText(appearance: "light", settings: true)
  }
  @MainActor
  func testSettingsDarkAtLargestTextSize() throws {
    try auditLargestText(appearance: "dark", settings: true)
  }

  @MainActor
  private func auditLargestText(appearance: String, settings: Bool) throws {
    let app = XCUIApplication()
    app.launchArguments = ["-DriveLedgerDemoEnabled", "NO"]
    app.launchEnvironment["DRIVELEDGER_UI_TEST_STORE_ID"] = UUID().uuidString
    app.launchEnvironment["DRIVELEDGER_UI_TEST_APPEARANCE"] = appearance
    app.launchEnvironment["DRIVELEDGER_UI_TEST_LARGE_TEXT"] = "1"
    app.launch()
    XCTAssertTrue(app.tabBars.buttons["Cá nhân"].waitForExistence(timeout: 15))
    let profit = app.descendants(matching: .any).matching(identifier: "todayProfit").firstMatch
    XCTAssertTrue(profit.waitForExistence(timeout: 10))
    if settings { app.tabBars.buttons["Cá nhân"].tap() }
    attachScreenshot(
      named: "\(settings ? "settings" : "dashboard")-\(appearance)-accessibility-xxxl")
    try app.performAccessibilityAudit(for: [.contrast, .sufficientElementDescription, .trait])
    app.terminate()
  }

  @MainActor
  func testVehicleCanBeCreatedAndReopenedFromSettings() {
    let app = XCUIApplication()
    app.launchArguments = ["-DriveLedgerDemoEnabled", "NO"]
    app.launchEnvironment["DRIVELEDGER_UI_TEST_STORE_ID"] = UUID().uuidString
    app.launch()
    XCTAssertTrue(app.tabBars.buttons["Cá nhân"].waitForExistence(timeout: 10))
    app.tabBars.buttons["Cá nhân"].tap()
    app.buttons["vehiclesLink"].tap()
    app.buttons["addVehicle"].tap()
    let name = app.textFields["vehicleName"]
    XCTAssertTrue(name.waitForExistence(timeout: 5))
    enterText("Xe test", in: name, app: app)
    app.buttons["saveVehicle"].tap()
    XCTAssertTrue(app.staticTexts["Xe test"].waitForExistence(timeout: 10))
    app.staticTexts["Xe test"].tap()
    let maintenance = app.buttons["Thêm bảo dưỡng"]
    for _ in 0..<4 where !maintenance.exists { app.swipeUp() }
    XCTAssertTrue(maintenance.waitForExistence(timeout: 5))
    attachScreenshot(named: "vehicle-summary")
    app.terminate()
    app.launch()
    app.tabBars.buttons["Cá nhân"].tap()
    app.buttons["vehiclesLink"].tap()
    XCTAssertTrue(app.staticTexts["Xe test"].waitForExistence(timeout: 10))
  }

  @MainActor
  private func enterText(_ text: String, in field: XCUIElement, app: XCUIApplication) {
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    field.tap()
    // A newly presented sheet can finish its transition after the field first appears.
    if !app.keyboards.firstMatch.waitForExistence(timeout: 5) { field.tap() }
    field.typeText(text)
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
