import XCTest
import CoreImage
@testable import HomePadCore

final class CameraTests: XCTestCase {
    func testFrameEncoding() throws {
        let image = CIImage(color: .blue).cropped(to: CGRect(x: 0, y: 0, width: 320, height: 240))
        let frame = try CameraFrame.encode(image, detect: false, context: CIContext(options: [.useSoftwareRenderer: true]))
        XCTAssertNil(frame.faces)
        let detected = try CameraFrame.encode(image, detect: true, context: CIContext())
        XCTAssertEqual(detected.faces, 0)
        XCTAssertEqual(CIImage(data: frame.jpeg)?.extent, image.extent)
    }
}
