import Foundation

struct AudioBacklog {
    private var storage = Data()
    private(set) var startOffset = 0

    var endOffset: Int { startOffset + storage.count }

    mutating func append(_ data: Data) {
        storage.append(data)
    }

    mutating func discard(before offset: Int) {
        let count = min(max(offset - startOffset, 0), storage.count)
        guard count > 0 else { return }
        storage = Data(storage.dropFirst(count))
        startOffset += count
    }

    func chunk(from offset: Int, maxLength: Int) -> Data {
        let lower = min(max(offset - startOffset, 0), storage.count)
        let upper = min(lower + maxLength, storage.count)
        return storage.subdata(in: lower..<upper)
    }
}
