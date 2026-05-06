import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/sensor_data.dart';
import '../screens/chat_screen.dart';
import '../utils/constants.dart';
import 'dart:async';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final supabase = Supabase.instance.client;
  SensorData? latestData;

  bool isLoading = true;
  double currentThreshold = 30.0;
  bool isAutoMode = true;

  StreamSubscription<List<Map<String, dynamic>>>? _sensorStream;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _setupSensorStream();
  }

  void _setupSensorStream() {
    _sensorStream = supabase
        .from('sensor_data')
        .stream(primaryKey: ['id'])
        .eq('device_id', Constants.deviceId)
        .order('created_at')
        .limit(1)
        .listen((data) {
      if (data.isNotEmpty && mounted) {
        setState(() {
          latestData = SensorData.fromJson(data.last);
          isLoading = false;
        });

        if (kDebugMode) {
          debugPrint('=== REALTIME SENSOR UPDATE ===');
          debugPrint('Soil: ${latestData!.soilMoisture}%');
          debugPrint('Light: ${latestData!.lightLevel}%');
          debugPrint('==============================');
        }
      }
    });
  }

  Future<void> _loadInitialData() async {
    await _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final response = await supabase
          .from('device_settings')
          .select()
          .eq('device_id', Constants.deviceId)
          .single();

      if (mounted) {
        setState(() {
          currentThreshold = (response['moisture_threshold'] as num).toDouble();
          isAutoMode = response['auto_mode'] as bool;
        });
      }
    } catch (e) {
      debugPrint('Error loading settings: $e');
    }
  }

  Future<void> _updateSettings(double newThreshold, bool newAutoMode) async {
    setState(() {
      currentThreshold = newThreshold;
      isAutoMode = newAutoMode;
    });

    try {
      await supabase.from('device_settings').upsert({
        'device_id': Constants.deviceId,
        'moisture_threshold': newThreshold.toInt(),
        'auto_mode': newAutoMode,
      }, onConflict: 'device_id');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings saved!'), duration: Duration(seconds: 1)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving settings: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _sendCommand(String command) async {
    try {
      await supabase.from('pump_commands').insert({
        'device_id': Constants.deviceId,
        'command': command,
      });

      if (command == 'on' || command == 'off') {
         _updateSettings(currentThreshold, false);
      } else if (command == 'auto') {
         _updateSettings(currentThreshold, true);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Command sent: ${command.toUpperCase()}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showSettingsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Device Settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 20),

                  SwitchListTile(
                    title: const Text('Auto Watering Mode'),
                    subtitle: Text(isAutoMode ? 'System decides when to water' : 'Manual control only'),
                    value: isAutoMode,
                    activeThumbColor: Colors.green,
                    onChanged: (val) {
                      setModalState(() => isAutoMode = val);
                      _updateSettings(currentThreshold, val);
                    },
                  ),
                  const Divider(),

                  const SizedBox(height: 10),
                  Text('Moisture Threshold: ${currentThreshold.toInt()}%',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                  const Text('Pump starts if moisture is below this value.',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
                  Slider(
                    value: currentThreshold,
                    min: 0,
                    max: 80,
                    divisions: 80,
                    label: '${currentThreshold.toInt()}%',
                    activeColor: Colors.blue,
                    onChanged: (val) {
                      setModalState(() => currentThreshold = val);
                    },
                    onChangeEnd: (val) {
                      _updateSettings(val, isAutoMode);
                    },
                  ),

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: const Text('Close', style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _sensorStream?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Plant Monitor'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        elevation: 2,
        actions: [
          IconButton(
            icon: const Icon(Icons.smart_toy),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ChatScreen()),
              );
            },
            tooltip: 'AI Assistant',
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _showSettingsModal,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : latestData == null
          ? const Center(child: Text('No sensor data found.\nCheck ESP32 connection.', textAlign: TextAlign.center))
          : RefreshIndicator(
              onRefresh: _loadInitialData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildStatusCard(),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Current Mode', style: TextStyle(color: Colors.grey)),
                              Text(isAutoMode ? 'AUTO' : 'MANUAL',
                                style: TextStyle(fontWeight: FontWeight.bold, color: isAutoMode ? Colors.green : Colors.orange)),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Water Trigger', style: TextStyle(color: Colors.grey)),
                              Text('< ${currentThreshold.toInt()}% Moisture',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildPumpControl(),
                    const SizedBox(height: 16),
                    _buildSensorGrid(),
                    const SizedBox(height: 20),
                    _buildLiveIndicator(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatusCard() {
    final allOK = latestData!.allSensorsOK;
    return Card(
      color: allOK ? Colors.green.shade50 : Colors.orange.shade50,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              allOK ? Icons.check_circle : Icons.warning_amber_rounded,
              size: 40,
              color: allOK ? Colors.green : Colors.orange,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    allOK ? 'System Healthy' : 'Sensor Warnings',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  if (!allOK)
                    Text(
                      _getErrorList(),
                      style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getErrorList() {
    List<String> errors = [];
    if (!latestData!.dhtConnected) errors.add('Air Sensor');
    if (!latestData!.waterTempConnected) errors.add('Water Temp');
    if (!latestData!.lightConnected) errors.add('Light Sensor');
    if (!latestData!.soilConnected) errors.add('Soil Sensor');
    return 'Check: ${errors.join(', ')}';
  }

  Widget _buildPumpControl() {
    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.water_drop, color: latestData!.pumpRunning ? Colors.blue : Colors.grey, size: 30),
                const SizedBox(width: 10),
                const Text('Pump Status', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: latestData!.pumpRunning ? Colors.blue.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: latestData!.pumpRunning ? Colors.blue : Colors.grey),
                  ),
                  child: Text(
                    latestData!.pumpRunning ? 'RUNNING' : 'IDLE',
                    style: TextStyle(
                      color: latestData!.pumpRunning ? Colors.blue : Colors.grey,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _controlButton('ON', Icons.play_arrow, Colors.blue, () => _sendCommand('on')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _controlButton('OFF', Icons.stop, Colors.red, () => _sendCommand('off')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _controlButton(String label, IconData icon, Color color, VoidCallback onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: Colors.white, size: 20),
      label: Text(label, style: const TextStyle(color: Colors.white)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }

  Widget _buildSensorGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.3,
      children: [
        _sensorCard('Soil Moisture', '${latestData!.soilMoisture}%', Icons.grass, Colors.brown,
            latestData!.soilConnected, _getSoilStatus(latestData!.soilMoisture)),
        _sensorCard('Light Level', '${latestData!.lightLevel}%', Icons.wb_sunny, Colors.orange,
            latestData!.lightConnected, _getLightStatus(latestData!.lightLevel)),
        _sensorCard('Air Temp', '${latestData!.airTemperature.toStringAsFixed(1)}°C', Icons.thermostat, Colors.red,
            latestData!.dhtConnected, null),
        _sensorCard('Humidity', '${latestData!.humidity.toStringAsFixed(0)}%', Icons.water, Colors.blueAccent,
            latestData!.dhtConnected, null),
        _sensorCard('Water Temp', '${latestData!.waterTemperature.toStringAsFixed(1)}°C', Icons.opacity, Colors.cyan,
            latestData!.waterTempConnected, null),
      ],
    );
  }

  Widget _sensorCard(String title, String value, IconData icon, Color color, bool connected, String? status) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 4, offset: const Offset(0, 2))],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 24),
              if (!connected) const Icon(Icons.error_outline, color: Colors.red, size: 16),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                connected ? value : '--',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: connected ? Colors.black87 : Colors.red,
                ),
              ),
              if (status != null && connected)
                Text(status, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(
            'Updated: ${_formatTime(latestData!.createdAt)}',
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }

  String _getSoilStatus(int moisture) {
    if (moisture < 30) return 'DRY';
    if (moisture < 70) return 'MOIST';
    return 'WET';
  }

  String _getLightStatus(int light) {
    if (light < 30) return 'LOW';
    if (light < 70) return 'MEDIUM';
    return 'HIGH';
  }
}