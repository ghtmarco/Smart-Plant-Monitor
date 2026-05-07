# 🌿 Smart Plant Monitor IoT

*Note: This project was built as a collaborative group assignment for the **MOBI6070001 - LEC** course at **Binus University**.*

A practical IoT system to keep your plants alive. Built with ESP32 for the hardware, Flutter for the mobile app, and Supabase for real-time data sync. It tracks soil moisture, light, and temperature so you don't have to guess when your plants need water.

<div align="center">
  
  [![PlatformIO](https://img.shields.io/badge/PlatformIO-Firmware-orange.svg)](https://platformio.org)
  [![Flutter](https://img.shields.io/badge/Flutter-Frontend-blue.svg)](https://flutter.dev)
  [![Supabase](https://img.shields.io/badge/Supabase-Backend-47C283.svg)](https://supabase.com)
  [![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
</div>

---

## 📖 What's this?

This is a DIY monitor that reads sensor data from your plants and sends it to your phone. The ESP32 handles the sensors and a water pump, while the Flutter app shows you a live dashboard. If you're unsure about how to care for a specific plant, there's a built-in AI assistant you can chat with for advice.

## 🌟 What it can do

- **Live Data:** Tracks soil moisture, light levels, air temperature, and humidity.
- **AI Help:** Ask the integrated chat for gardening tips or to analyze your plant's data.
- **Auto Watering:** Set a moisture threshold, and the pump will kick in automatically when the soil is too dry.
- **Manual Override:** Use the app to turn the pump on or off yourself.
- **Data That Makes Sense:** We've calibrated the sensors to make sure the readings are actually useful.

## 🛠️ The Hardware

| Component | Model | What it does |
|-----------|-------|--------------|
| **Brain** | ESP32 DevKit V1 | Connects to Wi-Fi and runs the logic |
| **Soil Sensor** | Capacitive v1.2 | Reads how wet the soil is (no corrosion issues) |
| **Air Sensor** | DHT22 | Accurate temperature and humidity readings |
| **Water Probe** | DS18B20 | Checks if your irrigation water is too hot/cold |
| **Light Sensor** | LDR Module | Sees how much sun your plant is getting |
| **Pump System** | 5V Relay + Pump | Moves the water |

## 🏗️ How it works

```mermaid
graph TD
    subgraph Edge [ESP32 Firmware]
        S[Sensors: DHT11, Soil, LDR] --> Core[ESP32 Logic]
        Core --> P[Water Pump]
    end

    subgraph Backend [Supabase]
        DB[(PostgreSQL)]
        Realtime[Real-time Sync]
        API[Data API]
    end

    subgraph Client [Mobile App]
        UI[Dashboard]
        Chat[AI Assistant]
    end
    
    subgraph AI [OpenRouter]
        LLM[GPT/Claude]
    end

    %% Flow
    Core -- Telemetry --> API
    API --> DB
    DB --> Realtime
    Realtime -- Live Stream --> UI
    UI -- Toggle Pump --> API
    API --> Core
    
    Chat -- "Hey, is my plant okay?" --> LLM
    LLM -- Gardening Advice --> Chat
```

## 📱 App Preview

<div align="center">
  <img src="docs/images/Screenshot_Home.png" width="250" alt="Home Screen" />
  <img src="docs/images/Screenshot_Chat.png" width="250" alt="Chat Screen" />
  <img src="docs/images/Screenshot_Setting.png" width="250" alt="Settings Screen" />
</div>

## 📂 Folder Structure

- `frontend/`: The Flutter app code.
- `firmware/`: The ESP32 C++ code (PlatformIO).
- `docs/`: Schematics and images.

## 🚀 Getting Started

### 1. The Backend (Supabase)
1. Start a project on [Supabase](https://supabase.com).
2. Create tables for `sensor_data` and `device_settings`.
3. Grab your project URL and Anon Key.

### 2. The App (Flutter)
1. You'll need the Flutter SDK installed.
2. In the `frontend` folder, create a `.env` file:
   ```env
   SUPABASE_URL=your_url
   SUPABASE_ANON_KEY=your_key
   OPENROUTER_API_KEY=your_ai_key
   ```
3. Run `flutter pub get` and then `flutter run`.

### 3. The Hardware (ESP32)
1. Use VS Code with the PlatformIO extension.
2. Create `src/env.h` with your credentials:
   ```cpp
   #pragma once
   #define WIFI_SSID "your_wifi"
   #define WIFI_PASSWORD "your_password"
   #define SUPABASE_URL "your_url"
   #define SUPABASE_KEY "your_key"
   ```
3. Upload to your ESP32.

## 📄 License
MIT License. Do whatever you want with the code, just keep the license intact.
