import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class DevicePriceControl extends StatefulWidget {
  final bool readonly; // true for users, false for admins
  const DevicePriceControl({Key? key, this.readonly = false}) : super(key: key);

  @override
  State<DevicePriceControl> createState() => _DevicePriceControlState();
}

class _DevicePriceControlState extends State<DevicePriceControl> {
  final TextEditingController _deviceController = TextEditingController();
  final TextEditingController _shipmentInsideController = TextEditingController();
  final TextEditingController _shipmentOutsideController = TextEditingController();
  double? _currentDevicePrice;
  double? _currentShipmentInsidePrice;
  double? _currentShipmentOutsidePrice;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetchPrices();
  }

  Future<void> _fetchPrices() async {
    setState(() => _loading = true);
    try {
      final doc = await FirebaseFirestore.instance.collection('price_settings').doc('price_settings').get();
      if (doc.exists && doc.data() != null) {
        dynamic deviceRaw = doc['device_price'];
        dynamic shipmentInsideRaw = doc['shippment_inside'];
        dynamic shipmentOutsideRaw = doc['shippment_outside'];
        double? devicePrice;
        double? shipmentInsidePrice;
        double? shipmentOutsidePrice;
        if (deviceRaw is num) {
          devicePrice = deviceRaw.toDouble();
        } else if (deviceRaw is String && deviceRaw.isNotEmpty) {
          devicePrice = double.tryParse(deviceRaw);
        }
        if (shipmentInsideRaw is num) {
          shipmentInsidePrice = shipmentInsideRaw.toDouble();
        } else if (shipmentInsideRaw is String && shipmentInsideRaw.isNotEmpty) {
          shipmentInsidePrice = double.tryParse(shipmentInsideRaw);
        }
        if (shipmentOutsideRaw is num) {
          shipmentOutsidePrice = shipmentOutsideRaw.toDouble();
        } else if (shipmentOutsideRaw is String && shipmentOutsideRaw.isNotEmpty) {
          shipmentOutsidePrice = double.tryParse(shipmentOutsideRaw);
        }
        setState(() {
          _currentDevicePrice = devicePrice;
          _currentShipmentInsidePrice = shipmentInsidePrice;
          _currentShipmentOutsidePrice = shipmentOutsidePrice;
          _deviceController.text = devicePrice?.toStringAsFixed(2) ?? '';
          _shipmentInsideController.text = shipmentInsidePrice?.toStringAsFixed(2) ?? '';
          _shipmentOutsideController.text = shipmentOutsidePrice?.toStringAsFixed(2) ?? '';
        });
      }
    } catch (e) {
      print('Error fetching prices: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading prices: $e'), backgroundColor: Colors.red),
      );
    }
    setState(() => _loading = false);
  }

  Future<void> _savePrices() async {
    final newDevicePrice = double.tryParse(_deviceController.text);
    final newShipmentInsidePrice = double.tryParse(_shipmentInsideController.text);
    final newShipmentOutsidePrice = double.tryParse(_shipmentOutsideController.text);
    if (newDevicePrice == null || newDevicePrice < 0 || newShipmentInsidePrice == null || newShipmentInsidePrice < 0 || newShipmentOutsidePrice == null || newShipmentOutsidePrice < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter valid prices.'), backgroundColor: Colors.red),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await FirebaseFirestore.instance.collection('price_settings').doc('price_settings').set({
        'device_price': newDevicePrice,
        'shippment_inside': newShipmentInsidePrice,
        'shippment_outside': newShipmentOutsidePrice,
      });
      setState(() {
        _currentDevicePrice = newDevicePrice;
        _currentShipmentInsidePrice = newShipmentInsidePrice;
        _currentShipmentOutsidePrice = newShipmentOutsidePrice;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prices updated!'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Device & Shipment Prices',
          style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFFFF4C4C),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text('Current Device Price:', style: GoogleFonts.poppins(fontSize: 18)),
                            const SizedBox(height: 8),
                            Text(
                              _currentDevicePrice != null ? '${_currentDevicePrice!.toStringAsFixed(2)} L.E' : 'Not set',
                              style: GoogleFonts.orbitron(
                                fontSize: MediaQuery.of(context).size.width < 400 ? 22 : 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text('Current Shipment Price (Inside Cairo):', style: GoogleFonts.poppins(fontSize: 18)),
                            const SizedBox(height: 8),
                            Text(
                              _currentShipmentInsidePrice != null ? '${_currentShipmentInsidePrice!.toStringAsFixed(2)} L.E' : 'Not set',
                              style: GoogleFonts.orbitron(
                                fontSize: MediaQuery.of(context).size.width < 400 ? 22 : 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text('Current Shipment Price (Outside Cairo):', style: GoogleFonts.poppins(fontSize: 18)),
                            const SizedBox(height: 8),
                            Text(
                              _currentShipmentOutsidePrice != null ? '${_currentShipmentOutsidePrice!.toStringAsFixed(2)} L.E' : 'Not set',
                              style: GoogleFonts.orbitron(
                                fontSize: MediaQuery.of(context).size.width < 400 ? 22 : 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                            const SizedBox(height: 32),
                            TextField(
                              controller: _deviceController,
                              enabled: !widget.readonly,
                              keyboardType: TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Set New Device Price',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.price_change),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _shipmentInsideController,
                              enabled: !widget.readonly,
                              keyboardType: TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Set New Shipment Price (Inside Cairo)',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.local_shipping),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _shipmentOutsideController,
                              enabled: !widget.readonly,
                              keyboardType: TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Set New Shipment Price (Outside Cairo)',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.local_shipping),
                              ),
                            ),
                            const SizedBox(height: 24),
                            if (!widget.readonly)
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _savePrices,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF4C4C),
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    textStyle: GoogleFonts.orbitron(fontSize: 18, fontWeight: FontWeight.bold),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: const Text('Save', style: TextStyle(color: Colors.white)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
} 