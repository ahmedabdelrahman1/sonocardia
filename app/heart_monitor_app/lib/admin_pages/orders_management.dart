import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class OrdersManagement extends StatefulWidget {
  const OrdersManagement({super.key});

  @override
  State<OrdersManagement> createState() => _OrdersManagementState();
}

class _OrdersManagementState extends State<OrdersManagement> with SingleTickerProviderStateMixin {
  String _selectedStatus = 'all';
  bool _showSearch = false;
  late AnimationController _searchController;
  late Animation<double> _searchWidthAnimation;
  final TextEditingController _searchControllerText = TextEditingController();
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _searchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _searchWidthAnimation = Tween<double>(begin: 48, end: 220).animate(CurvedAnimation(
      parent: _searchController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchControllerText.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      if (_showSearch) {
        _searchController.reverse();
      } else {
        _searchController.forward();
      }
      _showSearch = !_showSearch;
    });
  }

  void _openFilterDialog() async {
    String? selected = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter by Status', style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 18),
              ...['all', 'pending', 'shipped', 'delivered'].map((status) => ListTile(
                    leading: Icon(
                      status == 'pending'
                          ? Icons.hourglass_empty
                          : status == 'shipped'
                              ? Icons.local_shipping
                              : status == 'delivered'
                                  ? Icons.check_circle
                                  : Icons.list_alt,
                      color: status == 'pending'
                          ? Colors.orange
                          : status == 'shipped'
                              ? Colors.blue
                              : status == 'delivered'
                                  ? Colors.green
                                  : Colors.blueGrey,
                    ),
                    title: Text(status[0].toUpperCase() + status.substring(1), style: GoogleFonts.poppins()),
                    trailing: _selectedStatus == status ? const Icon(Icons.check, color: Color(0xFFFF4C4C)) : null,
                    onTap: () => Navigator.pop(context, status),
                  )),
            ],
          ),
        );
      },
    );
    if (selected != null && selected != _selectedStatus) {
      setState(() {
        _selectedStatus = selected;
      });
    }
  }

  Future<void> _deleteOrder(String orderId) async {
    try {
      await FirebaseFirestore.instance.collection('orders').doc(orderId).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order deleted'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting order: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .update({
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Order status updated to $newStatus'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating order status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'shipped':
        return Colors.blue;
      case 'delivered':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Orders Management',
          style: GoogleFonts.orbitron(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFFFF4C4C),
        elevation: 2,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Row(
              children: [
                AnimatedBuilder(
                  animation: _searchWidthAnimation,
                  builder: (context, child) {
                    return Container(
                      width: _searchWidthAnimation.value,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.search, color: Color(0xFFFF4C4C)),
                            onPressed: _toggleSearch,
                          ),
                          if (_showSearch)
                            Expanded(
                              child: TextField(
                                controller: _searchControllerText,
                                autofocus: true,
                                decoration: const InputDecoration(
                                  hintText: 'Search...',
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 8),
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    _searchText = value.trim().toLowerCase();
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFFF4C4C),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      elevation: 2,
                      shadowColor: Colors.black12,
                    ),
                    icon: const Icon(Icons.filter_list),
                    label: const Text('Filter'),
                    onPressed: _openFilterDialog,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _OrderStatusIcon(
                  icon: Icons.hourglass_empty,
                  color: Colors.orange,
                  label: 'Pending',
                  status: 'pending',
                ),
                _OrderStatusIcon(
                  icon: Icons.local_shipping,
                  color: Colors.blue,
                  label: 'Shipped',
                  status: 'shipped',
                ),
                _OrderStatusIcon(
                  icon: Icons.check_circle,
                  color: Colors.green,
                  label: 'Delivered',
                  status: 'delivered',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _selectedStatus == 'all'
                  ? FirebaseFirestore.instance
                      .collection('orders')
                      .orderBy('createdAt', descending: true)
                      .snapshots()
                  : FirebaseFirestore.instance
                      .collection('orders')
                      .where('status', isEqualTo: _selectedStatus)
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error: ${snapshot.error}',
                      style: GoogleFonts.poppins(color: Colors.red),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  String message = 'No orders found';
                  if (_selectedStatus == 'pending') {
                    message = 'There are no pending orders available';
                  } else if (_selectedStatus == 'shipped') {
                    message = 'There are no shipped orders available';
                  } else if (_selectedStatus == 'delivered') {
                    message = 'There are no delivered orders available';
                  }
                  return Center(
                    child: Text(
                      message,
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        color: Colors.grey,
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final orderId = doc.id;
                    final status = data['status'] as String;
                    final userName = data['user_name'] as String;
                    final address = data['address'] as String;
                    final totalPrice = (data['total_price'] as num).toDouble();
                    final createdAt = (data['createdAt'] as Timestamp).toDate();
                    final paymentMethod = data['payment_method'] ?? 'N/A';

                    // Search filter
                    if (_searchText.isNotEmpty &&
                        !(orderId.toLowerCase().contains(_searchText) ||
                          userName.toLowerCase().contains(_searchText) ||
                          address.toLowerCase().contains(_searchText))) {
                      return const SizedBox.shrink();
                    }

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Order #${orderId.substring(0, 8)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(status),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Tooltip(
                                    message: status.toUpperCase(),
                                    child: Icon(
                                      status == 'pending'
                                          ? Icons.hourglass_empty
                                          : status == 'shipped'
                                              ? Icons.local_shipping
                                              : Icons.check_circle,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  tooltip: 'Delete Order',
                                  onPressed: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('Delete Order'),
                                        content: const Text('Are you sure you want to delete this order?'),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context, false),
                                            child: const Text('Cancel'),
                                          ),
                                          TextButton(
                                            onPressed: () => Navigator.pop(context, true),
                                            child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      await _deleteOrder(orderId);
                                    }
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Customer: $userName',
                              style: GoogleFonts.poppins(fontSize: 16),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Address: $address',
                              style: GoogleFonts.poppins(fontSize: 16),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Payment: $paymentMethod',
                              style: GoogleFonts.poppins(fontSize: 16),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Total: ${totalPrice.toStringAsFixed(2)} L.E',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Date: ${createdAt.toString().split('.')[0]}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _buildStatusButton(
                                  'Pending',
                                  'pending',
                                  status,
                                  orderId,
                                ),
                                _buildStatusButton(
                                  'Shipped',
                                  'shipped',
                                  status,
                                  orderId,
                                ),
                                _buildStatusButton(
                                  'Delivered',
                                  'delivered',
                                  status,
                                  orderId,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusButton(
    String label,
    String status,
    String currentStatus,
    String orderId,
  ) {
    final isSelected = currentStatus == status;
    return ElevatedButton(
      onPressed: isSelected
          ? null
          : () => _updateOrderStatus(orderId, status),
      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected ? _getStatusColor(status) : Colors.grey[200],
        foregroundColor: isSelected ? Colors.white : Colors.black87,
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _OrderStatusIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String status;

  const _OrderStatusIcon({
    required this.icon,
    required this.color,
    required this.label,
    required this.status,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .where('status', isEqualTo: status)
          .snapshots(),
      builder: (context, snapshot) {
        int count = 0;
        if (snapshot.hasData) {
          count = snapshot.data!.docs.length;
        }
        return Container(
          width: MediaQuery.of(context).size.width * 0.25,
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: color.withOpacity(0.2), width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    count.toString(),
                    style: GoogleFonts.orbitron(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
} 