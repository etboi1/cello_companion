import Testing
@testable import Project2

struct TempoEntryTests {
    @Test(arguments: [("120", 120), (" 72 ", 72), ("30", 30), ("300", 300), ("0300", 300)])
    func aTypedTempoInRangeIsUsedAsIs(text: String, bpm: Int) {
        #expect(TempoEntry(text) == .accepted(bpm))
    }

    @Test(arguments: [("10", 30), ("0", 30), ("-5", 30), ("500", 300), ("99999", 300)])
    func aTypedTempoOutOfRangeIsClampedWithAMessage(text: String, bpm: Int) {
        let entry = TempoEntry(text)
        #expect(entry.bpm == bpm)
        #expect(entry.message == "Tempo goes from 30 to 300 BPM, so it's set to \(bpm).")
    }

    @Test(arguments: ["", "   ", "abc", "12.5", "1 20", "120bpm", "5-3", "-", "٣٠"])
    func somethingThatIsNotAWholeNumberIsRejected(text: String) {
        let entry = TempoEntry(text)
        #expect(entry == .rejected)
        #expect(entry.bpm == nil)
        #expect(entry.message == "Type a whole number of beats per minute, from 30 to 300.")
    }
}
