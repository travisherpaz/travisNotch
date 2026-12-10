//
//  BoringNotchXPCHelper.swift
//  BoringNotchXPCHelper
//
//  Created by Alexander on 2025-11-16.
//

import Foundation
import ApplicationServices
import IOKit
import CoreGraphics

class BoringNotchXPCHelper: NSObject, BoringNotchXPCHelperProtocol {
    
    @objc func isAccessibilityAuthorized(with reply: @escaping (Bool) -> Void) {
        reply(AXIsProcessTrusted())
    }

    @objc func requestAccessibilityAuthorization() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    @objc func ensureAccessibilityAuthorization(_ promptIfNeeded: Bool, with reply: @escaping (Bool) -> Void) {
        if AXIsProcessTrusted() {
            reply(true)
            return
        }

        if promptIfNeeded {
            requestAccessibilityAuthorization()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            reply(AXIsProcessTrusted())
        }
    }
    
    private class KeyboardBrightnessClient {
        private static let keyboardID: UInt64 = 1
        private var clientInstance: NSObject?
        private let getSelector = NSSelectorFromString("brightnessForKeyboard:")
        private let setSelector = NSSelectorFromString("setBrightness:forKeyboard:")

        init() {
            var loaded = false
            let bundlePaths = [
                "/System/Library/PrivateFrameworks/CoreBrightness.framework",
                "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"
            ]
            for path in bundlePaths where !loaded {
                if let bundle = Bundle(path: path) {
                    loaded = bundle.load()
                }
            }
            if loaded, let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type {
                clientInstance = cls.init()
            }
        }

        var isAvailable: Bool { clientInstance != nil }

        func currentBrightness() -> Float? {
            guard let clientInstance,
                  let fn: BrightnessGetter = methodIMP(on: clientInstance, selector: getSelector, as: BrightnessGetter.self)
            else { return nil }
            return fn(clientInstance, getSelector, Self.keyboardID)
        }

        func setBrightness(_ value: Float) -> Bool {
            guard let clientInstance,
                  let fn: BrightnessSetter = methodIMP(on: clientInstance, selector: setSelector, as: BrightnessSetter.self)
            else { return false }
            return fn(clientInstance, setSelector, value, Self.keyboardID).boolValue
        }

        private typealias BrightnessGetter = @convention(c) (NSObject, Selector, UInt64) -> Float
        private typealias BrightnessSetter = @convention(c) (NSObject, Selector, Float, UInt64) -> ObjCBool

        private func methodIMP<T>(on object: NSObject, selector: Selector, as type: T.Type) -> T? {
            guard let cls = object_getClass(object),
                  let method = class_getInstanceMethod(cls, selector)
            else { return nil }
            let imp = method_getImplementation(method)
            return unsafeBitCast(imp, to: type)
        }
    }

    private static let keyboardClient = KeyboardBrightnessClient()

    @objc func isKeyboardBrightnessAvailable(with reply: @escaping (Bool) -> Void) {
        reply(Self.keyboardClient.isAvailable)
    }

    @objc func currentKeyboardBrightness(with reply: @escaping (NSNumber?) -> Void) {
        reply(Self.keyboardClient.currentBrightness().map { NSNumber(value: $0) })
    }

    @objc func setKeyboardBrightness(_ value: Float, with reply: @escaping (Bool) -> Void) {
        reply(Self.keyboardClient.setBrightness(value))
    }
    // MARK: - Screen Brightness (moved from client app into helper)

    /// Like the system brightness keys: the built-in panel when there is one, else the main display.
    /// (With an external monitor as main display, the main display usually can't be dimmed.)
    private static var brightnessDisplay: CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetActiveDisplayList(UInt32(ids.count), &ids, &count)
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    @objc func isScreenBrightnessAvailable(with reply: @escaping (Bool) -> Void) {
        var b: Float = 0
        reply(displayServicesGetBrightness(displayID: Self.brightnessDisplay, out: &b) || ioServiceFor(displayID: Self.brightnessDisplay) != nil)
    }

    @objc func currentScreenBrightness(with reply: @escaping (NSNumber?) -> Void) {
        var b: Float = 0
        if displayServicesGetBrightness(displayID: Self.brightnessDisplay, out: &b) {
            reply(NSNumber(value: b))
            return
        }
        if let io = ioServiceFor(displayID: Self.brightnessDisplay) {
            var level: Float = 0
            if IODisplayGetFloatParameter(io, 0, kIODisplayBrightnessKey as CFString, &level) == kIOReturnSuccess {
                IOObjectRelease(io)
                reply(NSNumber(value: level))
                return
            }
            IOObjectRelease(io)
        }
        reply(nil)
    }

