import Foundation

struct Hotd0gGrantResult {
    let ok: Bool
    let resolvedPath: String
    let tokenClass: String
    let writable: Bool
    let error: String?
}

final class Hotd0gClient {
    static let shared = Hotd0gClient()
    private let queue = DispatchQueue(label: "app.hotd0g.client", qos: .userInitiated)

    private init() {}

    func setLogger(_ handler: @escaping (String) -> Void) {
        hd_set_logger { line in
            let text = line ?? ""
            DispatchQueue.main.async {
                handler(text)
            }
        }
    }

    func connect(completion: @escaping (Bool, String) -> Void) {
        queue.async {
            let r = Self.dict(hd_connect())
            let ok = r["ok"] as? Bool ?? false
            let control = r["control"] as? String ?? "?"
            DispatchQueue.main.async {
                completion(ok, control)
            }
        }
    }

    func grantPhotos(path: String, completion: @escaping (Hotd0gGrantResult) -> Void) {
        queue.async {
            let conn = Self.dict(hd_connect())
            guard (conn["ok"] as? Bool) == true else {
                let err = conn["error"] as? String ?? "connect failed"
                DispatchQueue.main.async {
                    completion(Hotd0gGrantResult(ok: false, resolvedPath: "", tokenClass: "none", writable: false, error: err))
                }
                return
            }

            let grant = Self.dict(hd_photos_grant(path))
            let ok = grant["ok"] as? Bool ?? false
            let resolved = (grant["standardizedResolvedPath"] as? String)
                ?? (grant["url"] as? String)
                ?? ""
            let tokenClass = grant["tokenClass"] as? String ?? "none"
            let writable = resolved.isEmpty ? false : (Self.dict(hd_status(resolved))["writable"] as? Bool ?? false)
            let err = ok ? nil : (grant["error"] as? String ?? "grant failed")

            DispatchQueue.main.async {
                completion(Hotd0gGrantResult(
                    ok: ok,
                    resolvedPath: resolved,
                    tokenClass: tokenClass,
                    writable: writable,
                    error: err
                ))
            }
        }
    }

    func grantFid(path: String, completion: @escaping (Hotd0gGrantResult) -> Void) {
        queue.async {
            let conn = Self.dict(hd_connect())
            guard (conn["ok"] as? Bool) == true else {
                let err = conn["error"] as? String ?? "connect failed"
                DispatchQueue.main.async {
                    completion(Hotd0gGrantResult(ok: false, resolvedPath: "", tokenClass: "none", writable: false, error: err))
                }
                return
            }

            let grant = Self.dict(hd_fid_grant(path))
            let ok = grant["ok"] as? Bool ?? false
            let resolved = grant["resolved"] as? String ?? ""
            let tokenClass = grant["tokenClass"] as? String ?? "none"
            let writable = grant["writable"] as? Bool ?? false
            let err = ok ? nil : (grant["detail"] as? String ?? grant["error"] as? String ?? "fid grant failed")

            DispatchQueue.main.async {
                completion(Hotd0gGrantResult(
                    ok: ok,
                    resolvedPath: resolved,
                    tokenClass: tokenClass,
                    writable: writable,
                    error: err
                ))
            }
        }
    }

    func listDirectory(at path: String, completion: @escaping ([[AnyHashable: Any]]) -> Void) {
        queue.async {
            let r = Self.dict(hd_list(path))
            let entries = r["entries"] as? [[AnyHashable: Any]] ?? []
            DispatchQueue.main.async {
                completion(entries)
            }
        }
    }

    func readBytes(at path: String, offset: UInt64 = 0, maxBytes: UInt64 = 64, completion: @escaping (Data?) -> Void) {
        queue.async {
            let r = Self.dict(hd_read(path, offset, maxBytes))
            let ok = r["ok"] as? Bool ?? false
            let data = ok ? (r["data"] as? Data) : nil
            DispatchQueue.main.async {
                completion(data)
            }
        }
    }

    private static func dict(_ value: Any?) -> [AnyHashable: Any] {
        value as? [AnyHashable: Any] ?? [:]
    }
}
