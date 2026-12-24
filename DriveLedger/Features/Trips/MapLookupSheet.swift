@preconcurrency import CoreLocation
// MapKit's async search response lacks Sendable annotations in some SDKs.
// Search results are consumed only on the main actor by this sheet.
@preconcurrency import MapKit
import Observation
import SwiftUI

@MainActor
@Observable
private final class RouteLocationController: NSObject, @preconcurrency CLLocationManagerDelegate {
  @ObservationIgnored private let manager = CLLocationManager()
  @ObservationIgnored private var pending: CheckedContinuation<CLLocation, any Error>?
  @ObservationIgnored private var timeout: Task<Void, Never>?

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
  }

  func location() async throws -> CLLocation {
    cancel()
    return try await withCheckedThrowingContinuation { continuation in
      pending = continuation
      switch manager.authorizationStatus {
      case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
      case .notDetermined: manager.requestWhenInUseAuthorization()
      default: finish(.failure(LocationError.denied))
      }
      guard pending != nil else { return }
      timeout = Task { [weak self] in
        try? await Task.sleep(for: .seconds(20))
        guard !Task.isCancelled else { return }
        self?.finish(.failure(LocationError.unavailable))
      }
    }
  }

  func cancel() { finish(.failure(CancellationError())) }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard pending != nil else { return }
    switch manager.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
    case .denied, .restricted: finish(.failure(LocationError.denied))
    default: break
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    if let location = locations.last, location.horizontalAccuracy >= 0 {
      finish(.success(location))
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
    finish(.failure(error))
  }

  private func finish(_ result: Result<CLLocation, any Error>) {
    let continuation = pending
    pending = nil
    timeout?.cancel()
    timeout = nil
    manager.stopUpdatingLocation()
    continuation?.resume(with: result)
  }

  private enum LocationError: Error { case denied, unavailable }
}
private struct RoutePlace: Identifiable {
  let id = UUID()
  let item: MKMapItem
  var title: String { item.name ?? "Địa điểm" }
  let address: String
  init(item: MKMapItem, address: String? = nil) {
    self.item = item
    self.address = address ?? item.placemark.title ?? item.name ?? "Địa điểm"
  }
}
struct MapLookupSheet: View {
  let apply: (String) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var query: String
  @State private var places: [RoutePlace] = []
  @State private var camera: MapCameraPosition = .region(
    .init(
      center: .init(latitude: 16.0, longitude: 108.2),
      span: .init(latitudeDelta: 15, longitudeDelta: 15)))
  @State private var location = RouteLocationController()
  @State private var searching = false
  @State private var message: String?
  @State private var searchTask: Task<Void, Never>?

  init(query: String, apply: @escaping (String) -> Void) {
    _query = State(initialValue: query)
    self.apply = apply
  }

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        HStack {
          TextField("Tên địa điểm hoặc địa chỉ", text: $query).textFieldStyle(.roundedBorder)
            .submitLabel(.search).onSubmit { beginSearch() }.autocorrectionDisabled()
          Button("Tìm", systemImage: "magnifyingglass") { beginSearch() }
            .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || searching)
        }.padding()
        Map(position: $camera) {
          ForEach(places) { place in
            Marker(place.title, coordinate: place.item.placemark.coordinate)
          }
        }.frame(minHeight: 170, maxHeight: 250).accessibilityLabel("Bản đồ kết quả địa điểm")
        if searching { ProgressView("Đang tìm địa điểm").padding() }
        List {
          Button("Dùng vị trí hiện tại", systemImage: "location") {
            searchTask?.cancel()
            searchTask = Task { await currentLocation() }
          }.disabled(searching)
          if places.isEmpty {
            Text("Tìm địa điểm rồi chọn địa chỉ để điền vào chuyến xe.").foregroundStyle(
              LedgerStyle.secondaryText)
          }
          ForEach(places) { place in
            Button {
              apply(place.address)
              dismiss()
            } label: {
              VStack(alignment: .leading, spacing: 4) {
                Text(place.title).font(.headline)
                Text(place.address).font(.subheadline).foregroundStyle(LedgerStyle.secondaryText)
              }
            }
          }
          Text(
            "Tìm kiếm dùng Apple Maps và cần mạng. Quyền vị trí chỉ được hỏi khi bạn chọn vị trí hiện tại."
          )
          .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
        }
      }
      .navigationTitle("Chọn địa điểm")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } } }
      .onDisappear {
        searchTask?.cancel()
        location.cancel()
      }
      .ledgerError($message)
    }.ledgerPrivacyProtection()
  }

  private func beginSearch() {
    searchTask?.cancel()
    searchTask = Task {
      searching = true
      defer { searching = false }
      do {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        request.resultTypes = [.address, .pointOfInterest]
        let response = try await MKLocalSearch(request: request).start()
        try Task.checkCancellation()
        places = response.mapItems.map { RoutePlace(item: $0) }
        camera = .region(response.boundingRegion)
        if places.isEmpty {
          message = "Không tìm thấy địa điểm. Thử tên đường, quận hoặc thành phố khác."
        }
      } catch is CancellationError {} catch {
        message = "Chưa thể tìm địa điểm. Kiểm tra mạng hoặc nhập địa chỉ bằng bàn phím."
      }
    }
  }

  private func currentLocation() async {
    searching = true
    defer { searching = false }
    do {
      let coordinate = try await location.location()
      try Task.checkCancellation()
      let addresses = try await CLGeocoder().reverseGeocodeLocation(coordinate)
      try Task.checkCancellation()
      let name = addresses.first.map {
        [$0.name, $0.locality, $0.administrativeArea].compactMap { $0 }.joined(separator: ", ")
      }
      let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate.coordinate))
      item.name = name?.isEmpty == false ? name : "Vị trí hiện tại"
      places = [RoutePlace(item: item, address: name)]
      camera = .region(
        .init(center: coordinate.coordinate, latitudinalMeters: 1_500, longitudinalMeters: 1_500))
    } catch is CancellationError {} catch {
      message = "Chưa thể lấy vị trí. Kiểm tra quyền vị trí trong Cài đặt hoặc tìm bằng địa chỉ."
    }
  }
}
