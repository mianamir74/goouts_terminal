// TERMINAL SETTINGS. Device only.
//
// Split from merchant_terminal settings_screen.dart on 1 August 2026, and the
// four business sections were deleted on 3 August after the first analyze run
// reported them as unreferenced. Business hours, delivery settings, loyalty
// and account belong to the owner and live in GoOuts Business.
//
// The printer belongs to the device, so it stays here. This is also why
// bluetooth_print is a dependency of the Terminal and NOT of Business.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:bluetooth_print/bluetooth_print.dart';
import 'package:bluetooth_print/bluetooth_print_model.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  int _sectionIndex = 0;
  final _bluetoothPrint = BluetoothPrint.instance;
  List<BluetoothDevice> _devices = [];
  BluetoothDevice? _connectedDevice;
  bool _scanning = false;
  bool _connecting = false;

  final _sections = ['Printer Setup'];

  @override
  void initState() {
    super.initState();
    _bluetoothPrint.state.listen((state) {
      if (mounted) {
        if (state == BluetoothPrint.CONNECTED) {
          // connected
        } else if (state == BluetoothPrint.DISCONNECTED) {
          setState(() => _connectedDevice = null);
        }
      }
    });
  }

  Future<void> _startScan() async {
    setState(() { _scanning = true; _devices = []; });
    _bluetoothPrint.startScan(timeout: const Duration(seconds: 8));
    _bluetoothPrint.scanResults.listen((results) {
      if (mounted) setState(() => _devices = results);
    });
    await Future.delayed(const Duration(seconds: 8));
    _bluetoothPrint.stopScan();
    if (mounted) setState(() => _scanning = false);
  }

  Future<void> _connect(BluetoothDevice device) async {
    setState(() => _connecting = true);
    try {
      await _bluetoothPrint.connect(device);
      setState(() => _connectedDevice = device);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connection failed: $e'), backgroundColor: Colors.red),
        );
      }
    }
    if (mounted) setState(() => _connecting = false);
  }

  Future<void> _testPrint() async {
    await _bluetoothPrint.printReceipt(
      {
        // bluetooth_print 4.3.0 does not export PaperSize. Its config map
        // takes plain millimetre values. 80mm is the standard receipt roll
        // this terminal is specified for.
        // NOT YET TESTED AGAINST A REAL PRINTER. See the README.
        'width': 80,
      },
      [
        LineText(type: LineText.TYPE_TEXT, content: 'GoOuts Food', align: LineText.ALIGN_CENTER,
            // `bold` is not a LineText parameter in bluetooth_print 4.3.0.
            fontZoom: 2, underline: 1),
        LineText(type: LineText.TYPE_TEXT, content: 'Merchant Terminal Test Print', align: LineText.ALIGN_CENTER),
        LineText(type: LineText.TYPE_TEXT, content: '--------------------------------', align: LineText.ALIGN_CENTER),
        LineText(type: LineText.TYPE_TEXT, content: 'Printer is working correctly.', align: LineText.ALIGN_CENTER),
        LineText(type: LineText.TYPE_TEXT, content: '--------------------------------', align: LineText.ALIGN_CENTER),
        LineText(type: LineText.TYPE_TEXT, content: 'www.goouts.co.uk', align: LineText.ALIGN_CENTER),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final merchant = auth.merchantData;

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B3E),
      body: Row(
        children: [
          // Settings nav
          Container(
            width: 240,
            color: const Color(0xFF081425),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 28, 20, 16),
                  child: Text('Settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                ),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 8),
                ...List.generate(_sections.length, (i) {
                  final isSelected = _sectionIndex == i;
                  return GestureDetector(
                    onTap: () => setState(() => _sectionIndex = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF0392CA).withValues(alpha: 0.15) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: isSelected ? Border.all(color: const Color(0xFF0392CA).withValues(alpha: 0.4)) : null,
                      ),
                      child: Row(
                        children: [
                          Icon(_sectionIcon(i),
                              color: isSelected ? const Color(0xFF0392CA) : Colors.white38, size: 18),
                          const SizedBox(width: 10),
                          Text(_sections[i],
                              style: TextStyle(
                                  color: isSelected ? const Color(0xFF0392CA) : Colors.white70,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 14)),
                        ],
                      ),
                    ),
                  );
                }),
                const Spacer(),
                // Sign out
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.withValues(alpha: 0.1),
                      foregroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Sign Out'),
                    onPressed: () => auth.signOut(),
                  ),
                ),
              ],
            ),
          ),
          // Content area
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: [
                _printerSection(),
              ][_sectionIndex],
            ),
          ),
        ],
      ),
    );
  }

  IconData _sectionIcon(int i) {
    return [
      Icons.print_outlined,
    ][i];
  }

  Widget _printerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Printer Setup', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const Text('Connect a Star Micronics TSP650II or compatible 80mm Bluetooth thermal printer.',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 24),
        // Connected printer card
        if (_connectedDevice != null) ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.print, color: Color(0xFF10B981), size: 36),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_connectedDevice!.name ?? 'Bluetooth Printer',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(_connectedDevice!.address ?? '',
                          style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      const Text('Connected and ready to print',
                          style: TextStyle(color: Color(0xFF10B981), fontSize: 12)),
                    ],
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.print_outlined, size: 18),
                  label: const Text('Test Print'),
                  onPressed: _testPrint,
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red)),
                  icon: const Icon(Icons.link_off, size: 18),
                  label: const Text('Disconnect'),
                  onPressed: () => _bluetoothPrint.disconnect(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        // Scan button
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0392CA),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon: _scanning
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.bluetooth_searching, size: 20),
          label: Text(_scanning ? 'Scanning...' : 'Scan for Printers'),
          onPressed: _scanning ? null : _startScan,
        ),
        const SizedBox(height: 20),
        // Device list
        if (_devices.isNotEmpty) ...[
          const Text('Available Printers', style: TextStyle(color: Colors.white54, fontSize: 13)),
          const SizedBox(height: 8),
          ..._devices.map((device) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.print_outlined, color: Colors.white38, size: 24),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(device.name ?? 'Unknown Device', style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(device.address ?? '', style: const TextStyle(color: Colors.white38, fontSize: 12)),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0392CA),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: _connecting ? null : () => _connect(device),
                      child: _connecting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Connect'),
                    ),
                  ],
                ),
              )),
        ],
      ],
    );
  }

  Widget _settingRow(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          SizedBox(width: 200, child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 14))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
        ],
      ),
    );
  }

  Widget _infoBox(IconData icon, Color color, String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: TextStyle(color: color, fontSize: 13))),
        ],
      ),
    );
  }
}
