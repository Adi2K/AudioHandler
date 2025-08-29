import XCTest
@testable import AudioHandler

final class AudioHandlerTests: XCTestCase {
    func testRecordingStateTransitions() {
        let manager = AudioRecorderManager()
        
        XCTAssertEqual(manager.recordingState, .idle)
        XCTAssertFalse(manager.isRecording)
        XCTAssertFalse(manager.isPaused)
        XCTAssertFalse(manager.hasRecording)
    }
    
    func testFormattedDuration() {
        let manager = AudioRecorderManager()
        
        manager.duration = 0
        XCTAssertEqual(manager.formattedDuration, "00:00")
        
        manager.duration = 65
        XCTAssertEqual(manager.formattedDuration, "01:05")
        
        manager.duration = 125
        XCTAssertEqual(manager.formattedDuration, "02:05")
    }
}