import CoreBluetooth
import SwiftUI

final class CentralViewModel: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var bluetoothStateText = "Bluetooth initializing..."
    @Published var scanButtonText = "Start Scan"
    @Published var discoveredPeripheralName = "Not discovered yet"
    @Published var receivedMessage = "No message"
    @Published var logs: [String] = []

    private let serviceUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF0")
    private let characteristicUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF1")
    private let commandCharacteristicUUID = CBUUID(string: "12345678-1234-5678-1234-56789ABCDEF2")

    private var centralManager: CBCentralManager!
    private var connectedPeripheral: CBPeripheral?
    private var commandCharacteristic: CBCharacteristic?
    private var isScanning = false

    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
        appendLog("CBCentralManager created")
    }

    func toggleScan() {
        if isScanning {
            centralManager.stopScan()
            isScanning = false
            scanButtonText = "Start Scan"
            appendLog("Scan stopped")
            return
        }

        guard centralManager.state == .poweredOn else {
            appendLog("Cannot scan while Bluetooth is not powered on")
            return
        }

        centralManager.scanForPeripherals(withServices: [serviceUUID], options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        isScanning = true
        scanButtonText = "Stop Scan"
        appendLog("Scan started for service UUID")
    }

    func sendCommand(_ command: String) {
        guard centralManager.state == .poweredOn else {
            appendLog("Cannot send command: Bluetooth is not powered on")
            return
        }

        guard let peripheral = connectedPeripheral,
              let characteristic = commandCharacteristic else {
            appendLog("Cannot send command: not connected or characteristic not found")
            return
        }

        guard peripheral.state == .connected else {
            appendLog("Cannot send command: peripheral is not connected")
            return
        }

        guard let data = command.data(using: .utf8) else {
            appendLog("Failed to encode command: \(command)")
            return
        }

        if characteristic.properties.contains(.write) {
            peripheral.writeValue(data, for: characteristic, type: .withResponse)
            appendLog("Requested command write (withResponse): \(command)")
        } else {
            peripheral.writeValue(data, for: characteristic, type: .withoutResponse)
            appendLog("Requested command write (withoutResponse): \(command)")
        }
    }

    func sendPreviousPageCommand() {
        sendCommand("prev")
    }

    func sendNextPageCommand() {
        sendCommand("next")
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            bluetoothStateText = "Bluetooth is ON"
            appendLog("State changed: poweredOn")
        case .poweredOff:
            bluetoothStateText = "Bluetooth is OFF"
            appendLog("State changed: poweredOff")
            clearConnectionContext(reason: "Bluetooth powered off")
        case .unauthorized:
            bluetoothStateText = "Bluetooth permission denied"
            appendLog("State changed: unauthorized")
            clearConnectionContext(reason: "Bluetooth unauthorized")
        case .unsupported:
            bluetoothStateText = "Bluetooth is unsupported"
            appendLog("State changed: unsupported")
            clearConnectionContext(reason: "Bluetooth unsupported")
        case .resetting:
            bluetoothStateText = "Bluetooth resetting"
            appendLog("State changed: resetting")
            clearConnectionContext(reason: "Bluetooth resetting")
        case .unknown:
            bluetoothStateText = "Bluetooth state unknown"
            appendLog("State changed: unknown")
        @unknown default:
            bluetoothStateText = "Bluetooth state unavailable"
            appendLog("State changed: unknown future value")
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "(no name)"
        discoveredPeripheralName = "\(name) RSSI=\(RSSI)"
        appendLog("Discovered: \(name)")

        guard connectedPeripheral == nil else { return }

        isScanning = false
        scanButtonText = "Start Scan"
        central.stopScan()

        connectedPeripheral = peripheral
        peripheral.delegate = self
        central.connect(peripheral, options: nil)
        appendLog("Connecting to: \(name)")
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        appendLog("Connected")
        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        appendLog("Connection failed: \(error?.localizedDescription ?? "unknown")")
        connectedPeripheral = nil
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: (any Error)?) {
        appendLog("Disconnected")
        connectedPeripheral = nil
        commandCharacteristic = nil
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        if let error {
            appendLog("Service discovery error: \(error.localizedDescription)")
            return
        }

        guard let services = peripheral.services else { return }
        for service in services where service.uuid == serviceUUID {
            appendLog("Service discovered")
            peripheral.discoverCharacteristics([characteristicUUID, commandCharacteristicUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        if let error {
            appendLog("Characteristic discovery error: \(error.localizedDescription)")
            return
        }

        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics {
            if characteristic.uuid == characteristicUUID {
                appendLog("Message characteristic discovered")
                peripheral.readValue(for: characteristic)
                peripheral.setNotifyValue(true, for: characteristic)
            } else if characteristic.uuid == commandCharacteristicUUID {
                appendLog("Command characteristic discovered")
                commandCharacteristic = characteristic
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        if let error {
            appendLog("Value update error: \(error.localizedDescription)")
            return
        }

        guard characteristic.uuid == characteristicUUID,
              let data = characteristic.value,
              let message = String(data: data, encoding: .utf8)
        else {
            return
        }

        receivedMessage = message
        appendLog("Received message: \(message)")
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: (any Error)?) {
        if let error {
            appendLog("Notification state error: \(error.localizedDescription)")
            return
        }

        appendLog(characteristic.isNotifying ? "Notification enabled" : "Notification disabled")
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        if let error {
            appendLog("Write error: \(error.localizedDescription)")
            return
        }

        if characteristic.uuid == commandCharacteristicUUID {
            appendLog("Command write acknowledged")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didModifyServices invalidatedServices: [CBService]) {
        let invalidated = invalidatedServices.map { $0.uuid.uuidString }.joined(separator: ", ")
        appendLog("Services modified: \(invalidated)")

        commandCharacteristic = nil
        peripheral.discoverServices([serviceUUID])
        appendLog("Rediscovering services after modification")
    }

    private func appendLog(_ text: String) {
        logs.insert(text, at: 0)
    }

    private func clearConnectionContext(reason: String) {
        if connectedPeripheral != nil || commandCharacteristic != nil {
            appendLog("Connection context cleared: \(reason)")
        }
        connectedPeripheral = nil
        commandCharacteristic = nil
    }
}

struct ContentView: View {
    @StateObject private var viewModel = CentralViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("iPhone BLE Central")
                .font(.largeTitle)

            Text(viewModel.bluetoothStateText)
                .font(.headline)

            Button(viewModel.scanButtonText) {
                viewModel.toggleScan()
            }

            Text("Discovered: \(viewModel.discoveredPeripheralName)")
                .foregroundStyle(.secondary)

            Text("Received: \(viewModel.receivedMessage)")
                .foregroundStyle(.secondary)

            Divider()

            Text("Slide Control")
                .font(.headline)

            HStack(spacing: 12) {
                Button(action: { viewModel.sendPreviousPageCommand() }) {
                    Label("Previous", systemImage: "arrowtriangle.left.fill")
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .cornerRadius(8)
                }

                Button(action: { viewModel.sendNextPageCommand() }) {
                    Label("Next", systemImage: "arrowtriangle.right.fill")
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .cornerRadius(8)
                }
            }

            Divider()

            Text("Logs")
                .font(.headline)

            List(Array(viewModel.logs.enumerated()), id: \.offset) { _, log in
                Text(log)
                    .font(.system(.body, design: .monospaced))
            }
        }
        .padding(32)
    }
}

#Preview {
    ContentView()
}
