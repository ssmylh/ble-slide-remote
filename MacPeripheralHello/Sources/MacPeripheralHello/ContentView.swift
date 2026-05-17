import CoreBluetooth
import SwiftUI
import AppKit
import ApplicationServices

// MARK: - Command Types
enum SlideCommand: String {
    case previousPage = "prev"
    case nextPage = "next"
}

final class PeripheralViewModel: NSObject, ObservableObject, CBPeripheralManagerDelegate {
    @Published var statusText = "Bluetooth initializing..."
    @Published var logs: [String] = []

    private let serviceUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF0")
    private let characteristicUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF1")
    private let commandCharacteristicUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF2")
    private let payload = Data("Hello from MacPeripheralHello".utf8)

    private var peripheralManager: CBPeripheralManager!
    private var messageCharacteristic: CBMutableCharacteristic?
    private var commandCharacteristic: CBMutableCharacteristic?
    private var didRequestAccessibilityPrompt = false

    override init() {
        super.init()
        peripheralManager = CBPeripheralManager(delegate: self, queue: nil)
        appendLog("CBPeripheralManager created")
        appendLog("Bundle ID: \(Bundle.main.bundleIdentifier ?? "(nil)")")
        appendLog("Bundle Path: \(Bundle.main.bundlePath)")
        appendLog(AXIsProcessTrusted() ? "Accessibility permission: granted" : "Accessibility permission: NOT granted")
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            setStatus("Bluetooth is ON. Publishing service...")
            appendLog("State changed: poweredOn")
            publishService()
        case .poweredOff:
            setStatus("Bluetooth is OFF")
            appendLog("State changed: poweredOff")
        case .unauthorized:
            setStatus("Bluetooth permission denied")
            appendLog("State changed: unauthorized")
        case .unsupported:
            setStatus("Bluetooth is unsupported")
            appendLog("State changed: unsupported")
        case .resetting:
            setStatus("Bluetooth resetting")
            appendLog("State changed: resetting")
        case .unknown:
            setStatus("Bluetooth state unknown")
            appendLog("State changed: unknown")
        @unknown default:
            setStatus("Bluetooth state unavailable")
            appendLog("State changed: unknown future value")
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: (any Error)?) {
        if let error {
            setStatus("Failed to publish service")
            appendLog("didAdd service error: \(error.localizedDescription)")
            return
        }

        setStatus("Service published. Starting advertising...")
        appendLog("Service published: \(service.uuid.uuidString)")

        peripheral.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [serviceUUID],
            CBAdvertisementDataLocalNameKey: "MacPeripheralHello"
        ])
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: (any Error)?) {
        if let error {
            setStatus("Advertising failed")
            appendLog("Advertising error: \(error.localizedDescription)")
            return
        }

        setStatus("Advertising as MacPeripheralHello")
        appendLog("Advertising started")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        guard request.characteristic.uuid == characteristicUUID else {
            peripheral.respond(to: request, withResult: .attributeNotFound)
            return
        }

        guard request.offset <= payload.count else {
            peripheral.respond(to: request, withResult: .invalidOffset)
            return
        }

        request.value = payload.subdata(in: request.offset..<payload.count)
        peripheral.respond(to: request, withResult: .success)
        appendLog("Read request served")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            guard request.characteristic.uuid == commandCharacteristicUUID else {
                peripheral.respond(to: request, withResult: .attributeNotFound)
                continue
            }

            guard let data = request.value, let commandString = String(data: data, encoding: .utf8) else {
                peripheral.respond(to: request, withResult: .invalidAttributeValueLength)
                appendLog("Invalid command data received")
                continue
            }

            appendLog("Command received: \(commandString)")

            if let command = SlideCommand(rawValue: commandString) {
                handleSlideCommand(command)
                peripheral.respond(to: request, withResult: .success)
            } else {
                peripheral.respond(to: request, withResult: .requestNotSupported)
                appendLog("Unknown command: \(commandString)")
            }
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        appendLog("Central subscribed to characteristic")
        guard let messageCharacteristic else {
            appendLog("Notification failed: characteristic not ready")
            return
        }

        let sent = peripheral.updateValue(payload, for: messageCharacteristic, onSubscribedCentrals: [central])
        appendLog(sent ? "Notification sent" : "Notification queued")
    }

    // MARK: - Slide Control via CGEvent
    private func handleSlideCommand(_ command: SlideCommand) {
        guard AXIsProcessTrusted() else {
            requestAccessibilityPermissionIfNeeded(prompt: true)
            appendLog("Cannot post keyboard event: Accessibility permission is required")
            return
        }

        let frontmostApp = NSWorkspace.shared.frontmostApplication?.localizedName ?? "unknown"
        appendLog("Frontmost app: \(frontmostApp)")

        let keyCode: CGKeyCode
        switch command {
        case .previousPage:
            keyCode = 0x7B // Left Arrow key code
            appendLog("Sending Left Arrow")
        case .nextPage:
            keyCode = 0x7C // Right Arrow key code
            appendLog("Sending Right Arrow")
        }

        guard let source = CGEventSource(stateID: .combinedSessionState) else {
            appendLog("Failed to create CGEventSource")
            return
        }

        let keyDownEvent = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let keyUpEvent = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)

        keyDownEvent?.post(tap: .cghidEventTap)
        usleep(50000) // 50ms delay
        keyUpEvent?.post(tap: .cghidEventTap)

        appendLog("Keyboard event posted: \(command.rawValue)")
    }

    private func publishService() {
        peripheralManager.stopAdvertising()
        peripheralManager.removeAllServices()

        // Characteristic 1: Read + Notify (message)
        let messageChar = CBMutableCharacteristic(
            type: characteristicUUID,
            properties: [.read, .notify, .notifyEncryptionRequired],
            value: nil,
            permissions: [.readEncryptionRequired]
        )
        messageCharacteristic = messageChar

        // Characteristic 2: Write command
        let commandChar = CBMutableCharacteristic(
            type: commandCharacteristicUUID,
            properties: [.write, .writeWithoutResponse],
            value: nil,
            permissions: [.writeEncryptionRequired]
        )
        commandCharacteristic = commandChar

        let service = CBMutableService(type: serviceUUID, primary: true)
        service.characteristics = [messageChar, commandChar]
        peripheralManager.add(service)
        appendLog("Published 2 characteristics: message (read/notify) + command (write/writeWithoutResponse)")
    }

    private func requestAccessibilityPermissionIfNeeded(prompt: Bool) {
        if prompt && didRequestAccessibilityPrompt {
            return
        }

        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let options = [promptKey: prompt] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if prompt {
            didRequestAccessibilityPrompt = true
        }
    }

    private func appendLog(_ text: String) {
        logs.insert(text, at: 0)
    }

    private func setStatus(_ text: String) {
        statusText = text
    }
}

struct ContentView: View {
    @StateObject private var viewModel = PeripheralViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Mac BLE Peripheral")
                .font(.largeTitle)

            Text(viewModel.statusText)
                .font(.headline)

            Text("Service UUID: 12345678-1234-5678-1234-56789ABCDEF0")
                .foregroundStyle(.secondary)

            Text("Characteristic UUID: 12345678-1234-5678-1234-56789ABCDEF1")
                .foregroundStyle(.secondary)

            Divider()

            Text("Logs")
                .font(.headline)

            List(Array(viewModel.logs.enumerated()), id: \.offset) { _, log in
                Text(log)
                    .font(.system(.body, design: .monospaced))
            }
        }
        .frame(minWidth: 480, minHeight: 320)
        .padding(32)
    }
}

#Preview {
    ContentView()
}
