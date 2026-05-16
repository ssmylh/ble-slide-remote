import CoreBluetooth
import SwiftUI

final class PeripheralViewModel: NSObject, ObservableObject, CBPeripheralManagerDelegate {
    @Published var statusText = "Bluetooth initializing..."
    @Published var logs: [String] = []

    private let serviceUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF0")
    private let characteristicUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF1")
    private let payload = Data("Hello from MacPeripheralHello".utf8)

    private var peripheralManager: CBPeripheralManager!
    private var messageCharacteristic: CBMutableCharacteristic?

    override init() {
        super.init()
        peripheralManager = CBPeripheralManager(delegate: self, queue: nil)
        appendLog("CBPeripheralManager created")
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

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        appendLog("Central subscribed to characteristic")
        guard let messageCharacteristic else {
            appendLog("Notification failed: characteristic not ready")
            return
        }

        let sent = peripheral.updateValue(payload, for: messageCharacteristic, onSubscribedCentrals: [central])
        appendLog(sent ? "Notification sent" : "Notification queued")
    }

    private func publishService() {
        peripheralManager.stopAdvertising()
        peripheralManager.removeAllServices()

        // Enforce encrypted BLE link for read and notify access.
        let characteristic = CBMutableCharacteristic(
            type: characteristicUUID,
            properties: [.read, .notify, .notifyEncryptionRequired],
            value: nil,
            permissions: [.readEncryptionRequired]
        )
        messageCharacteristic = characteristic

        let service = CBMutableService(type: serviceUUID, primary: true)
        service.characteristics = [characteristic]
        peripheralManager.add(service)
        appendLog("Published characteristic with encrypted read/notify required")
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
