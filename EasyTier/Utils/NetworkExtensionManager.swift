import Foundation
import Combine
import NetworkExtension
import WidgetKit
import os
#if os(iOS)
import UIKit
#else
import SystemConfiguration
#endif

import EasyTierShared
import TOMLKit

protocol NetworkExtensionManagerProtocol: ObservableObject {
    var status: NEVPNStatus { get }
    var connectedDate: Date? { get }
    var isLoading: Bool { get }
    var isAlwaysOnEnabled: Bool { get set }
    var coreVersion: EasyTierCoreVersion { get }
    
    func load() async throws
    @MainActor
    func connect() async throws
    func disconnect() async
    func fetchRunningInfo(_ callback: @escaping ((NetworkStatus) -> Void))
    func fetchLastNetworkSettings(_ callback: @escaping ((TunnelNetworkSettingsSnapshot?) -> Void))
    func fetchWebManagementStatus(_ callback: @escaping (TunnelInstanceStatus?) -> Void)
    func updateName(name: String, server: String) async
    func clearCoreLog() async throws
    func exportExtensionLogs() async throws -> URL
    @MainActor
    func setAlwaysOnEnabled(_ enabled: Bool) async throws
    @MainActor
    func setCoreVersion(_ version: EasyTierCoreVersion) async throws
}

class NetworkExtensionManager: NetworkExtensionManagerProtocol {
    private static let logger = Logger(subsystem: APP_BUNDLE_ID, category: "NEManager")

    private struct ProviderMessageResponse: Codable {
        let ok: Bool
        let path: String?
        let error: String?
    }

    enum NEManagerError: LocalizedError {
    case providerUnavailable
    case invalidResponse
    case clearFailed(String)
    case exportFailed(String)
    case coreSwitchWhileActive
    case stage(String)

    var errorDescription: String? {
        switch self {
        case .providerUnavailable:
            return "provider unavailable"
        case .invalidResponse:
            return "invalid response"
        case .clearFailed(let message):
            return message
        case .exportFailed(let message):
            return message
        case .coreSwitchWhileActive:
            return "disconnect before switching core version"
        case .stage(let message):
            return message
        }
    }
}

class MockNEManager: NetworkExtensionManagerProtocol {
    @Published var status: NEVPNStatus = .disconnected
    @Published var connectedDate: Date? = nil
    @Published var isLoading: Bool = true
    @Published var isAlwaysOnEnabled: Bool = false
    @Published var coreVersion: EasyTierCoreVersion = .stable

    // Simulate a successful load
    func load() async throws {
        try await Task.sleep(nanoseconds: 500_000_000)
        isLoading = false
        status = .disconnected
    }

    // Simulate connecting
    static func statusDescription(_ status: NEVPNStatus) -> String {
        switch status {
        case .invalid: return "invalid"
        case .disconnected: return "disconnected"
        case .connecting: return "connecting"
        case .connected: return "connected"
        case .reasserting: return "reasserting"
        case .disconnecting: return "disconnecting"
        @unknown default: return "unknown(\(status.rawValue))"
        }
    }

    static func errorDescription(_ error: Error) -> String {
        let nsError = error as NSError
        return "\(nsError.domain)#\(nsError.code) \(nsError.localizedDescription)"
    }

    func connect() async throws {
        var trace: [String] = []
        trace.append("status=\(Self.statusDescription(status))")
        guard ![.connecting, .connected, .disconnecting, .reasserting].contains(status) else {
            throw NEManagerError.stage("already \(Self.statusDescription(status))")
        }
        guard !isLoading else {
            throw NEManagerError.stage("tunnel manager still loading")
        }
        if status == .invalid {
            do {
                let installed = try await NetworkExtensionManager.install(for: coreVersion)
                trace.append("installed id=\(installed.localizedDescription ?? "?")")
            } catch {
                throw NEManagerError.stage("install failed: \(Self.errorDescription(error)); \(trace.joined(separator: " > "))")
            }
            do {
                try await load()
                trace.append("loaded manager=\(manager != nil)")
            } catch {
                throw NEManagerError.stage("load failed: \(Self.errorDescription(error)); \(trace.joined(separator: " > "))")
            }
        }
        guard let manager else {
            throw NEManagerError.stage("no tunnel manager after load; \(trace.joined(separator: " > "))")
        }
        do {
            try await connectWithManager(manager, logger: Self.logger)
            trace.append("startVPNTunnel returned")
        } catch {
            throw NEManagerError.stage("start failed: \(Self.errorDescription(error)); \(trace.joined(separator: " > "))")
        }
        Self.logger.info("connect() started")
        syncWidgetState()

        // Give the provider a moment to spin up so a provider that exits
        // immediately is reported instead of silently flashing the UI.
        var lastStatus = manager.connection.status
        for _ in 0..<25 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            lastStatus = manager.connection.status
            if lastStatus == .connected || lastStatus == .disconnected || lastStatus == .invalid {
                break
            }
        }
        trace.append("final=\(Self.statusDescription(lastStatus))")
        if lastStatus == .disconnected || lastStatus == .invalid {
            let lastError = UserDefaults(suiteName: APP_GROUP_ID)?.string(forKey: "TunnelLastError")
            throw NEManagerError.stage("provider exited immediately; \(trace.joined(separator: " > ")); lastError=\(lastError ?? "none")")
        }
    }

