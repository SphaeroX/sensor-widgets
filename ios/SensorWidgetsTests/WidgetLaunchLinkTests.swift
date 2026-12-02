import Foundation
import XCTest
#if canImport(SensorWidgetsCore)
@testable import SensorWidgetsCore
#endif

/// Widget tap link (Task_34), same strings as Dart `WidgetLaunchLink` and Kotlin `WidgetLaunchLink`. CI only.
final class WidgetLaunchLinkTests: XCTestCase {
    func testBuildsTheWidgetLink() {
        XCTAssertEqual(WidgetLaunchLink.build(widgetId: "widget_1"), "influxwidget://widget/widget_1")
    }

    func testPercentEncodesIdAndItemLikeDartAndKotlin() {
        XCTAssertEqual(
            WidgetLaunchLink.build(widgetId: "living room/1", itemField: "temp °C"),
            "influxwidget://widget/living%20room%2F1?item=temp%20%C2%B0C"
        )
    }

    func testOmitsAnEmptyItem() {
        XCTAssertEqual(WidgetLaunchLink.build(widgetId: "w1", itemField: ""), "influxwidget://widget/w1")
        XCTAssertEqual(WidgetLaunchLink.build(widgetId: "w1", itemField: nil), "influxwidget://widget/w1")
    }

    func testUrlIsValid() {
        XCTAssertNotNil(WidgetLaunchLink.url(widgetId: "living room/1"))
    }

    func testRecognizesWidgetLinksOnly() {
        XCTAssertTrue(WidgetLaunchLink.isWidgetLink("influxwidget://widget/w1"))
        XCTAssertFalse(WidgetLaunchLink.isWidgetLink("https://widget/w1"))
        XCTAssertFalse(WidgetLaunchLink.isWidgetLink("influxwidget://other/w1"))
    }
}
