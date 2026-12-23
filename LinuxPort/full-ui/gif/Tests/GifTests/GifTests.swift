import Foundation
import PlatformServices
import XCTest
import TGGifConverter

final class GifTests: XCTestCase {
    func testFrames() throws {
        let done = expectation(description: "converter")
        DispatchQueue.global().async {
            defer { done.fulfill() }
            let image = PlatformBitmap(width: 16, height: 16, rgba8: Data(repeating: 255, count: 1024))!
            let dest = "/build/ui-ffmpeg/test.mp4"
            var finished = 0, errors = 0
            func run(_ durations: [Double], cancel: Bool = false) {
                TGGifConverter.convertFrames(count: UInt(durations.count),size: CGSize(width:16,height:16),
                    exportPath:dest,frameProvider:{ i in
                        TGGifConverterFrame(image:image,duration:durations[Int(i)])
                    },completionHandler:{ _ in finished += 1 },errorHandler:{ errors += 1 },cancelHandler:{cancel})
            }
            run([0,0.2,0.05])
            XCTAssertEqual(finished,1)
            let original = try? Data(contentsOf:URL(fileURLWithPath:dest))
            XCTAssertNotNil(original)
            run([0.1],cancel:true)
            run([0.1,.nan])
            run([])
            XCTAssertEqual(finished,1)
            XCTAssertEqual(errors,2)
            XCTAssertEqual(original,try? Data(contentsOf:URL(fileURLWithPath:dest)))
        }
        wait(for:[done],timeout:30)
    }
}