    func disconnect() async {
        status = .disconnecting
        try? await Task.sleep(nanoseconds: 500_000_000)
        status = .disconnected
        connectedDate = nil
    }

    func updateName(name: String, server: String) async { }

    func clearCoreLog() async throws { }

    func fetchRunningInfo(_ callback: @escaping ((NetworkStatus) -> Void)) {
        callback(MockNEManager.dummyRunningInfo)
    }

    func fetchLastNetworkSettings(_ callback: @escaping ((TunnelNetworkSettingsSnapshot?) -> Void)) {
        callback(nil)
    }

    func fetchWebManagementStatus(_ callback: @escaping (TunnelInstanceStatus?) -> Void) {
        callback(nil)
    }

    func exportExtensionLogs() async throws -> URL {
        throw NetworkExtensionManager.NEManagerError.providerUnavailable
    }

    @MainActor
    func setAlwaysOnEnabled(_ enabled: Bool) async throws {
        isAlwaysOnEnabled = enabled
    }

    @MainActor
    func setCoreVersion(_ version: EasyTierCoreVersion) async throws {
        coreVersion = version
    }
    
    static var dummyRunningInfo: NetworkStatus {
        let id = UUID().uuidString

        let myNodeInfo = NetworkStatus.MyNodeInfo(
            virtualIPv4: NetworkStatus.IPv4CIDR(address: NetworkStatus.IPv4Addr("10.144.144.10")!, networkLength: 24),
            hostname: "My iPhone",
            version: "0.10.1",
            ips: .init(
                publicIPv4: NetworkStatus.IPv4Addr("8.8.8.8"),
                interfaceIPv4s: [NetworkStatus.IPv4Addr("192.168.1.100")!],
                publicIPv6: nil as NetworkStatus.IPv6Addr?,
                interfaceIPv6s: []
            ),
            stunInfo: NetworkStatus.STUNInfo(udpNATType: .symmetricEasyInc, tcpNATType: .fullCone, lastUpdateTime: Date().timeIntervalSince1970 - 10),
            listeners: [NetworkStatus.Url(url: "tcp://0.0.0.0:11010"), NetworkStatus.Url(url: "udp://0.0.0.0:11010")],
            vpnPortalCfg: "[Interface]\nPrivateKey = [REDACTED]\nAddress = 10.144.144.1/24\nListenPort = 22022\n\n[Peer]\nPublicKey = [REDACTED]\nAllowedIPs = 10.144.144.2/32",
            peerID: 114514,
        )
        
        let peerRoute1 = NetworkStatus.Route(peerId: 123, ipv4Addr: .init(address: .init("10.144.144.10")!, networkLength: 24), nextHopPeerId: 123, cost: 1, pathLatency: 8, proxyCIDRs: [], hostname: "peer-1-ubuntu", stunInfo: NetworkStatus.STUNInfo(udpNATType: .fullCone, tcpNATType: .symmetric, lastUpdateTime: Date().timeIntervalSince1970 - 20), instId: id, version: "0.10.0")
        let peerRoute2 = NetworkStatus.Route(peerId: 456, ipv6Addr: .init(address: .init("fd00::1")!, networkLength: 64), nextHopPeerId: 789, cost: 2, pathLatency: 8, proxyCIDRs: [], hostname: "peer-2-relayed-windows", stunInfo: NetworkStatus.STUNInfo(udpNATType: .symmetric, tcpNATType: .restricted, lastUpdateTime: Date().timeIntervalSince1970 - 30), instId: id, version: "0.9.8")
        let peerRoute3 = NetworkStatus.Route(peerId: 256, ipv4Addr: .init(address: .init("10.144.144.14")!, networkLength: 32), ipv6Addr: .init(address: .init("fd00::2")!, networkLength: 48), nextHopPeerId: 789, cost: 1, pathLatency: 8, proxyCIDRs: [], hostname: "peer-3-relayed-verylong-verylong-verylong-verylong", stunInfo: NetworkStatus.STUNInfo(udpNATType: .openInternet, tcpNATType: .openInternet, lastUpdateTime: Date().timeIntervalSince1970 - 20), instId: id, version: "1.9.8")
        
        let conn1 = NetworkStatus.PeerConnInfo(connId: "conn-1", myPeerId: 0, isClient: true, peerId: 123, features: [], tunnel: NetworkStatus.TunnelInfo(tunnelType: "tcp", localAddr: NetworkStatus.Url(url:"192.168.1.100:55555"), remoteAddr: NetworkStatus.Url(url:"1.2.3.4:11010")), stats: NetworkStatus.PeerConnStats(rxBytes: 102400, txBytes: 204800, rxPackets: 100, txPackets: 200, latencyUs: 180000), lossRate: 0.01)
        let conn2 = NetworkStatus.PeerConnInfo(connId: "conn-2", myPeerId: 0, isClient: true, peerId: 256, features: [], tunnel: NetworkStatus.TunnelInfo(tunnelType: "udp", localAddr: NetworkStatus.Url(url:"192.168.1.100:55555"), remoteAddr: NetworkStatus.Url(url:"1.2.3.4:11010")), stats: NetworkStatus.PeerConnStats(rxBytes: 102400, txBytes: 204800, rxPackets: 100, txPackets: 200, latencyUs: 5000), lossRate: 0.01)

        let peer1 = NetworkStatus.PeerInfo(peerId: 123, conns: [conn1])
        let peer2 = NetworkStatus.PeerInfo(peerId: 256, conns: [conn1, conn2])
        
        return NetworkStatus(
            devName: "utun10",
            myNodeInfo: myNodeInfo,
            events: [
                "{\"time\":\"2026-01-04T14:31:55.012731+08:00\",\"event\":{\"PeerAdded\":4129348860}}",
                "{\"time\":\"2026-01-04T14:31:55.012711+08:00\",\"event\":{\"PeerConnAdded\":{\"conn_id\":\"11fdb3dd-9f35-4ab3-b255-133f1c7dad38\",\"my_peer_id\":3967454550,\"peer_id\":4129348860,\"features\":[],\"tunnel\":{\"tunnel_type\":\"tcp\",\"local_addr\":{\"url\":\"tcp://192.168.31.19:58758\"},\"remote_addr\":{\"url\":\"tcp://public.easytier.top:11010\"}},\"stats\":{\"rx_bytes\":91,\"tx_bytes\":93,\"rx_packets\":1,\"tx_packets\":1,\"latency_us\":0},\"loss_rate\":0.0,\"is_client\":true,\"network_name\":\"sijie-easytier-public\",\"is_closed\":false}}}",
                "{\"time\":\"2026-01-04T14:31:54.872468+08:00\",\"event\":{\"ListenerAdded\":\"wg://0.0.0.0:11011\"}}",
                "{\"time\":\"2026-01-04T14:31:54.866061+08:00\",\"event\":{\"Connecting\":\"tcp://public.easytier.top:11010\"}}",
                "{\"time\":\"2026-01-04T14:31:53.869940+08:00\",\"event\":{\"ListenerAdded\":\"wg://[::]:11011\"}}",
                "{\"time\":\"2026-01-04T14:31:53.869581+08:00\",\"event\":{\"ListenerAddFailed\":[\"wg://0.0.0.0:11011\",\"error: IOError(Os { code: 48, kind: AddrInUse, message: \\\"Address already in use\\\" }), retry listen later...\"]}}",
                "{\"time\":\"2026-01-04T14:31:53.868529+08:00\",\"event\":{\"ListenerAdded\":\"udp://[::]:11010\"}}",
                "{\"time\":\"2026-01-04T14:31:53.868207+08:00\",\"event\":{\"ListenerAdded\":\"udp://0.0.0.0:11010\"}}",
                "{\"time\":\"2026-01-04T14:31:53.865719+08:00\",\"event\":{\"ListenerAdded\":\"tcp://0.0.0.0:11010\"}}",
                "{\"time\":\"2026-01-04T14:31:53.865237+08:00\",\"event\":{\"ListenerAdded\":\"tcp://[::]:11010\"}}",
                "{\"time\":\"2026-01-04T14:31:53.863019+08:00\",\"event\":{\"ListenerAdded\":\"ring://360e18ba-81de-4bd0-b32a-07958ee9c917\"}}"
            ],
            routes: [peerRoute1, peerRoute2, peerRoute3],
            peers: [peer1, peer2],
            peerRoutePairs: [
                NetworkStatus.PeerRoutePair(route: peerRoute1, peer: peer1),
                NetworkStatus.PeerRoutePair(route: peerRoute2, peer: nil),
                NetworkStatus.PeerRoutePair(route: peerRoute3, peer: peer2)
            ],
            running: true,
            errorMsg: nil
        )
    }
}
