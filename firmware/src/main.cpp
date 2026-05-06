#include <Arduino.h>
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <DHT.h>
#include <OneWire.h>
#include <DallasTemperature.h>

#define DEBUG 1 // Enable debug prints

#define SOIL_PIN 34
#define LIGHT_ANALOG_PIN 32
#define RELAY_PIN 14
#define LCD_SDA 21
#define LCD_SCL 22
#define DHT_PIN 33
#define WATER_TEMP_PIN 5

#define SOIL_DRY 4095
#define SOIL_WET 1000
#define LIGHT_DARK 4095
#define LIGHT_BRIGHT 0
#define PUMP_DURATION 8000
#define WATER_COOLDOWN 300000

#define PUMP_OFF_STATE HIGH
#define PUMP_ON_STATE LOW

#include "env.h"
const char* deviceId = "plant_monitor_01";

WiFiClientSecure secureClient;
LiquidCrystal_I2C lcd(0x27, 16, 2);
DHT dht(DHT_PIN, DHT22);
OneWire oneWire(WATER_TEMP_PIN);
DallasTemperature waterTemp(&oneWire);

bool pumpRunning = false;
bool manualMode = false;
int waterThreshold = 30;

unsigned long lastWatering = 0;
unsigned long pumpStart = 0;
unsigned long lastSend = 0;
unsigned long lastCommand = 0;
unsigned long lastSettings = 0;
unsigned long lastLCD = 0;
int lcdMode = 0;

int soilMoisture = 0;
int lightLevel = 0;
float airTemperature = 0;
float airHumidity = 0;
float waterTemperature = 0;
bool dhtConnected = false;
bool waterTempConnected = false;
bool soilConnected = false;
bool lightConnected = false;

void turnPumpOn() {
  digitalWrite(RELAY_PIN, PUMP_ON_STATE);
  pumpRunning = true;
  pumpStart = millis();
#ifdef DEBUG
  Serial.println("Pump ON");
#endif
}

void turnPumpOff() {
  digitalWrite(RELAY_PIN, PUMP_OFF_STATE);
  pumpRunning = false;
#ifdef DEBUG
  Serial.println("Pump OFF");
#endif
}

void fetchSettings() {
  if (WiFi.status() != WL_CONNECTED) return;
  
  HTTPClient http;
  char url[256];
  snprintf(url, sizeof(url), "%s/rest/v1/device_settings?device_id=eq.%s&select=moisture_threshold,auto_mode", supabaseUrl, deviceId);
  
  http.begin(secureClient, url);
  http.addHeader("apikey", supabaseKey);
  
  char authHeader[128];
  snprintf(authHeader, sizeof(authHeader), "Bearer %s", supabaseKey);
  http.addHeader("Authorization", authHeader);
  
  int code = http.GET();
  
  if (code == 200) {
    String payload = http.getString();
    DynamicJsonDocument doc(256);
    DeserializationError error = deserializeJson(doc, payload);
    
    if (!error && doc.size() > 0) {
      if (doc[0].containsKey("moisture_threshold")) {
        int newThreshold = doc[0]["moisture_threshold"];
        if (newThreshold != waterThreshold) {
          waterThreshold = newThreshold;
#ifdef DEBUG
          Serial.print("New Threshold: ");
          Serial.println(waterThreshold);
#endif
        }
      }
      
      if (doc[0].containsKey("auto_mode")) {
         bool dbAutoMode = doc[0]["auto_mode"];
         if (manualMode == dbAutoMode) {
            manualMode = !dbAutoMode;
#ifdef DEBUG
            Serial.print("Mode synced from DB. Manual Mode: ");
            Serial.println(manualMode);
#endif
         }
      }
    }
  } else {
#ifdef DEBUG
    Serial.print("Settings Fetch Error: ");
    Serial.println(code);
#endif
  }
  
  http.end();
}