    @objc func setScreenBrightness(_ value: Float, with reply: @escaping (Bool) -> Void) {
        let clamped = max(0, min(1, value))
        if displayServicesSetBrightness(displayID: Self.brightnessDisplay, value: clamped) {
            reply(true)
            return
        }
        if let io = ioServiceFor(displayID: Self.brightnessDisplay) {
            let ok = IODisplaySetFloatParameter(io, 0, kIODisplayBrightnessKey as CFString, clamped) == kIOReturnSuccess
            IOObjectRelease(io)
            reply(ok)
            return
        }
        reply(false)
    }

    // MARK: - Private helpers for DisplayServices / IOKit access
    private func displayServicesGetBrightness(displayID: CGDirectDisplayID, out: inout Float) -> Bool {
        guard let sym = dlsym(DisplayServicesHandle.handle, "DisplayServicesGetBrightness") else { return false }
        typealias Fn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
        let fn = unsafeBitCast(sym, to: Fn.self)
        var tmp: Float = 0
        let r = fn(displayID, &tmp)
        if r == 0 { out = tmp; return true }
        return false
    }

    private func displayServicesSetBrightness(displayID: CGDirectDisplayID, value: Float) -> Bool {
        guard let sym = dlsym(DisplayServicesHandle.handle, "DisplayServicesSetBrightness") else { return false }
        typealias Fn = @convention(c) (CGDirectDisplayID, Float) -> Int32
        let fn = unsafeBitCast(sym, to: Fn.self)
        return fn(displayID, value) == 0
    }

    private func ioServiceFor(displayID: CGDirectDisplayID) -> io_service_t? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == kIOReturnSuccess else { return nil }
        defer { IOObjectRelease(iterator) }

