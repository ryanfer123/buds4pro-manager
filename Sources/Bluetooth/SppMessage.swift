import Foundation

struct SppMessage: Sendable {
    let messageId: MessageId
    let payload: Data
    let isResponse: Bool
    /// Marks a frame as one piece of a larger stream. Only the firmware
    /// transfer uses it: the buds expect every FOTA data chunk flagged this way.
    let isFragment: Bool

    init(
        messageId: MessageId,
        payload: Data = Data(),
        isResponse: Bool = false,
        isFragment: Bool = false
    ) {
        self.messageId = messageId
        self.payload = payload
        self.isResponse = isResponse
        self.isFragment = isFragment
    }

    func encode(legacy: Bool) -> Data {
        if legacy {
            return encodeLegacy()
        }
        return encodeStandard()
    }

    private func encodeLegacy() -> Data {
        var data = Data()
        let payloadSize = 1 + payload.count + 2 // msgId + payload + CRC
        data.append(0xFE)
        data.append(isResponse ? 1 : 0)
        data.append(UInt8(payloadSize))
        data.append(messageId.rawValue)
        data.append(payload)

        var crcData = Data([messageId.rawValue])
        crcData.append(payload)
        let crc = CRC16.ccitt(crcData)
        data.append(UInt8(crc & 0xFF))
        data.append(UInt8(crc >> 8))

        data.append(0xEE)
        return data
    }

    private func encodeStandard() -> Data {
        var data = Data()
        let payloadSize = 1 + payload.count + 2 // msgId + payload + CRC

        var header: UInt16 = UInt16(payloadSize) & 0x3FF
        if isFragment {
            header |= 0x2000
        }
        if isResponse {
            header |= 0x1000
        }

        data.append(messageId == .smep ? 0xFC : 0xFD)
        data.append(UInt8(header & 0xFF))
        data.append(UInt8(header >> 8))
        data.append(messageId.rawValue)
        data.append(payload)

        var crcData = Data([messageId.rawValue])
        crcData.append(payload)
        let crc = CRC16.ccitt(crcData)
        data.append(UInt8(crc & 0xFF))
        data.append(UInt8(crc >> 8))

        data.append(messageId == .smep ? 0xCC : 0xDD)
        return data
    }

    static func decode(_ data: Data) -> SppMessage? {
        guard data.count >= 7 else { return nil }
        let frame = [UInt8](data)
        guard let end = [0xFD:0xDD, 0xFC:0xCC, 0xFE:0xEE][Int(frame[0])],
              end == Int(frame.last!) else { return nil }
        let legacy = frame[0] == 0xFE
        let header = Int(frame[1]) | Int(frame[2]) << 8
        let size = legacy ? Int(frame[2]) : header & 0x3ff
        guard size >= 3, frame.count == size + 4,
              let id = MessageId(rawValue: frame[3]) else { return nil }
        let cut = frame.count - 3
        let checksum = UInt16(frame[cut]) | UInt16(frame[cut + 1]) << 8
        guard CRC16.ccitt(Data(frame[3..<cut])) == checksum else { return nil }
        return SppMessage(messageId: id, payload: Data(frame[4..<cut]),
                          isResponse: legacy ? frame[1] == 1 : header & 0x1000 != 0,
                          isFragment: !legacy && header & 0x2000 != 0)
    }
}

/// A callback can end inside a frame, or contain multiple frames. Keep only
/// the incomplete tail. The ten-bit length bounds that tail to 1026 bytes.
struct SppStream {
    private var pending = Data()
    var bufferedCount: Int { pending.count }

    mutating func receive(_ bytes: Data) -> [SppMessage] {
        pending.append(bytes)
        var result = [SppMessage]()
        var index = pending.startIndex
        while index < pending.endIndex {
            let marker = pending[index]
            guard marker == 0xFD || marker == 0xFC || marker == 0xFE else {
                index += 1
                continue
            }
            guard pending.endIndex - index >= 3 else { break }
            let low = Int(pending[index + 1])
            let high = Int(pending[index + 2])
            let length = marker == 0xFE ? high : low | ((high & 3) << 8)
            // Even a frame with no payload needs a message ID and a checksum.
            guard length >= 3 else { index += 1; continue }
            let end = index + length + 4
            guard end <= pending.endIndex else { break }
            if let message = SppMessage.decode(pending[index..<end]) {
                result.append(message)
            }
            index = end
        }
        pending = Data(pending[index...])
        return result
    }
}