void checkCommands() {
  if (WiFi.status() != WL_CONNECTED) return;
  
  HTTPClient http;
  char url[256];
  snprintf(url, sizeof(url), "%s/rest/v1/pump_commands?device_id=eq.%s&executed=eq.false&order=created_at.desc&limit=1", supabaseUrl, deviceId);
  
  http.begin(secureClient, url);
  http.addHeader("apikey", supabaseKey);
  
  char authHeader[128];
  snprintf(authHeader, sizeof(authHeader), "Bearer %s", supabaseKey);
  http.addHeader("Authorization", authHeader);
  
  int code = http.GET();
  
  if (code == 200) {
    String payload = http.getString();
    
    if (payload.length() > 2) {
      DynamicJsonDocument doc(256);
      DeserializationError error = deserializeJson(doc, payload);
      
      if (!error && doc.size() > 0) {
        String command = doc[0]["command"].as<String>();
        String commandId = doc[0]["id"].as<String>();
        
#ifdef DEBUG
        Serial.println("Command Received: " + command);
#endif
        
        if (command == "on") {
          manualMode = true;
          turnPumpOn();
        } else if (command == "off") {
          manualMode = true;
          turnPumpOff();
        } else if (command == "auto") {
          manualMode = false;
          turnPumpOff();
        }
        
        http.end();
        
        char patchUrl[256];
        snprintf(patchUrl, sizeof(patchUrl), "%s/rest/v1/pump_commands?id=eq.%s", supabaseUrl, commandId.c_str());
        http.begin(secureClient, patchUrl);
        http.addHeader("Content-Type", "application/json");
        http.addHeader("apikey", supabaseKey);
        http.addHeader("Authorization", authHeader);
        http.addHeader("Prefer", "return=minimal");
        
        String body = "{\"executed\":true}";
        http.PATCH(body);
      }
    }
  }
  
  http.end();
}

void sendToSupabase() {
  if (WiFi.status() != WL_CONNECTED) return;
  
  HTTPClient http;
  char url[256];
  snprintf(url, sizeof(url), "%s/rest/v1/sensor_data", supabaseUrl);
  
  http.begin(secureClient, url);
  http.addHeader("Content-Type", "application/json");
  http.addHeader("apikey", supabaseKey);
  
  char authHeader[128];
  snprintf(authHeader, sizeof(authHeader), "Bearer %s", supabaseKey);
  http.addHeader("Authorization", authHeader);
  
  StaticJsonDocument<512> doc;
  doc["device_id"] = deviceId;
  doc["soil_moisture"] = soilMoisture;
  doc["light_level"] = lightLevel;
  doc["air_temperature"] = airTemperature;
  doc["humidity"] = airHumidity;
  doc["water_temperature"] = waterTemperature;
  doc["pump_running"] = pumpRunning;
  doc["dht_connected"] = dhtConnected;
  doc["water_temp_connected"] = waterTempConnected;
  doc["light_connected"] = lightConnected;
  doc["soil_connected"] = soilConnected;
  
  String json;
  serializeJson(doc, json);
  
  int code = http.POST(json);
#ifdef DEBUG
  if (code > 0) Serial.printf("Supabase Upload: %d\n", code);
  else Serial.printf("Supabase Error: %s\n", http.errorToString(code).c_str());
#endif
  
  http.end();
}

void setup() {
  Serial.begin(115200);
  delay(1000);
  
  pinMode(RELAY_PIN, OUTPUT);
  turnPumpOff();
  
  WiFi.begin(ssid, password);
#ifdef DEBUG
  Serial.print("Connecting to WiFi");
#endif
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
#ifdef DEBUG
    Serial.print(".");
#endif
  }
#ifdef DEBUG
  Serial.println("\nWiFi Connected!");
  Serial.print("IP Address: ");
  Serial.println(WiFi.localIP());
#endif
  
  // Disable certificate validation for simplicity. For production, setCACert(root_ca).
  secureClient.setInsecure();
  
  Wire.begin(LCD_SDA, LCD_SCL);
  lcd.init();
  lcd.backlight();
  lcd.clear();
  lcd.print("Plant Monitor");
  lcd.setCursor(0, 1);
  lcd.print("Initializing...");
  
  analogReadResolution(12);
  dht.begin();
  waterTemp.begin();
  
  fetchSettings();
  
  delay(2000);
