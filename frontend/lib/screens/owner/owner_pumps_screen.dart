import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/pump_model.dart';
import '../../providers/auth_provider.dart';
import 'pump_creation_screen.dart';
import 'pump_update_screen.dart';

class OwnerPumpsScreen extends StatefulWidget {
  const OwnerPumpsScreen({super.key});

  @override
  State<OwnerPumpsScreen> createState() => _OwnerPumpsScreenState();
}

class _OwnerPumpsScreenState extends State<OwnerPumpsScreen> {
  List<Pump> _pumps = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMyPumps();
  }

  Future<void> _loadMyPumps() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;

      final response = await http.get(
        Uri.parse('http://10.174.143.160:5001/api/pumps/my'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _pumps = (data['pumps'] as List)
              .map((pump) => Pump.fromJson(pump))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading pumps: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _deletePump(String pumpId) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;

      final response = await http.delete(
        Uri.parse('http://10.174.143.160:5001/api/pumps/$pumpId'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        // Remove from local list immediately for better UX
        setState(() {
          _pumps.removeWhere((pump) => pump.id == pumpId);
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pump deleted successfully')),
        );
        
        // Refresh from server to ensure consistency
        _loadMyPumps();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete pump')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Pumps'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadMyPumps,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _pumps.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_gas_station,
                        size: 80,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'No pumps yet',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Add your first fuel station',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadMyPumps,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    shrinkWrap: true,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _pumps.length,
                    itemBuilder: (context, index) {
                      final pump = _pumps[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      pump.name,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton(
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Row(
                                          children: [
                                            Icon(Icons.edit),
                                            SizedBox(width: 8),
                                            Text('Edit'),
                                          ],
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(Icons.delete, color: Colors.red),
                                            SizedBox(width: 8),
                                            Text('Delete', style: TextStyle(color: Colors.red)),
                                          ],
                                        ),
                                      ),
                                    ],
                                    onSelected: (value) async {
                                      if (value == 'edit') {
                                        final result = await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => PumpUpdateScreen(pump: pump),
                                          ),
                                        );
                                        
                                        // Refresh pumps if update was successful
                                        if (result == true) {
                                          _loadMyPumps();
                                        }
                                      } else if (value == 'delete') {
                                        _showDeleteDialog(pump.id);
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.location_on, size: 16, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Text('${pump.lat.toStringAsFixed(4)}, ${pump.lng.toStringAsFixed(4)}'),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.attach_money, size: 16, color: Colors.green),
                                  const SizedBox(width: 4),
                                  Text(
                                    '\$${pump.fuelPricePerLitre.toStringAsFixed(2)} per litre',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const PumpCreationScreen(),
            ),
          );
          
          // Refresh pumps if a new one was created
          if (result == true) {
            _loadMyPumps();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showDeleteDialog(String pumpId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Pump'),
        content: const Text('Are you sure you want to delete this pump?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deletePump(pumpId);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