        while case let service = IOIteratorNext(iterator), service != 0 {
            let info = IODisplayCreateInfoDictionary(service, 0).takeRetainedValue() as NSDictionary
            if let vendorID = info[kDisplayVendorID] as? UInt32,
               let productID = info[kDisplayProductID] as? UInt32,
               vendorID == CGDisplayVendorNumber(displayID),
               productID == CGDisplayModelNumber(displayID) {
                return service
            }
            IOObjectRelease(service)
        }
        return nil
    }

    // MARK: - Helper handle for private framework
    private enum DisplayServicesHandle {
        static let handle: UnsafeMutableRawPointer? = {
            let paths = [
                "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
                "/System/Library/PrivateFrameworks/DisplayServices.framework/Versions/Current/DisplayServices"
            ]
            for p in paths {
                if let h = dlopen(p, RTLD_LAZY) { return h }
            }
            return nil
        }()
    }

    // MARK: - System tab (temperature / fans) and Awake tab

    @objc func systemStats(with reply: @escaping (NSNumber?, NSNumber?, NSNumber?, [NSNumber]) -> Void) {
        guard let smc = SMC() else { reply(nil, nil, nil, []); return }
        // CPU: the per-core sensors Macs Fan Control averages as "CPU Core Average" on M4 Pro (Te* = efficiency, Tp* = performance),
        // matched by sampling both side by side: within ~0.5°C idle and ~0.3°C under load. A power-gated core reads exactly
        // 40.0 (a placeholder, not a temperature), so those are skipped. Other chips may use other keys: no reading → "--".
        // ponytail: 5 of the 8 performance cores only; add their keys if load readings drift from MFC.
        let cores = ["Te05", "Te0S", "Tp01", "Tp0H", "Tp0P", "Tp0X", "Tp1j"]
            .compactMap { smc.temperature($0) }
            .filter { abs($0 - 40) > 0.001 }
        let cpu: NSNumber? = cores.isEmpty ? nil : NSNumber(value: cores.reduce(0, +) / Double(cores.count))
        // TH0x: internal SSD (matched NVMe SMART on M4 Pro). TB0T: battery.
        reply(cpu,
              smc.temperature("TH0x").map { NSNumber(value: $0) },
              smc.temperature("TB0T").map { NSNumber(value: $0) },
              smc.fanSpeeds().map { NSNumber(value: $0) })
    }

    /// Replies nil on success, otherwise an error message.
    @objc func setFanPreset(_ preset: String, with reply: @escaping (String?) -> Void) {
        guard FanControl.presets.contains(preset) else { reply("Unknown fan preset"); return }
        DispatchQueue.global(qos: .userInitiated).async {
            if let error = Self.installRootToolIfNeeded() { reply(error); return }
            let (status, output) = Self.run(RootTool.path, ["fan", preset])
            reply(status == 0 ? nil : "Fan control failed (code \(status)) \(output)")
        }
    }

    /// Lid-closed awake: `pmset disablesleep` (root). Replies nil on success, otherwise an error message.
    @objc func setSleepDisabled(_ disabled: Bool, with reply: @escaping (String?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            if let error = Self.installRootToolIfNeeded() { reply(error); return }
            let (status, output) = Self.run(RootTool.path, ["sleep", disabled ? "disable" : "enable"])
            reply(status == 0 ? nil : "Sleep setting failed (code \(status)) \(output)")
        }
    }

    /// The same numbers as Claude Code's `/usage`, fetched with Claude Code's own login.
    /// The token is read through `/usr/bin/security`, which the keychain item already trusts (no prompt),
    /// is only sent to api.anthropic.com, and is never stored or refreshed here (refreshing would rotate
    /// Claude Code's token out from under it).
    // ponytail: unofficial endpoint Claude Code uses; if Anthropic changes it the card shows the error.
    @objc func claudeUsage(with reply: @escaping (Data?, String?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let (status, output) = Self.run("/usr/bin/security", ["find-generic-password", "-s", "Claude Code-credentials", "-w"])
            guard status == 0,
                  let credentials = try? JSONSerialization.jsonObject(with: Data(output.utf8)) as? [String: Any],
                  let oauth = credentials["claudeAiOauth"] as? [String: Any],
                  let token = oauth["accessToken"] as? String
            else { reply(nil, "Sign in to Claude Code first"); return }
            if let expiresAt = oauth["expiresAt"] as? Double, expiresAt / 1000 < Date().timeIntervalSince1970 {
                reply(nil, "Login expired: run Claude Code once"); return
            }
            var request = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!, timeoutInterval: 15)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
            URLSession.shared.dataTask(with: request) { data, response, error in
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if let data, code == 200 { reply(data, nil) }
                // The app matches on the "Too many requests" prefix (ClaudeUsageMonitor.refresh).
                else if code == 429 { reply(nil, "Too many requests. Wait a few minutes; it retries on its own.") }
                else { reply(nil, error?.localizedDescription ?? "Usage request failed (HTTP \(code))") }
            }.resume()
        }
    }

    @objc func listeningPorts(with reply: @escaping (String?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            // lsof exits 1 when nothing listens; an empty report is still a valid answer.
            let (status, output) = Self.run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-F", "pcn"])
            reply(status == -1 ? nil : output)
        }
    }

    @objc func bluetoothDevices(with reply: @escaping (Data?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let (status, output) = Self.run("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"])
            reply(status == 0 ? Data(output.utf8) : nil)
        }
    }

    /// Runs as the user, so it can only stop the user's own processes. pid <= 1 would hit launchd or a process group.
    @objc func terminateProcess(_ pid: Int32, with reply: @escaping (String?) -> Void) {
        reply(pid > 1 && kill(pid, SIGTERM) == 0 ? nil : "Couldn't stop process \(pid)")
    }

    /// Fans and lid-closed sleep need root: install a setuid-root copy of this helper outside the app
    /// bundle (rebuilds would replace an in-bundle copy). Asks for the admin password on first use and
    /// again whenever the helper binary changes.
    private static func installRootToolIfNeeded() -> String? {
        guard let source = Bundle.main.executablePath else { return "Helper executable not found" }
        let target = RootTool.path
        let fm = FileManager.default
        if let attributes = try? fm.attributesOfItem(atPath: target),
           (attributes[.ownerAccountID] as? NSNumber)?.intValue == 0,
           ((attributes[.posixPermissions] as? NSNumber)?.intValue ?? 0) & 0o4000 != 0,
           fm.contentsEqual(atPath: source, andPath: target) {
            return nil
        }
        let escaped = source.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"/bin/mkdir -p /usr/local/libexec && /bin/rm -f \(RootTool.legacyPath) && /usr/bin/install -o root -g wheel -m 4755 \" & quoted form of \"\(escaped)\" & \" \(target)\" with prompt \"Boring Notch needs to install a helper to control fan speed and sleep.\" with administrator privileges"
        let (status, output) = run("/usr/bin/osascript", ["-e", script])
        return status == 0 ? nil : (output.isEmpty ? "Helper install failed" : output)
    }

    private static func run(_ path: String, _ arguments: [String]) -> (Int32, String) {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return (-1, error.localizedDescription) }
        // Drain the pipe before waiting: a child writing more than the 64 KB pipe buffer would block forever.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let output = String(data: data, encoding: .utf8) ?? ""
        return (process.terminationStatus, output.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