#ifdef DEBUG
  Serial.println("Setup complete!");
#endif
}

void readSensors() {
  int soilRaw = analogRead(SOIL_PIN);
  soilMoisture = constrain(map(soilRaw, SOIL_DRY, SOIL_WET, 0, 100), 0, 100);
  soilConnected = (soilRaw > 0 && soilRaw < 4095);
  
  int lightRaw = analogRead(LIGHT_ANALOG_PIN);
  lightLevel = constrain(map(lightRaw, LIGHT_DARK, LIGHT_BRIGHT, 0, 100), 0, 100);
  lightConnected = (lightRaw < 4095);
  
  float temp = dht.readTemperature();
  float hum = dht.readHumidity();
  
  if (!isnan(temp) && !isnan(hum)) {
    airTemperature = temp;
    airHumidity = hum;
    dhtConnected = true;
  } else {
    dhtConnected = false;
  }
  
  waterTemp.requestTemperatures();
  float wTemp = waterTemp.getTempCByIndex(0);
  
  if (wTemp > -50 && wTemp < 125 && wTemp != -127.0) {
    waterTemperature = wTemp;
    waterTempConnected = true;
  } else {
    waterTempConnected = false;
  }
}

void manageNetwork() {
  unsigned long now = millis();
  
  if (WiFi.status() != WL_CONNECTED) {
    static unsigned long lastReconnectAttempt = 0;
    if (now - lastReconnectAttempt > 5000) {
#ifdef DEBUG
      Serial.println("Reconnecting to WiFi...");
#endif
      WiFi.reconnect();
      lastReconnectAttempt = now;
    }
    return;
  }

  if (now - lastCommand >= 2000) {
    checkCommands();
    lastCommand = now;
  }

  if (now - lastSettings >= 10000) {
    fetchSettings();
    lastSettings = now;
  }
  
  if (now - lastSend >= 5000) {
    sendToSupabase();
    lastSend = now;
  }
}

void handlePumpLogic() {
  unsigned long now = millis();
  if (!manualMode) {
    if (pumpRunning) {
      if (now - pumpStart >= PUMP_DURATION) {
        turnPumpOff();
        lastWatering = now;
      }
    } else {
      if (soilMoisture < waterThreshold && now - lastWatering >= WATER_COOLDOWN) {
#ifdef DEBUG
        Serial.printf("Auto Trigger: Moisture %d%% < Threshold %d%%\n", soilMoisture, waterThreshold);
#endif
        turnPumpOn();
      }
    }
  } else {
    if (pumpRunning && now - pumpStart >= PUMP_DURATION) {
      turnPumpOff();
    }
  }
}

void updateLCD() {
  unsigned long now = millis();
  if (now - lastLCD >= 3000) {
    lcd.clear();
    
    switch(lcdMode) {
      case 0:
        lcd.print("Soil: ");
        lcd.print(soilMoisture);
        lcd.print("% (");
        lcd.print(waterThreshold);
        lcd.print(")");
        lcd.setCursor(0, 1);
        lcd.print("Light: ");
        lcd.print(lightLevel);
        lcd.print("%");
        break;
        
      case 1:
        lcd.print("Air: ");
        if (dhtConnected) {
          lcd.print((int)airTemperature);
          lcd.print("C ");
          lcd.print((int)airHumidity);
          lcd.print("%");
        } else {
          lcd.print("ERR");
        }
        lcd.setCursor(0, 1);
        lcd.print("Water: ");
        if (waterTempConnected) {
          lcd.print((int)waterTemperature);
          lcd.print("C");
        } else {
          lcd.print("ERR");
        }
        break;
        
      case 2:
        lcd.print("Pump: ");
        lcd.print(pumpRunning ? "ON" : "OFF");
        lcd.setCursor(0, 1);
        lcd.print("Mode: ");
        lcd.print(manualMode ? "MANUAL" : "AUTO");
        break;
    }
    
    lcdMode = (lcdMode + 1) % 3;
    lastLCD = now;
  }
}

void loop() {
  readSensors();
  manageNetwork();
  handlePumpLogic();
  updateLCD();
  delay(100);
}
