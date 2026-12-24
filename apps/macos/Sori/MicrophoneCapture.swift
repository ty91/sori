import AVFoundation
import SoriCore

struct Microphone: Identifiable, Hashable {
    let id: String
    let name: String

    static var available: [Microphone] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external],
            mediaType: .audio,
            position: .unspecified
        )
        .devices
        .map { Microphone(id: $0.uniqueID, name: $0.localizedName) }
    }
}

final class MicrophoneCapture: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    struct Unavailable: Error {}

    let audio: AsyncStream<Data>

    private let continuation: AsyncStream<Data>.Continuation
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "dev.taeyoung.sori.microphone", qos: .userInteractive)

    init(microphoneID: String?) throws {
        (audio, continuation) = AsyncStream.makeStream()
        super.init()
        let selected = microphoneID.flatMap(AVCaptureDevice.init(uniqueID:))
        guard let device = selected ?? AVCaptureDevice.default(for: .audio) else { throw Unavailable() }
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureAudioDataOutput()
        output.audioSettings = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: AudioFormat.sampleRate,
            AVNumberOfChannelsKey: AudioFormat.channelCount,
            AVLinearPCMBitDepthKey: AudioFormat.bytesPerSample * 8,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddInput(input), session.canAddOutput(output) else { throw Unavailable() }
        session.addInput(input)
        session.addOutput(output)
    }

    func start() {
        queue.async { [self] in session.startRunning() }
    }

    func stop() {
        queue.async { [self] in
            session.stopRunning()
            continuation.finish()
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let block = sampleBuffer.dataBuffer, let data = try? block.dataBytes(), !data.isEmpty else { return }
        continuation.yield(data)
    }
}
