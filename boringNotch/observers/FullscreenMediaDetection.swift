//
//  FullscreenMediaDetection.swift
//  boringNotch
//
//  Created by Richard Kunkli on 06/09/2024.
//

import Foundation
import Combine
import Defaults
import MacroVisionKit

@MainActor
final class FullscreenMediaDetector: ObservableObject {
    static let shared = FullscreenMediaDetector()
    
    @Published var fullscreenStatus: [String: Bool] = [:]
    /// Screens whose current Space is full screen, before the hide-notch filter (read by the full-screen band).
    @Published private(set) var fullscreenScreens: Set<String> = []
    
    private var monitorTask: Task<Void, Never>?
    
    private init() {
        guard !ReviewRuntime.active else { return }
        startMonitoring()
    }
    
    deinit {
        monitorTask?.cancel()
    }
    
    private func startMonitoring() {
        monitorTask = Task { @MainActor in
            let stream = await FullScreenMonitor.shared.spaceChanges()
            for await spaces in stream {
                updateStatus(with: spaces)
            }
        }
    }
    
    private func updateStatus(with spaces: [MacroVisionKit.FullScreenMonitor.SpaceInfo]) {
        var newStatus: [String: Bool] = [:]
        
        for space in spaces {
            if let uuid = space.screenUUID {
                let shouldDetect: Bool
                if Defaults[.hideNotchOption] == .nowPlayingOnly {
                    // 2026-12-03 (the user: "Boring notch dictation animations … not working again"): with no music source
                    // known yet — every relaunch — the old code fell through to `true` and hid the notch over EVERY
                    // full-screen app, Archie's dictation view included. "Now playing only" now means exactly that.
                    if let musicSourceBundle = MusicManager.shared.bundleIdentifier {
                        shouldDetect = space.runningApps.contains(musicSourceBundle)
                    } else {
                        shouldDetect = false
                    }
                } else {
                    shouldDetect = true
                }
                newStatus[uuid] = shouldDetect
            }
        }
        
        self.fullscreenStatus = newStatus
        let screens = Set(spaces.compactMap(\.screenUUID))
        if screens != fullscreenScreens { fullscreenScreens = screens }
    }
}

