import Flutter
import UIKit

private final class BandMoleIosBookmarkStore {
  private let defaultsKey = "bandmole.security_scoped_bookmarks"
  private var activeUrls: [String: URL] = [:]

  deinit {
    for url in activeUrls.values {
      url.stopAccessingSecurityScopedResource()
    }
    activeUrls.removeAll()
  }

  private func normalizedKey(_ path: String) -> String {
    return URL(fileURLWithPath: path).standardizedFileURL.path
  }

  private func loadMap() -> [String: Data] {
    return UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Data] ?? [:]
  }

  private func saveMap(_ map: [String: Data]) {
    UserDefaults.standard.set(map, forKey: defaultsKey)
  }

  func saveBookmark(forPath path: String) -> Bool {
    let url = URL(fileURLWithPath: path).standardizedFileURL
    let started = url.startAccessingSecurityScopedResource()
    defer {
      if started && activeUrls[url.path] == nil {
        url.stopAccessingSecurityScopedResource()
      }
    }
    do {
      let data = try url.bookmarkData(
        options: .minimalBookmark,
        includingResourceValuesForKeys: nil,
        relativeTo: nil
      )
      var map = loadMap()
      map[url.path] = data
      saveMap(map)
      return true
    } catch {
      return false
    }
  }

  func resolveBookmark(forPath path: String) -> String? {
    let key = normalizedKey(path)
    if let existing = activeUrls[key] {
      return existing.path
    }
    var map = loadMap()
    guard let data = map[key] else {
      return nil
    }
    var isStale = false
    guard let resolvedUrl = try? URL(
      resolvingBookmarkData: data,
      options: [],
      relativeTo: nil,
      bookmarkDataIsStale: &isStale
    ) else {
      return nil
    }
    let started = resolvedUrl.startAccessingSecurityScopedResource()
    let resolvedKey = resolvedUrl.standardizedFileURL.path
    if isStale,
       let refreshed = try? resolvedUrl.bookmarkData(
         options: .minimalBookmark,
         includingResourceValuesForKeys: nil,
         relativeTo: nil
       ) {
      map[key] = refreshed
      map[resolvedKey] = refreshed
      saveMap(map)
    }
    if started {
      activeUrls[key] = resolvedUrl
      activeUrls[resolvedKey] = resolvedUrl
    }
    return resolvedKey
  }

  func stopAccessing(path: String) {
    let key = normalizedKey(path)
    if let url = activeUrls.removeValue(forKey: key) {
      url.stopAccessingSecurityScopedResource()
    }
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let bookmarkStore = BandMoleIosBookmarkStore()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let bookmarkChannel = FlutterMethodChannel(
      name: "bandmole/apple_bookmarks",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    bookmarkChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      let args = call.arguments as? [String: Any]
      let path = args?["path"] as? String ?? ""
      switch call.method {
      case "saveBookmark":
        result(self.bookmarkStore.saveBookmark(forPath: path))
      case "resolveBookmark":
        result(self.bookmarkStore.resolveBookmark(forPath: path))
      case "stopAccessing":
        self.bookmarkStore.stopAccessing(path: path)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
