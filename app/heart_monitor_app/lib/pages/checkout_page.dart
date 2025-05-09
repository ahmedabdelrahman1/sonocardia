import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  final _addressController = TextEditingController();
  final _alternativeAddressController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvcController = TextEditingController();
  final _cardHolderController = TextEditingController();
  bool _useAlternativeAddress = false;
  String _selectedPaymentMethod = 'card'; // 'card' or 'cod'
  bool _isProcessing = false;
  String _selectedShippingLocation = 'inside_cairo'; // 'inside_cairo' or 'outside_cairo'

  double? _basePrice;
  double? _insideCairoShipping;
  double? _outsideCairoShipping;
  bool _pricesLoading = true;

  double get _totalPrice {
    if (_basePrice == null || _insideCairoShipping == null || _outsideCairoShipping == null) return 0.0;
    final shippingCost = _selectedShippingLocation == 'inside_cairo'
        ? _insideCairoShipping!
        : _outsideCairoShipping!;
    return _basePrice! + shippingCost;
  }

  @override
  void initState() {
    super.initState();
    _loadPrices();
    _loadUserAddress();
  }

  Future<void> _loadPrices() async {
    setState(() => _pricesLoading = true);
    try {
      final doc = await FirebaseFirestore.instance.collection('price_settings').doc('price_settings').get();
      if (doc.exists && doc.data() != null) {
        dynamic deviceRaw = doc['device_price'];
        dynamic insideRaw = doc['shippment_inside'];
        dynamic outsideRaw = doc['shippment_outside'];
        double? devicePrice;
        double? insidePrice;
        double? outsidePrice;
        if (deviceRaw is num) devicePrice = deviceRaw.toDouble();
        else if (deviceRaw is String && deviceRaw.isNotEmpty) devicePrice = double.tryParse(deviceRaw);
        if (insideRaw is num) insidePrice = insideRaw.toDouble();
        else if (insideRaw is String && insideRaw.isNotEmpty) insidePrice = double.tryParse(insideRaw);
        if (outsideRaw is num) outsidePrice = outsideRaw.toDouble();
        else if (outsideRaw is String && outsideRaw.isNotEmpty) outsidePrice = double.tryParse(outsideRaw);
        setState(() {
          _basePrice = devicePrice;
          _insideCairoShipping = insidePrice;
          _outsideCairoShipping = outsidePrice;
        });
      }
    } catch (e) {
      print('Error loading prices: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading prices: $e'), backgroundColor: Colors.red),
      );
    }
    setState(() => _pricesLoading = false);
  }

  Future<void> _saveOrder() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_basePrice == null || _insideCairoShipping == null || _outsideCairoShipping == null) return;
    setState(() {
      _isProcessing = true;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not logged in');
      }
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!userDoc.exists) {
        throw Exception('User data not found');
      }
      final userData = userDoc.data() as Map<String, dynamic>;
      final userName = userData['name'] ?? user.uid;
      final shippingAddress = _useAlternativeAddress
          ? _alternativeAddressController.text
          : _addressController.text;
      final orderRef = FirebaseFirestore.instance.collection('orders').doc();
      await orderRef.set({
        'user_id': user.uid,
        'user_name': userName,
        'order_id': orderRef.id,
        'address': shippingAddress,
        'payment_method': _selectedPaymentMethod == 'cod' ? 'Cash on Delivery' : 'Credit/Debit Card',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'base_price': _basePrice,
        'shipping_cost': _selectedShippingLocation == 'inside_cairo' ? _insideCairoShipping : _outsideCairoShipping,
        'total_price': _totalPrice,
        'shipping_location': _selectedShippingLocation,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order placed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error placing order: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _loadUserAddress() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        
        if (userDoc.exists) {
          final userData = userDoc.data() as Map<String, dynamic>;
          setState(() {
            _addressController.text = userData['address'] ?? '';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading address: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _addressController.dispose();
    _alternativeAddressController.dispose();
    _cardNumberController.dispose();
    _expiryController.dispose();
    _cvcController.dispose();
    _cardHolderController.dispose();
    super.dispose();
  }

  Widget _buildPaymentMethodOption(String method, String title, IconData icon, List<Widget>? additionalWidgets) {
    final isSelected = _selectedPaymentMethod == method;
    return Card(
      elevation: isSelected ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? const Color(0xFFFF4C4C) : Colors.grey.shade300,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedPaymentMethod = method;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    color: isSelected ? const Color(0xFFFF4C4C) : Colors.grey,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? const Color(0xFFFF4C4C) : Colors.black,
                    ),
                  ),
                  const Spacer(),
                  if (isSelected)
                    const Icon(
                      Icons.check_circle,
                      color: Color(0xFFFF4C4C),
                    ),
                ],
              ),
              if (additionalWidgets != null) ...[
                const SizedBox(height: 16),
                ...additionalWidgets,
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_pricesLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Checkout',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFFFF4C4C),
        elevation: 2,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSectionHeader('Order Summary', Icons.shopping_cart),
              const SizedBox(height: 20),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Base Price: ${_basePrice?.toStringAsFixed(2) ?? '...'} L.E',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Shipping Cost: ${_selectedShippingLocation == 'inside_cairo' ? _insideCairoShipping?.toStringAsFixed(2) : _outsideCairoShipping?.toStringAsFixed(2)} L.E',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Divider(),
                      Text(
                        'Total Price: ${_totalPrice.toStringAsFixed(2)} L.E',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFF4C4C),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              _buildSectionHeader('Shipping Location', Icons.location_on),
              const SizedBox(height: 20),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RadioListTile<String>(
                        title: Text(
                          'Inside Cairo (${_insideCairoShipping?.toStringAsFixed(2) ?? '...'} L.E)',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        value: 'inside_cairo',
                        groupValue: _selectedShippingLocation,
                        onChanged: (value) {
                          setState(() {
                            _selectedShippingLocation = value!;
                          });
                        },
                        activeColor: const Color(0xFFFF4C4C),
                      ),
                      RadioListTile<String>(
                        title: Text(
                          'Outside Cairo (${_outsideCairoShipping?.toStringAsFixed(2) ?? '...'} L.E)',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        value: 'outside_cairo',
                        groupValue: _selectedShippingLocation,
                        onChanged: (value) {
                          setState(() {
                            _selectedShippingLocation = value!;
                          });
                        },
                        activeColor: const Color(0xFFFF4C4C),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              _buildSectionHeader('Shipping Information', Icons.local_shipping),
              const SizedBox(height: 20),
              _buildTextField(
                controller: _addressController,
                label: 'Shipping Address',
                enabled: false,
                validator: (value) {
                  if (value?.isEmpty ?? true) {
                    return 'Please enter your shipping address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Checkbox(
                    value: _useAlternativeAddress,
                    onChanged: (value) {
                      setState(() {
                        _useAlternativeAddress = value ?? false;
                      });
                    },
                    activeColor: const Color(0xFFFF4C4C),
                  ),
                  Text(
                    'Use different shipping address',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              if (_useAlternativeAddress) ...[
                const SizedBox(height: 16),
                _buildTextField(
                  controller: _alternativeAddressController,
                  label: 'Alternative Shipping Address',
                  validator: (value) {
                    if (_useAlternativeAddress && (value?.isEmpty ?? true)) {
                      return 'Please enter alternative shipping address';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 32),
              _buildSectionHeader('Payment Method', Icons.payment),
              const SizedBox(height: 20),
              _buildPaymentMethodOption(
                'cod',
                'Cash on Delivery',
                Icons.money,
                [
                  Text(
                    'Pay when you receive your order',
                    style: GoogleFonts.poppins(
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildPaymentMethodOption(
                'card',
                'Credit/Debit Card',
                Icons.credit_card,
                [
                  Row(
                    children: [
                      Image.network(
                        'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5e/Visa_Inc._logo.svg/2560px-Visa_Inc._logo.svg.png',
                        height: 20,
                      ),
                      const SizedBox(width: 16),
                      Image.network(
                        'https://upload.wikimedia.org/wikipedia/commons/thumb/2/2a/Mastercard-logo.svg/1280px-Mastercard-logo.svg.png',
                        height: 30,
                      ),
                    ],
                  ),
                  if (_selectedPaymentMethod == 'card') ...[
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _cardHolderController,
                      label: 'Card Holder Name',
                      validator: (value) {
                        if (value?.isEmpty ?? true) {
                          return 'Please enter card holder name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _cardNumberController,
                      label: 'Card Number',
                      keyboardType: TextInputType.number,
                      maxLength: 16,
                      validator: (value) {
                        if (value?.isEmpty ?? true) {
                          return 'Please enter a card number';
                        }
                        if (value!.length < 16) {
                          return 'Card number must be 16 digits';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: _expiryController,
                            label: 'MM/YY',
                            keyboardType: TextInputType.number,
                            maxLength: 5,
                            validator: (value) {
                              if (value?.isEmpty ?? true) {
                                return 'Enter expiry date';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildTextField(
                            controller: _cvcController,
                            label: 'CVC',
                            keyboardType: TextInputType.number,
                            maxLength: 3,
                            validator: (value) {
                              if (value?.isEmpty ?? true) {
                                return 'Enter CVC';
                              }
                              if (value!.length < 3) {
                                return 'CVC must be 3 digits';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isProcessing ? null : _saveOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4C4C),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                child: _isProcessing
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        'Complete Order',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFFF4C4C), size: 24),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    int? maxLength,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.grey),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFF4C4C), width: 2),
        ),
        filled: true,
        fillColor: enabled ? Colors.grey.shade50 : Colors.grey.shade200,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      keyboardType: keyboardType,
      maxLength: maxLength,
      validator: validator,
      enabled: enabled,
    );
  }
} 