public enum AudioFormat {
    public static let encoding = "pcm_s16le"
    public static let sampleRate = 16_000
    public static let channelCount = 1
    public static let bytesPerSample = 2
    public static let bytesPerMillisecond = sampleRate * channelCount * bytesPerSample / 1000
}
