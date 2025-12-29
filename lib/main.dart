import 'package:flutter/material.dart';
import 'package:flutter_blue/flutter_blue.dart';
import 'dart:math';

const Color azure = Color(0xFF007FFF);

void main() => runApp(HomeAutomationApp());

class HomeAutomationApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Auto Haven',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}
class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(seconds: 2), () {
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => HomePage()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // White background for splash screen
      body: Center(
        child: Container(
          width: 126,
          height: 72,
          decoration: BoxDecoration(
            color: azure, // Azure background for the logo
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              'Auto Haven',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  FlutterBlue flutterBlue = FlutterBlue.instance;
  BluetoothDevice? connectedDevice;
  BluetoothCharacteristic? commandCharacteristic;

  String connectionStatus = "Disconnected";
  String errorMessage = "";
  bool isConnecting = false;

  @override
  void initState() {
    super.initState();
  }

  // Start scanning for the HC-05 or the device with the specified MAC address
  Future<void> _startScan() async {
    setState(() {
      isConnecting = true;
      errorMessage = "";
      connectionStatus = "Scanning...";
    });
    try {
      flutterBlue.startScan(timeout: Duration(seconds: 5));
      flutterBlue.scanResults.listen((results) async {
        for (ScanResult r in results) {
          // ADDED: Check for the device named "HC-05" OR the specific MAC address
          if (r.device.name.contains("HC-05") ||
              r.device.id.id == "BD:FD:E1:71:3D:BF") {
            await flutterBlue.stopScan();
            await _connectToDevice(r.device);
            break;
          }
        }
      });
    } catch (e) {
      setState(() {
        errorMessage = "Error during scan: $e";
      });
    } finally {
      setState(() {
        isConnecting = false;
      });
    }
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    setState(() {
      connectionStatus = "Connecting to ${device.name}...";
    });
    try {
      await device.connect();
      setState(() {
        connectedDevice = device;
        connectionStatus = "Connected to ${device.name}";
      });
      List<BluetoothService> services = await device.discoverServices();
      for (BluetoothService service in services) {
        for (BluetoothCharacteristic c in service.characteristics) {
          if (c.properties.write) {
            commandCharacteristic = c;
            break;
          }
        }
        if (commandCharacteristic != null) break;
      }
      if (commandCharacteristic == null) {
        setState(() {
          errorMessage = "No writable characteristic found.";
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "Connection error: $e";
        connectionStatus = "Disconnected";
      });
    }
  }

  Future<void> sendCommand(String command) async {
    if (commandCharacteristic != null) {
      try {
        await commandCharacteristic!.write(command.codeUnits);
        print("Command sent: $command");
      } catch (e) {
        setState(() {
          errorMessage = "Failed to send command: $e";
        });
      }
    } else {
      setState(() {
        errorMessage = "Not connected to any device.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Home Automation'),
        actions: [
          IconButton(
            icon: Icon(Icons.bluetooth),
            onPressed: _startScan,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              Text(connectionStatus,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              if (errorMessage.isNotEmpty)
                Text(errorMessage, style: TextStyle(color: Colors.red)),
              SizedBox(height: 10),
              SectionWidget(
                title: "TV",
                onOnPressed: () => sendCommand("TV_ON"),
                onOffPressed: () => sendCommand("TV_OFF"),
              ),
              SizedBox(height: 20),
              LightSection(
                onOnPressed: () => sendCommand("LED_ON"),
                onOffPressed: () => sendCommand("LED_OFF"),
                onPlusPressed: () => sendCommand("LED_PLUS"),
                onMinusPressed: () => sendCommand("LED_MINUS"),
              ),
              SizedBox(height: 20),
              FanSection(
                onOnPressed: () => sendCommand("FAN_ON"),
                onOffPressed: () => sendCommand("FAN_OFF"),
                onSpeedSelected: (int level) =>
                    sendCommand("FAN_SPEED_$level"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final ButtonStyle textButtonStyle = TextButton.styleFrom(
  backgroundColor: azure,
  fixedSize: Size(144, 42),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: BorderSide(color: azure, width: 2),
  ),
  foregroundColor: Colors.white,
  textStyle: TextStyle(fontWeight: FontWeight.bold),
);

class SectionWidget extends StatelessWidget {
  final String title;
  final VoidCallback onOnPressed;
  final VoidCallback onOffPressed;
  const SectionWidget({
    required this.title,
    required this.onOnPressed,
    required this.onOffPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton(
              onPressed: onOnPressed,
              style: textButtonStyle,
              child: Text("ON"),
            ),
            TextButton(
              onPressed: onOffPressed,
              style: textButtonStyle,
              child: Text("OFF"),
            ),
          ],
        ),
      ],
    );
  }
}

class LightSection extends StatefulWidget {
  final VoidCallback onOnPressed;
  final VoidCallback onOffPressed;
  final VoidCallback onPlusPressed;
  final VoidCallback onMinusPressed;
  const LightSection({
    required this.onOnPressed,
    required this.onOffPressed,
    required this.onPlusPressed,
    required this.onMinusPressed,
  });

  @override
  _LightSectionState createState() => _LightSectionState();
}
class _LightSectionState extends State<LightSection> {
  bool showSymbolButtons = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Light",
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () {
                widget.onOnPressed();
                setState(() {
                  showSymbolButtons = true;
                });
              },
              style: textButtonStyle,
              child: Text("ON"),
            ),
            SizedBox(width: 16),
            TextButton(
              onPressed: () {
                widget.onOffPressed();
                setState(() {
                  showSymbolButtons = false;
                });
              },
              style: textButtonStyle,
              child: Text("OFF"),
            ),
          ],
        ),
        if (showSymbolButtons)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: widget.onPlusPressed,
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.green,
                    fixedSize: Size(42, 42),
                  ),
                  child: Text("+",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      )),
                ),
                SizedBox(width: 16),
                TextButton(
                  onPressed: widget.onMinusPressed,
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.red,
                    fixedSize: Size(42, 42),
                  ),
                  child: Text("-",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      )),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class FanSection extends StatefulWidget {
  final VoidCallback onOnPressed;
  final VoidCallback onOffPressed;
  final Function(int) onSpeedSelected;
  const FanSection({
    required this.onOnPressed,
    required this.onOffPressed,
    required this.onSpeedSelected,
  });

  @override
  _FanSectionState createState() => _FanSectionState();
}
class _FanSectionState extends State<FanSection> {
  bool showSector = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Fan",
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton(
              onPressed: widget.onOnPressed,
              style: textButtonStyle,
              child: Text("ON"),
            ),
            TextButton(
              onPressed: () {
                widget.onOffPressed();
                setState(() {
                  showSector = false;
                });
              },
              style: textButtonStyle,
              child: Text("OFF"),
            ),
          ],
        ),
        SizedBox(height: 20),
        if (showSector) _buildFanSector(),
      ],
    );
  }

  Widget _buildFanSector() {
    double diameter = 150;
    double radius = diameter / 2;
    double borderThickness = 12;
    double buttonSize = 35;
    double effectiveRadius = radius - borderThickness - (buttonSize / 2);

    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black, width: borderThickness),
              ),
            ),
          ),
          ...List.generate(5, (index) {
            double startAngle = 135;
            double step = 270 / (5 - 1);
            double angleDeg = startAngle + index * step;
            double angleRad = angleDeg * pi / 180;
            double centerX = radius + effectiveRadius * cos(angleRad);
            double centerY = radius + effectiveRadius * sin(angleRad);
            return Positioned(
              left: centerX - buttonSize / 2,
              top: centerY - buttonSize / 2,
              child: SizedBox(
                width: buttonSize,
                height: buttonSize,
                child: TextButton(
                  onPressed: () => widget.onSpeedSelected(index + 1),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    minimumSize: Size(buttonSize, buttonSize),
                    padding: EdgeInsets.zero,
                  ),
                  child: Text(
                    "${index + 1}",
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
