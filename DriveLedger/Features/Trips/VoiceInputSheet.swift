@preconcurrency import AVFoundation
import Observation
@preconcurrency import Speech
import SwiftUI

/// Apple's audio recognition request supports appending buffers from the audio callback thread.
private final class RecognitionBufferSink: @unchecked Sendable {
  let request: SFSpeechAudioBufferRecognitionRequest
  init(_ request: SFSpeechAudioBufferRecognitionRequest) { self.request = request }
  func append(_ buffer: AVAudioPCMBuffer) { request.append(buffer) }
}
@MainActor
@Observable
private final class VoiceInputController {
  var transcript = ""
  var recording = false
  var preparing = false
  var message: String?
  @ObservationIgnored private let engine = AVAudioEngine()
  @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
  @ObservationIgnored private var task: SFSpeechRecognitionTask?
  @ObservationIgnored private var timer: Task<Void, Never>?
  @ObservationIgnored private var installedTap = false
  @ObservationIgnored private var generation = UUID()

  func start() async {
    guard !recording, !preparing else { return }
    preparing = true
    let attempt = generation
    defer { preparing = false }
    let speech = await withCheckedContinuation { continuation in
      SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
    }
    let microphone =
      speech == .authorized ? await AVAudioApplication.requestRecordPermission() : false
    guard generation == attempt, !Task.isCancelled else { return }
    guard speech == .authorized, microphone else {
      message =
        "Chưa có quyền micro hoặc nhận dạng giọng nói. Bạn có thể cấp quyền trong Cài đặt hoặc nhập bằng bàn phím."
      return
    }
    guard !Task.isCancelled,
      let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi_VN")),
      recognizer.isAvailable
    else {
      message = "Nhận dạng tiếng Việt hiện chưa khả dụng. Vui lòng nhập bằng bàn phím."
      return
    }
    stop()
    let recognitionID = generation
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
      try session.setActive(true)
      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      // Prefer on-device recognition where Vietnamese is supported; otherwise use Apple's authorized service.
      request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
      self.request = request
      let sink = RecognitionBufferSink(request)
      let input = engine.inputNode
      let format = input.outputFormat(forBus: 0)
      guard format.sampleRate > 0, format.channelCount > 0 else { throw VoiceError.unavailable }
      input.installTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
        sink.append(buffer)
      }
      installedTap = true
      task = recognizer.recognitionTask(with: request) { [weak self] result, error in
        let text = result?.bestTranscription.formattedString
        let finished = result?.isFinal == true || error != nil
        let interrupted = error != nil
        Task { @MainActor in
          guard let self, self.generation == recognitionID else { return }
          if let text { self.transcript = text }
          if interrupted {
            self.message = "Nhận dạng bị gián đoạn. Bạn có thể sửa nội dung đã nhận hoặc thử lại."
          }
          if finished { self.stop() }
        }
      }
      engine.prepare()
      try engine.start()
      recording = true
      timer = Task { [weak self] in
        try? await Task.sleep(for: .seconds(55))
        guard !Task.isCancelled else { return }
        self?.stop()
      }
    } catch {
      stop()
      message =
        "Không thể bắt đầu ghi âm. Kiểm tra micro và thử lại; nội dung đã nhận vẫn được giữ."
    }
  }

  func stop() {
    generation = UUID()
    timer?.cancel()
    timer = nil
    engine.stop()
    if installedTap {
      engine.inputNode.removeTap(onBus: 0)
      installedTap = false
    }
    request?.endAudio()
    request = nil
    task?.cancel()
    task = nil
    recording = false
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private enum VoiceError: Error { case unavailable }
}
struct VoiceInputSheet: View {
  let apply: (String) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var voice = VoiceInputController()
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    NavigationStack {
      Form {
        Section("Tiếng Việt") {
          Text(
            "Nhấn Bắt đầu rồi đọc địa điểm. Nhận dạng có thể dùng dịch vụ của Apple khi thiết bị không hỗ trợ xử lý tại chỗ. Kiểm tra nội dung trước khi áp dụng."
          )
          .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
          TextEditor(text: $voice.transcript).frame(minHeight: 140)
            .accessibilityLabel("Nội dung nhận dạng, có thể sửa")
          Button(
            voice.recording ? "Dừng ghi âm" : "Bắt đầu ghi âm",
            systemImage: voice.recording ? "stop.circle" : "mic"
          ) {
            if voice.recording { voice.stop() } else { Task { await voice.start() } }
          }.disabled(voice.preparing)
          if voice.recording {
            Text("Đang nghe… tối đa 55 giây").foregroundStyle(LedgerStyle.secondaryText)
          }
        }
      }
      .navigationTitle("Nhập bằng giọng nói")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Hủy") {
            voice.stop()
            dismiss()
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Áp dụng") {
            voice.stop()
            apply(voice.transcript.trimmingCharacters(in: .whitespacesAndNewlines))
            dismiss()
          }
          .disabled(
            voice.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              || voice.preparing)
        }
      }
      .onDisappear { voice.stop() }
      .onChange(of: scenePhase) { _, phase in if phase == .background { voice.stop() } }
      .ledgerError($voice.message)
    }.ledgerPrivacyProtection()
  }
}
